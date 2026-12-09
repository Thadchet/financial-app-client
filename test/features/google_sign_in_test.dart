import 'package:financial_wallet/features/auth/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// Stands in for the native plugin that shows the A2 system chooser.
class _FakeGooglePlatform extends GoogleSignInPlatform {
  _FakeGooglePlatform(this.onAuthenticate);

  final Future<AuthenticationResults> Function() onAuthenticate;
  int inits = 0;
  int signOuts = 0;
  bool failSignOut = false;

  @override
  Future<void> init(InitParameters params) async => inits++;

  @override
  bool supportsAuthenticate() => true;

  @override
  Future<AuthenticationResults> authenticate(AuthenticateParameters params) =>
      onAuthenticate();

  @override
  Future<AuthenticationResults?>? attemptLightweightAuthentication(
    AttemptLightweightAuthenticationParameters params,
  ) => null;

  @override
  bool authorizationRequiresUserInteraction() => false;

  @override
  Future<ClientAuthorizationTokenData?> clientAuthorizationTokensForScopes(
    ClientAuthorizationTokensForScopesParameters params,
  ) async => null;

  @override
  Future<ServerAuthorizationTokenData?> serverAuthorizationTokensForScopes(
    ServerAuthorizationTokensForScopesParameters params,
  ) async => null;

  @override
  Future<void> signOut(SignOutParams params) async {
    signOuts++;
    if (failSignOut) throw StateError('offline');
  }

  @override
  Future<void> disconnect(DisconnectParams params) async {}
}

Future<AuthenticationResults> _picked() async => const AuthenticationResults(
  user: GoogleSignInUserData(
    email: 'somchai.j@gmail.com',
    id: '1',
    displayName: 'สมชาย ใจดี',
  ),
  authenticationTokens: AuthenticationTokenData(idToken: 'token'),
);

Future<AuthenticationResults> Function() _throws(
  GoogleSignInExceptionCode code,
) =>
    () async => throw GoogleSignInException(code: code);

class _FakeSession implements ServerSession {
  String? idToken;
  String? nonce;
  int signOuts = 0;

  @override
  Future<void> signIn({required String idToken, String? accessToken}) async =>
      this.idToken = idToken;

  @override
  Future<String?> signInWithApple({
    required String idToken,
    required String nonce,
  }) async {
    this.idToken = idToken;
    this.nonce = nonce;
    return 'relay@privaterelay.appleid.com';
  }

  String? revokedCode;

  @override
  Future<void> revokeApple(String authorizationCode) async =>
      revokedCode = authorizationCode;

  @override
  Future<void> signOut() async => signOuts++;
}

void main() {
  test('picking an account returns its name and email', () async {
    final platform = _FakeGooglePlatform(_picked);
    GoogleSignInPlatform.instance = platform;
    final auth = NativeAuthService();

    final account = await auth.signInWithGoogle();
    expect(account!.email, 'somchai.j@gmail.com');
    expect(account.displayName, 'สมชาย ใจดี');

    await auth.signInWithGoogle();
    expect(platform.inits, 1, reason: 'initialised once');
  });

  test('the ID token opens the sync server session', () async {
    GoogleSignInPlatform.instance = _FakeGooglePlatform(_picked);
    final session = _FakeSession();
    final auth = NativeAuthService(server: session);
    await auth.signInWithGoogle();
    expect(session.idToken, 'token');
    await auth.signOut();
    expect(session.signOuts, 1);
  });

  test('closing the chooser is a cancel, not an error', () async {
    GoogleSignInPlatform.instance = _FakeGooglePlatform(
      _throws(GoogleSignInExceptionCode.canceled),
    );
    expect(await NativeAuthService().signInWithGoogle(), isNull);
  });

  test('bad client setup reads as not configured', () async {
    GoogleSignInPlatform.instance = _FakeGooglePlatform(
      _throws(GoogleSignInExceptionCode.clientConfigurationError),
    );
    await expectLater(
      NativeAuthService().signInWithGoogle(),
      throwsA(isA<AuthNotConfigured>()),
    );
  });

  test('other failures surface', () async {
    GoogleSignInPlatform.instance = _FakeGooglePlatform(
      _throws(GoogleSignInExceptionCode.unknownError),
    );
    await expectLater(
      NativeAuthService().signInWithGoogle(),
      throwsA(isA<GoogleSignInException>()),
    );
  });

  test('sign out never throws', () async {
    final platform = _FakeGooglePlatform(_picked)..failSignOut = true;
    GoogleSignInPlatform.instance = platform;
    await NativeAuthService().signOut();
    expect(platform.signOuts, 1);
  });

  group('Apple', () {
    AppleCredentialRequest credential({
      String? email,
      String? given,
      void Function(String? nonce)? onNonce,
    }) => ({required scopes, nonce}) async {
      onNonce?.call(nonce);
      return AuthorizationCredentialAppleID(
        userIdentifier: '001',
        givenName: given,
        familyName: given == null ? null : 'ใจดี',
        authorizationCode: 'code',
        email: email,
        identityToken: 'apple-token',
        state: null,
      );
    };

    test('first sign-in returns the name and email Apple shares', () async {
      final account = await NativeAuthService(
        apple: credential(email: 'a@icloud.com', given: 'สมชาย'),
      ).signInWithApple();
      expect(account!.email, 'a@icloud.com');
      expect(account.displayName, 'สมชาย ใจดี');
    });

    test('later sign-ins take the email from the server', () async {
      final session = _FakeSession();
      String? hashed;
      final account = await NativeAuthService(
        server: session,
        apple: credential(onNonce: (n) => hashed = n),
      ).signInWithApple();
      expect(session.idToken, 'apple-token');
      expect(account!.email, 'relay@privaterelay.appleid.com');
      expect(account.displayName, isNull);
      expect(hashed, isNot(session.nonce), reason: 'Apple gets the hash');
      expect(hashed, hasLength(64));
    });

    test('revoking sends a fresh authorization code to the server', () async {
      final session = _FakeSession();
      final ok = await NativeAuthService(
        server: session,
        apple: credential(),
      ).revokeApple();
      expect(ok, isTrue);
      expect(session.revokedCode, 'code');
    });

    test('cancelling the revoke sheet changes nothing', () async {
      final session = _FakeSession();
      final ok = await NativeAuthService(
        server: session,
        apple: ({required scopes, nonce}) async =>
            throw const SignInWithAppleAuthorizationException(
              code: AuthorizationErrorCode.canceled,
              message: 'canceled',
            ),
      ).revokeApple();
      expect(ok, isFalse);
      expect(session.revokedCode, isNull);
    });

    test('closing the sheet is a cancel', () async {
      final account = await NativeAuthService(
        apple: ({required scopes, nonce}) async =>
            throw const SignInWithAppleAuthorizationException(
              code: AuthorizationErrorCode.canceled,
              message: 'canceled',
            ),
      ).signInWithApple();
      expect(account, isNull);
    });
  });

  test('Google is not configured when this build has no client', () async {
    await expectLater(
      NativeAuthService(googleEnabled: false).signInWithGoogle(),
      throwsA(isA<AuthNotConfigured>()),
    );
  });
}
