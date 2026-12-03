import 'package:financial_wallet/features/auth/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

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
  int signOuts = 0;

  @override
  Future<void> signIn({required String idToken, String? accessToken}) async =>
      this.idToken = idToken;

  @override
  Future<void> signOut() async => signOuts++;
}

void main() {
  test('picking an account returns its name and email', () async {
    final platform = _FakeGooglePlatform(_picked);
    GoogleSignInPlatform.instance = platform;
    final auth = GoogleSignInAuthService();

    final account = await auth.signInWithGoogle();
    expect(account!.email, 'somchai.j@gmail.com');
    expect(account.displayName, 'สมชาย ใจดี');

    await auth.signInWithGoogle();
    expect(platform.inits, 1, reason: 'initialised once');
  });

  test('the ID token opens the sync server session', () async {
    GoogleSignInPlatform.instance = _FakeGooglePlatform(_picked);
    final session = _FakeSession();
    final auth = GoogleSignInAuthService(server: session);
    await auth.signInWithGoogle();
    expect(session.idToken, 'token');
    await auth.signOut();
    expect(session.signOuts, 1);
  });

  test('closing the chooser is a cancel, not an error', () async {
    GoogleSignInPlatform.instance = _FakeGooglePlatform(
      _throws(GoogleSignInExceptionCode.canceled),
    );
    expect(await GoogleSignInAuthService().signInWithGoogle(), isNull);
  });

  test('bad client setup reads as not configured', () async {
    GoogleSignInPlatform.instance = _FakeGooglePlatform(
      _throws(GoogleSignInExceptionCode.clientConfigurationError),
    );
    await expectLater(
      GoogleSignInAuthService().signInWithGoogle(),
      throwsA(isA<AuthNotConfigured>()),
    );
  });

  test('other failures surface', () async {
    GoogleSignInPlatform.instance = _FakeGooglePlatform(
      _throws(GoogleSignInExceptionCode.unknownError),
    );
    await expectLater(
      GoogleSignInAuthService().signInWithGoogle(),
      throwsA(isA<GoogleSignInException>()),
    );
  });

  test('sign out never throws', () async {
    final platform = _FakeGooglePlatform(_picked)..failSignOut = true;
    GoogleSignInPlatform.instance = platform;
    await GoogleSignInAuthService().signOut();
    expect(platform.signOuts, 1);
  });
}
