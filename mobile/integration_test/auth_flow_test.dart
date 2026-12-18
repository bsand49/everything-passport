import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:material_ui/material_ui.dart';
import 'package:everything_passport/main.dart' as app;
import 'package:everything_passport/models/user_profile.dart';
import 'package:everything_passport/screens/home_screen.dart';
import 'package:everything_passport/screens/login_screen.dart';
import 'package:everything_passport/screens/settings_screen.dart';
import 'package:everything_passport/screens/signup_screen.dart';
import 'package:everything_passport/screens/user_profile_screen.dart';
import 'package:everything_passport/services/auth_service.dart';
import 'package:everything_passport/widgets/email_verification_banner.dart';

import '../test/test_helper.dart';
import 'test_fakes.dart';

// Mock-backed end-to-end coverage for email/password sign-in, sign-up
// verification banner, sign-out, and the AuthWrapper routing matrix: the real
// widget tree, AuthService, auth/profile streams, and route selection run on
// device while the FirebaseAuth and GoogleSignIn plugin layers are faked (see
// google_sign_in_test.dart).

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late MockFirebaseAuth mockAuth;
  late FakeGoogleSignIn fakeGoogleSignIn;
  late FakeUserProfileService fakeProfileService;
  late AuthService authService;

  setUp(() {
    mockAuth = MockFirebaseAuth(mockUser: MockUserWithNoPhoto());
    fakeGoogleSignIn = FakeGoogleSignIn();
    fakeProfileService = FakeUserProfileService();
    authService = AuthService(auth: mockAuth, googleSignIn: fakeGoogleSignIn);
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      app.MyApp(
        authService: authService,
        userProfileService: fakeProfileService,
        metadataService: FakeMetadataService(),
        cacheService: FakeCacheService(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> signInWithEmail(WidgetTester tester) async {
    await tester.enterText(
      find.byKey(const Key('emailField')),
      'e2e@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('passwordField')),
      'password123',
    );
    await tester.pump();
    // Dismiss the soft keyboard first — on smaller viewports it can keep
    // covering the submit button even after ensureVisible scrolls.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pumpAndSettle();
  }

  group('Email/password sign-in', () {
    testWidgets('routes to home when the profile is complete', (tester) async {
      fakeProfileService.emitProfile(
        UserProfile(
          userId: 'test_user',
          username: 'e2e_user',
          firstName: 'E2E',
          lastName: 'User',
        ),
      );
      await pumpApp(tester);
      expect(find.byType(LoginScreen), findsOneWidget);

      await signInWithEmail(tester);

      expect(mockAuth.currentUser, isNotNull);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    });

    testWidgets('routes to profile onboarding when no profile exists', (
      tester,
    ) async {
      await pumpApp(tester);
      expect(find.byType(LoginScreen), findsOneWidget);

      await signInWithEmail(tester);

      expect(mockAuth.currentUser, isNotNull);
      expect(find.byType(UserProfileScreen), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(HomeScreen), findsNothing);
    });

    testWidgets('routes to profile onboarding when the profile is incomplete', (
      tester,
    ) async {
      // Username is set but names are empty, so isIncomplete is true and the
      // onboarding form prefills the username — proving this profile (not a
      // null one) reached AuthWrapper.
      fakeProfileService.emitProfile(
        const UserProfile(
          userId: 'test_user',
          username: 'e2e_user',
          firstName: '',
          lastName: '',
        ),
      );
      await pumpApp(tester);
      expect(find.byType(LoginScreen), findsOneWidget);

      await signInWithEmail(tester);

      expect(mockAuth.currentUser, isNotNull);
      expect(find.byType(UserProfileScreen), findsOneWidget);
      expect(find.text('Complete Your Profile'), findsOneWidget);
      expect(find.text('e2e_user'), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(HomeScreen), findsNothing);
    });
  });

  group('Email verification banner', () {
    testWidgets('shows banner after sign-up and starts resend on cooldown', (
      tester,
    ) async {
      mockAuth = MockFirebaseAuthWithNoPhoto(verifyEmailAutomatically: false);
      authService = AuthService(auth: mockAuth, googleSignIn: fakeGoogleSignIn);

      await pumpApp(tester);
      expect(find.byType(LoginScreen), findsOneWidget);

      await tester.ensureVisible(find.text("Don't have an account? Sign Up"));
      await tester.pumpAndSettle();
      await tester.tap(find.text("Don't have an account? Sign Up"));
      await tester.pumpAndSettle();
      expect(find.byType(SignUpScreen), findsOneWidget);

      await tester.enterText(
        find.byKey(SignUpScreen.emailFieldKey),
        'newuser@example.com',
      );
      await tester.enterText(
        find.byKey(SignUpScreen.passwordFieldKey),
        'password123',
      );
      await tester.enterText(
        find.byKey(SignUpScreen.confirmPasswordFieldKey),
        'password123',
      );
      await tester.pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(SignUpScreen.signUpButtonKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(SignUpScreen.signUpButtonKey));
      await tester.pumpAndSettle();

      final signedUpUser = mockAuth.currentUser as MockUserWithNoPhoto?;
      expect(signedUpUser, isNotNull);
      expect(signedUpUser!.sendEmailVerificationCalls, 1);
      expect(find.byType(SignUpScreen), findsNothing);
      expect(find.byType(UserProfileScreen), findsOneWidget);
      expect(find.byType(EmailVerificationBanner), findsOneWidget);
      expect(find.text('Verify your email address'), findsOneWidget);
      expect(
        find.text(
          'Account created. Verification email sent — check your inbox.',
        ),
        findsOneWidget,
      );

      final cooldownButton = find.ancestor(
        of: find.textContaining('Resend ('),
        matching: find.byType(TextButton),
      );
      expect(cooldownButton, findsOneWidget);
      expect(tester.widget<TextButton>(cooldownButton).onPressed, isNull);
    });

    testWidgets(
      'resends verification email and disables resend during cooldown',
      (tester) async {
        final unverifiedUser = MockUserWithNoPhoto(
          isEmailVerified: false,
          providerData: [FakeUserInfo('password')],
        );
        mockAuth = MockFirebaseAuth(mockUser: unverifiedUser);
        authService = AuthService(
          auth: mockAuth,
          googleSignIn: fakeGoogleSignIn,
        );
        fakeProfileService.emitProfile(
          const UserProfile(
            userId: 'test_user',
            username: 'e2e_user',
            firstName: 'E2E',
            lastName: 'User',
          ),
        );

        await pumpApp(tester);
        await signInWithEmail(tester);

        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(EmailVerificationBanner), findsOneWidget);
        expect(find.text('Verify your email address'), findsOneWidget);

        final resendButton = find.widgetWithText(TextButton, 'Resend');
        expect(resendButton, findsOneWidget);
        expect(tester.widget<TextButton>(resendButton).onPressed, isNotNull);

        await tester.tap(resendButton);
        await tester.pumpAndSettle();

        expect(unverifiedUser.sendEmailVerificationCalls, 1);
        expect(
          find.text('Verification email sent. Check your inbox.'),
          findsOneWidget,
        );

        final cooldownButton = find.ancestor(
          of: find.textContaining('Resend ('),
          matching: find.byType(TextButton),
        );
        expect(cooldownButton, findsOneWidget);
        expect(tester.widget<TextButton>(cooldownButton).onPressed, isNull);
      },
    );
  });

  group('Sign-out', () {
    testWidgets('signs out from settings and returns to login screen', (
      tester,
    ) async {
      fakeProfileService.emitProfile(
        const UserProfile(
          userId: 'test_user',
          username: 'e2e_user',
          firstName: 'E2E',
          lastName: 'User',
        ),
      );
      await pumpApp(tester);
      await signInWithEmail(tester);

      expect(find.byType(HomeScreen), findsOneWidget);

      await tester.tap(find.byIcon(Icons.settings));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);

      await tester.ensureVisible(find.text('Logout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Logout'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Are you sure you want to log out?'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(TextButton, 'Logout'),
        ),
      );
      await tester.pumpAndSettle();

      expect(fakeGoogleSignIn.signOutCalls, 1);
      expect(mockAuth.currentUser, isNull);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.byType(SettingsScreen), findsNothing);
    });
  });
}
