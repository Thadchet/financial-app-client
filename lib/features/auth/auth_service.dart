import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../db/database.dart';
import '../../db/providers.dart';
import '../../sync/supabase_backend.dart';

/// How the user got past the welcome screen.
enum SignInMode { guest, google }

class GoogleAccount {
  const GoogleAccount({required this.email, this.displayName});

  final String email;
  final String? displayName;
}

/// Thrown when Google sign-in cannot run in this build (no Supabase
/// project or OAuth client configured).
class AuthNotConfigured implements Exception {
  const AuthNotConfigured();
}

/// Google sign-in boundary: Google identity plus the sync server session.
abstract interface class AuthService {
  /// Null when the user cancelled.
  Future<GoogleAccount?> signInWithGoogle();

  /// Forget the Google session on this device. Never throws.
  Future<void> signOut();
}

class NotConfiguredAuthService implements AuthService {
  const NotConfiguredAuthService();

  @override
  Future<GoogleAccount?> signInWithGoogle() async =>
      throw const AuthNotConfigured();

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

/// Signs the sync server in with Google's tokens, and out again.
abstract interface class ServerSession {
  Future<void> signIn({required String idToken, String? accessToken});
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
  Future<void> signOut() => _client.auth.signOut();
}

/// Design frame A2 เลือกบัญชี Google: the account chooser is the system's
/// own sheet, shown by `google_sign_in`. The ID token then opens a session
/// on the sync server.
class GoogleSignInAuthService implements AuthService {
  GoogleSignInAuthService({GoogleSignIn? google, this.server})
    : _google = google ?? GoogleSignIn.instance;

  final GoogleSignIn _google;
  final ServerSession? server;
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
  Future<GoogleAccount?> signInWithGoogle() async {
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
      return GoogleAccount(email: user.email, displayName: user.displayName);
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

/// Google sign-in only makes sense with somewhere to sync to.
final authServiceProvider = Provider<AuthService>(
  (_) => GoogleConfig.isConfigured && SupabaseConfig.isConfigured
      ? GoogleSignInAuthService(
          server: SupabaseSession(sb.Supabase.instance.client),
        )
      : const NotConfiguredAuthService(),
);

/// Null on first launch, before the user picked guest or Google.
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
  Future<bool> signInWithGoogle() async {
    final account = await _ref.read(authServiceProvider).signInWithGoogle();
    if (account == null) return false;
    await _db.transaction(() async {
      final name = account.displayName?.trim();
      if (name != null && name.isNotEmpty) {
        await _db.writeKv(KvKeys.displayName, name);
      }
      await _db.writeKv(KvKeys.email, account.email);
      await _db.writeKv(
        KvKeys.signedInAt,
        DateTime.now().toUtc().toIso8601String(),
      );
      await _db.writeKv(KvKeys.signInMode, SignInMode.google.name);
    });
    return true;
  }
}

final authActionsProvider = Provider(AuthActions.new);
