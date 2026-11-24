// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_jars/app/router.dart';
import 'package:smart_jars/app/skins/app_skin.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/core/strings.dart';
import 'package:smart_jars/data/models/otp_challenge.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/data/services/api_client.dart';
import 'package:smart_jars/features/auth/providers.dart';
import 'package:smart_jars/features/auth/screens/forgot_password_screen.dart';
import 'package:smart_jars/features/auth/screens/login_screen.dart';
import 'package:smart_jars/features/settings/screens/account_settings_screen.dart';

import '../helpers/mocks.dart';

/// Phase 6b: forgotten password (screens + errors) and the token refresh
/// after a password change in the settings.
void main() {
  const phone = '0912345678';
  const challenge = OtpChallenge(
    expiresIn: Duration(minutes: 5),
    resendAfter: Duration(seconds: 60),
    demoCode: '042917',
  );

  group('Forgot password', () {
    late MockOtpRepository otp;
    late ProviderContainer container;

    setUp(() async {
      otp = MockOtpRepository();
      when(() => otp.requestPasswordReset(any()))
          .thenAnswer((_) async => challenge);
      when(
        () => otp.resetPassword(
          phone: any(named: 'phone'),
          otp: any(named: 'otp'),
          newPassword: any(named: 'newPassword'),
        ),
      ).thenAnswer((_) async {});
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          otpRepositoryProvider.overrideWithValue(otp),
          authRepositoryProvider.overrideWithValue(signedOutAuth()),
          userRepositoryProvider.overrideWithValue(MockUserRepository()),
        ],
      );
    });

    Future<void> pumpAt(
      WidgetTester tester,
      String location, {
      Object? extra,
      AppSkin skin = AppSkin.classic,
    }) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: location,
        initialExtra: extra,
        routes: [
          GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
          GoRoute(
            path: Routes.register,
            builder: (_, _) => const Scaffold(body: Text('REGISTER')),
          ),
          GoRoute(
            path: Routes.forgotPassword,
            builder: (_, state) =>
                ForgotPasswordScreen(initialPhone: state.extra as String?),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(theme: skin.theme, routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder byKey(String key) => find.byKey(Key(key));

    /// Step 1 with [phone] → closes the demo dialog → step 2.
    Future<void> requestCode(WidgetTester tester) async {
      await tester.enterText(byKey('forgot.phone'), phone);
      await tester.tap(byKey('forgot.send'));
      await tester.pumpAndSettle();
      if (find.text(S.otpDemoOk).evaluate().isNotEmpty) {
        await tester.tap(find.text(S.otpDemoOk));
        await tester.pumpAndSettle();
      }
    }

    Future<void> fillReset(
      WidgetTester tester, {
      String code = '042917',
      String password = 'matkhaumoi9',
      String? confirm,
    }) async {
      await tester.enterText(byKey('forgot.code'), code);
      await tester.enterText(
        find.descendant(
          of: byKey('forgot.password'),
          matching: find.byType(TextFormField),
        ),
        password,
      );
      await tester.enterText(
        find.descendant(
          of: byKey('forgot.confirm'),
          matching: find.byType(TextFormField),
        ),
        confirm ?? password,
      );
      await tester.ensureVisible(byKey('forgot.reset'));
      await tester.tap(byKey('forgot.reset'));
      await tester.pumpAndSettle();
    }

    testWidgets('"Quên mật khẩu?" on sign-in keeps the typed phone', (
      tester,
    ) async {
      await pumpAt(tester, Routes.login);
      await tester.enterText(find.byKey(const Key('login.phone')), phone);
      await tester.tap(byKey('login.forgot'));
      await tester.pumpAndSettle();
      expect(find.text(S.forgotPasswordTitle), findsOneWidget);
      expect(find.widgetWithText(TextFormField, phone), findsOneWidget);
    });

    testWidgets('phone → demo code → new password → back to sign-in', (
      tester,
    ) async {
      await pumpAt(tester, Routes.forgotPassword);
      await tester.enterText(byKey('forgot.phone'), phone);
      await tester.tap(byKey('forgot.send'));
      await tester.pumpAndSettle();
      expect(find.text(S.otpDemoTitle), findsOneWidget);
      expect(find.text('042917'), findsOneWidget);
      await tester.tap(find.text(S.otpDemoOk));
      await tester.pumpAndSettle();
      expect(find.text(S.resetCodeFor(phone)), findsOneWidget);

      await fillReset(tester);

      verify(
        () => otp.resetPassword(
          phone: phone,
          otp: '042917',
          newPassword: 'matkhaumoi9',
        ),
      ).called(1);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text(S.passwordResetDone), findsOneWidget);
    });

    testWidgets('no demo code (unregistered or real SMS): generic message', (
      tester,
    ) async {
      when(() => otp.requestPasswordReset(any())).thenAnswer(
        (_) async => const OtpChallenge(
          expiresIn: Duration(minutes: 5),
          resendAfter: Duration(seconds: 60),
        ),
      );
      await pumpAt(tester, Routes.forgotPassword);
      await requestCode(tester);
      expect(find.text(S.resetCodeSentGeneric), findsOneWidget);
      expect(find.text(S.otpDemoTitle), findsNothing);
      expect(byKey('forgot.code'), findsOneWidget);
    });

    testWidgets('confirmation mismatch and weak password stop at the form', (
      tester,
    ) async {
      await pumpAt(tester, Routes.forgotPassword);
      await requestCode(tester);
      await fillReset(tester, confirm: 'khac12345');
      expect(find.text(S.confirmPasswordMismatch), findsOneWidget);
      await fillReset(tester, password: 'abcdefgh');
      expect(find.text(S.passwordNeedsLetterAndDigit), findsOneWidget);
      await fillReset(tester, code: '123');
      expect(find.text(S.otpCodeInvalidFormat), findsOneWidget);
      verifyNever(
        () => otp.resetPassword(
          phone: any(named: 'phone'),
          otp: any(named: 'otp'),
          newPassword: any(named: 'newPassword'),
        ),
      );
    });

    for (final (code, status) in [
      ('otp_invalid', 400),
      ('otp_expired', 400),
      ('too_many_attempts', 429),
      ('weak_password', 422),
      ('reset_failed', 503),
    ]) {
      testWidgets('server error $code is shown in Vietnamese', (tester) async {
        when(
          () => otp.resetPassword(
            phone: any(named: 'phone'),
            otp: any(named: 'otp'),
            newPassword: any(named: 'newPassword'),
          ),
        ).thenThrow(ApiException(code, statusCode: status));
        await pumpAt(tester, Routes.forgotPassword);
        await requestCode(tester);
        await fillReset(tester);
        expect(find.text(S.errorMessage(AppException(code))), findsOneWidget);
        expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      });
    }

    testWidgets('rate_limited: message with the wait and a countdown', (
      tester,
    ) async {
      when(() => otp.requestPasswordReset(any())).thenThrow(
        const ApiException(
          'rate_limited',
          statusCode: 429,
          retryAfter: Duration(seconds: 42),
        ),
      );
      await pumpAt(tester, Routes.forgotPassword);
      await tester.enterText(byKey('forgot.phone'), phone);
      await tester.tap(byKey('forgot.send'));
      await tester.pumpAndSettle();
      expect(find.textContaining(S.retryAfterSeconds(42)), findsOneWidget);
      expect(find.text(S.otpResendIn(42)), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.descendant(
          of: byKey('forgot.send'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(button.onPressed, isNull);

      await tester.pump(const Duration(seconds: 42));
      expect(find.text(S.sendResetCode), findsOneWidget);
    });

    testWidgets('"Gửi lại mã" waits for resendAfter, then asks again', (
      tester,
    ) async {
      await pumpAt(tester, Routes.forgotPassword);
      await requestCode(tester);
      expect(find.text(S.otpResendIn(60)), findsOneWidget);
      await tester.pump(const Duration(seconds: 60));
      await tester.pump();
      await tester.ensureVisible(byKey('forgot.resend'));
      await tester.tap(byKey('forgot.resend'));
      await tester.pumpAndSettle();
      verify(() => otp.requestPasswordReset(phone)).called(2);
    });

    for (final skin in AppSkin.values) {
      testWidgets('both steps render under ${skin.name}', (tester) async {
        await pumpAt(tester, Routes.forgotPassword, skin: skin);
        expect(tester.takeException(), isNull);
        await requestCode(tester);
        expect(byKey('forgot.reset'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Password changed in the settings', () {
    testWidgets('the next API call refreshes the token once and succeeds', (
      tester,
    ) async {
      final auth = signedInAuth();
      var passwordChanged = false;
      final forceRefreshes = <bool>[];
      when(() => auth.idToken(forceRefresh: any(named: 'forceRefresh')))
          .thenAnswer((invocation) async {
            final force = invocation.namedArguments[#forceRefresh] as bool;
            forceRefreshes.add(force);
            // Cached token until a refresh is forced.
            return force ? 'new' : 'old';
          });
      when(
        () => auth.changePassword(
          currentPassword: any(named: 'currentPassword'),
          newPassword: any(named: 'newPassword'),
        ),
      ).thenAnswer((_) async => passwordChanged = true);

      // Backend: tokens issued before the change are revoked.
      final httpClient = MockHttpClient();
      registerFallbackValue(FakeBaseRequest());
      final authHeaders = <String?>[];
      when(() => httpClient.send(any())).thenAnswer((invocation) async {
        final request =
            invocation.positionalArguments.first as http.BaseRequest;
        final header = request.headers['Authorization'];
        authHeaders.add(header);
        if (passwordChanged && header == 'Bearer old') {
          return jsonResponse(401, {
            'error': 'token_revoked',
            'message': 'revoked',
          });
        }
        return jsonResponse(200, testProfile.toMap());
      });

      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authRepositoryProvider.overrideWithValue(auth),
          apiClientProvider.overrideWithValue(
            ApiClient(
              baseUrl: 'https://api.test/api/v1',
              httpClient: httpClient,
              tokenProvider: ({bool forceRefresh = false}) =>
                  auth.idToken(forceRefresh: forceRefresh),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(sessionProvider.notifier).restore();
      expect(container.read(sessionProvider).status, SessionStatus.signedIn);

      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppSkin.classic.theme,
            home: const AccountSettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, S.currentPassword),
        'matkhau1',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, S.newPassword),
        'matkhau2',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, S.confirmNewPassword),
        'matkhau2',
      );
      final button = find.widgetWithText(FilledButton, S.changePassword);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text(S.passwordChanged), findsOneWidget);

      // Next API call: old token → 401 token_revoked → getIdToken(true) → retry once.
      forceRefreshes.clear();
      authHeaders.clear();
      await tester.runAsync(
        () => container.read(sessionProvider.notifier).refreshProfile(),
      );

      expect(authHeaders, ['Bearer old', 'Bearer new']);
      expect(forceRefreshes, [false, true]);
      expect(container.read(sessionProvider).status, SessionStatus.signedIn);
      verifyNever(() => auth.signOut());
    });
  });
}
