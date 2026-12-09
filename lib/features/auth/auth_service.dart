import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../db/database.dart';
import '../../db/providers.dart';
import '../../sync/supabase_backend.dart';

/// How the user got past the welcome screen.
enum SignInMode {
  guest,
  google,
  apple;

  /// Signed in to an account that syncs (Google or Apple).
  bool get hasAccount => this != guest;
}

/// Who signed in. Apple only shares the email and name on the first
/// sign-in, and the email may be a private relay address.
class AuthAccount {
  const AuthAccount({this.email, this.displayName});

  final String? email;
  final String? displayName;
}

/// Thrown when sign-in cannot run in this build (no Supabase project or
/// OAuth client configured).
class AuthNotConfigured implements Exception {
  const AuthNotConfigured();
}

/// Sign-in boundary: Google or Apple identity plus the sync server session.
abstract interface class AuthService {
  /// Null when the user cancelled.
  Future<AuthAccount?> signInWithGoogle();

  /// Null when the user cancelled.
  Future<AuthAccount?> signInWithApple();

  /// Before deleting an Apple account: asks Apple to confirm once more and
  /// revokes the app's Apple tokens on the server. False when the user
  /// cancelled the Apple sheet.
  Future<bool> revokeApple();

  /// Forget the session on this device. Never throws.
  Future<void> signOut();
}

class NotConfiguredAuthService implements AuthService {
  const NotConfiguredAuthService();

  @override
  Future<AuthAccount?> signInWithGoogle() async =>
      throw const AuthNotConfigured();

  @override
  Future<AuthAccount?> signInWithApple() async =>
      throw const AuthNotConfigured();

  @override
  Future<bool> revokeApple() async => throw const AuthNotConfigured();

  @override
  Future<void> signOut() async {}
}

/// OAuth client IDs, passed at build time:
/// `flutter run --dart-define-from-file=env.json` (see README).
abstract final class GoogleConfig {
  static const iosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static const serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  /// iOS needs its own client; Android only needs the server (web) client.
  static bool get isConfigured => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => iosClientId.isNotEmpty,
    TargetPlatform.android => serverClientId.isNotEmpty,
    _ => false,
  };
}

/// Signs the sync server in with Google's or Apple's tokens, and out again.
abstract interface class ServerSession {
  Future<void> signIn({required String idToken, String? accessToken});

  /// [nonce] is the raw nonce whose SHA-256 went to Apple. Returns the
  /// account email the server knows, since Apple only sends it once.
  Future<String?> signInWithApple({
    required String idToken,
    required String nonce,
  });

  /// Revokes the Apple tokens behind a fresh [authorizationCode]
  /// (supabase/functions/revoke-apple).
  Future<void> revokeApple(String authorizationCode);

  Future<void> signOut();
}

class SupabaseSession implements ServerSession {
  SupabaseSession(this._client);

  final sb.SupabaseClient _client;

  @override
  Future<void> signIn({required String idToken, String? accessToken}) =>
      _client.auth.signInWithIdToken(
        provider: sb.OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );

  @override
  Future<String?> signInWithApple({
    required String idToken,
    required String nonce,
  }) async {
    final res = await _client.auth.signInWithIdToken(
      provider: sb.OAuthProvider.apple,
      idToken: idToken,
      nonce: nonce,
    );
    return res.user?.email;
  }

  @override
  Future<void> revokeApple(String authorizationCode) => _client.functions
      .invoke('revoke-apple', body: {'code': authorizationCode});

  @override
  Future<void> signOut() => _client.auth.signOut();
}

/// Shows Apple's system sheet; swapped out in tests.
typedef AppleCredentialRequest =
    Future<AuthorizationCredentialAppleID> Function({
      required List<AppleIDAuthorizationScopes> scopes,
      String? nonce,
    });

/// Design frame A2 เลือกบัญชี Google: the account chooser is the system's
/// own sheet, shown by `google_sign_in` (or Apple's sheet for Sign in with
/// Apple). The ID token then opens a session on the sync server.
class NativeAuthService implements AuthService {
  NativeAuthService({
    GoogleSignIn? google,
    this.server,
    this.googleEnabled = true,
    AppleCredentialRequest? apple,
  }) : _google = google ?? GoogleSignIn.instance,
       _apple = apple ?? SignInWithApple.getAppleIDCredential;

  final GoogleSignIn _google;
  final AppleCredentialRequest _apple;
  final ServerSession? server;

  /// False when this build has no Google OAuth client.
  final bool googleEnabled;
  Future<void>? _init;

  Future<void> _ready() => _init ??= _google
      .initialize(
        clientId: GoogleConfig.iosClientId.isEmpty
            ? null
            : GoogleConfig.iosClientId,
        serverClientId: GoogleConfig.serverClientId.isEmpty
            ? null
            : GoogleConfig.serverClientId,
      )
      .catchError((Object e) {
        _init = null; // allow a retry
        throw e;
      });

  @override
  Future<AuthAccount?> signInWithGoogle() async {
    if (!googleEnabled) throw const AuthNotConfigured();
    await _ready();
    if (!_google.supportsAuthenticate()) throw const AuthNotConfigured();
    try {
      final user = await _google.authenticate(scopeHint: _scopes);
      if (server case final server?) {
        final idToken = user.authentication.idToken;
        if (idToken == null) throw StateError('Google returned no ID token');
        final auth = await user.authorizationClient.authorizationForScopes(
          _scopes,
        );
        await server.signIn(idToken: idToken, accessToken: auth?.accessToken);
      }
      return AuthAccount(email: user.email, displayName: user.displayName);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      if (e.code == GoogleSignInExceptionCode.clientConfigurationError ||
          e.code == GoogleSignInExceptionCode.providerConfigurationError) {
        throw const AuthNotConfigured();
      }
      rethrow;
    }
  }

  static const _scopes = ['email', 'profile'];

  @override
  Future<AuthAccount?> signInWithApple() async {
    final nonce = _rawNonce();
    final AuthorizationCredentialAppleID credential;
    try {
      credential = await _apple(
        scopes: const [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: sha256.convert(utf8.encode(nonce)).toString(),
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      rethrow;
    }
    var email = credential.email;
    if (server case final server?) {
      final idToken = credential.identityToken;
      if (idToken == null) throw StateError('Apple returned no ID token');
      email ??= await server.signInWithApple(idToken: idToken, nonce: nonce);
    }
    final name = [
      credential.givenName,
      credential.familyName,
    ].whereType<String>().join(' ').trim();
    return AuthAccount(email: email, displayName: name.isEmpty ? null : name);
  }

  @override
  Future<bool> revokeApple() async {
    final AuthorizationCredentialAppleID credential;
    try {
      credential = await _apple(scopes: const []);
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return false;
      rethrow;
    }
    await server?.revokeApple(credential.authorizationCode);
    return true;
  }

  static String _rawNonce() {
    final random = Random.secure();
    return base64UrlEncode(List.generate(32, (_) => random.nextInt(256)));
  }

  @override
  Future<void> signOut() async {
    try {
      await server?.signOut();
    } catch (_) {
      // Offline: the server session just expires.
    }
    try {
      await _ready();
      await _google.signOut();
    } catch (_) {
      // Local data is wiped regardless; a stale Google session only means
      // the chooser may preselect the same account next time.
    }
  }
}

/// Signing in only makes sense with somewhere to sync to.
final authServiceProvider = Provider<AuthService>(
  (_) => SupabaseConfig.isConfigured
      ? NativeAuthService(
          server: SupabaseSession(sb.Supabase.instance.client),
          googleEnabled: GoogleConfig.isConfigured,
        )
      : const NotConfiguredAuthService(),
);

/// Null on first launch, before the user picked guest, Google or Apple.
final signInModeProvider = StreamProvider<SignInMode?>((ref) {
  return ref
      .watch(databaseProvider)
      .watchKv(KvKeys.signInMode)
      .map((v) => SignInMode.values.asNameMap()[v]);
});

class AuthActions {
  AuthActions(this._ref);

  final Ref _ref;

  AppDatabase get _db => _ref.read(databaseProvider);

  Future<void> continueAsGuest() =>
      _db.writeKv(KvKeys.signInMode, SignInMode.guest.name);

  /// Returns false when the user cancelled. Throws [AuthNotConfigured].
  Future<bool> signInWithGoogle() async => _finish(
    await _ref.read(authServiceProvider).signInWithGoogle(),
    SignInMode.google,
  );

  /// Returns false when the user cancelled. Throws [AuthNotConfigured].
  Future<bool> signInWithApple() async => _finish(
    await _ref.read(authServiceProvider).signInWithApple(),
    SignInMode.apple,
  );

  Future<bool> _finish(AuthAccount? account, SignInMode mode) async {
    if (account == null) return false;
    await _db.transaction(() async {
      final name = account.displayName?.trim();
      if (name != null && name.isNotEmpty) {
        await _db.writeKv(KvKeys.displayName, name);
      }
      if (account.email case final email?) {
        await _db.writeKv(KvKeys.email, email);
      }
      await _db.writeKv(
        KvKeys.signedInAt,
        DateTime.now().toUtc().toIso8601String(),
      );
      await _db.writeKv(KvKeys.signInMode, mode.name);
    });
    return true;
  }
}

final authActionsProvider = Provider(AuthActions.new);
