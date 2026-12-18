import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../test/test_helper.dart';

// Shared fakes for the mock-backed integration tests. google_sign_in_mocks is
// not used because its account fake does not implement the v7
// `authorizationClient` API that AuthService.signInWithGoogle relies on.

// ignore: must_be_immutable
class MockUserWithNoPhoto extends MockUser {
  MockUserWithNoPhoto({
    super.isEmailVerified,
    super.uid,
    super.email,
    super.displayName,
    super.providerData,
  });

  int sendEmailVerificationCalls = 0;

  @override
  String? get photoURL => null;

  @override
  Future<void> sendEmailVerification([ActionCodeSettings? actionCodeSettings]) {
    sendEmailVerificationCalls++;
    return super.sendEmailVerification(actionCodeSettings);
  }
}

/// [MockFirebaseAuth] whose [createUserWithEmailAndPassword] builds a
/// [MockUserWithNoPhoto] instead of a plain [MockUser], avoiding the live
/// Imgur fallback `photoURL` during post-sign-up onboarding.
class MockFirebaseAuthWithNoPhoto extends MockFirebaseAuth {
  MockFirebaseAuthWithNoPhoto({
    super.signedIn,
    super.mockUser,
    super.signInMethodsForEmail,
    this.verifyEmailAutomatically = true,
  }) : super(verifyEmailAutomatically: verifyEmailAutomatically);

  final bool verifyEmailAutomatically;

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    mockUser = MockUserWithNoPhoto(
      email: email,
      displayName: 'Mock User',
      isEmailVerified: verifyEmailAutomatically,
      providerData: [FakeUserInfo('password')],
    );
    return signInWithCredential(null);
  }
}

class FakeGoogleSignInAuthorizationClient extends Fake
    implements GoogleSignInAuthorizationClient {
  @override
  Future<GoogleSignInClientAuthorization?> authorizationForScopes(
    List<String> scopes,
  ) async {
    return const GoogleSignInClientAuthorization(
      accessToken: 'fake-access-token',
    );
  }

  @override
  Future<GoogleSignInClientAuthorization> authorizeScopes(
    List<String> scopes,
  ) async {
    return const GoogleSignInClientAuthorization(
      accessToken: 'fake-access-token',
    );
  }
}

class FakeGoogleSignInAccount extends Fake implements GoogleSignInAccount {
  @override
  String get id => 'fake-google-id';

  @override
  String get email => 'e2e@example.com';

  @override
  String? get displayName => 'E2E User';

  @override
  String? get photoUrl => null;

  @override
  GoogleSignInAuthentication get authentication =>
      const GoogleSignInAuthentication(idToken: 'fake-id-token');

  @override
  GoogleSignInAuthorizationClient get authorizationClient =>
      FakeGoogleSignInAuthorizationClient();
}

class FakeGoogleSignIn extends Fake implements GoogleSignIn {
  /// When set, [authenticate] throws this instead of returning an account.
  Object? authenticateError;
  int authenticateCalls = 0;
  int signOutCalls = 0;

  @override
  Future<GoogleSignInAccount> authenticate({
    List<String> scopeHint = const <String>[],
  }) async {
    authenticateCalls++;
    final error = authenticateError;
    if (error != null) throw error;
    return FakeGoogleSignInAccount();
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}
