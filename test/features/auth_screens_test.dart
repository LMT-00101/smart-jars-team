// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_jars/app/router.dart';
import 'package:smart_jars/app/skins/app_skin.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/core/strings.dart';
import 'package:smart_jars/data/models/otp_challenge.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/auth/providers.dart';
import 'package:smart_jars/features/auth/screens/login_screen.dart';
import 'package:smart_jars/features/auth/screens/otp_screen.dart';
import 'package:smart_jars/features/auth/screens/register_screen.dart';

import '../helpers/mocks.dart';

const _phone = '0912345678';
const _authEmail = '0912345678@smartjars.example.com';

void main() {
  late MockAuthRepository auth;
  late MockUserRepository users;
  late MockOtpRepository otp;
  late ProviderContainer container;

  setUp(() {
    auth = signedOutAuth();
    users = MockUserRepository();
    otp = MockOtpRepository();
    container = ProviderContainer.test(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        userRepositoryProvider.overrideWithValue(users),
        otpRepositoryProvider.overrideWithValue(otp),
      ],
    );
    when(() => otp.requestOtp(any())).thenAnswer((_) async => testChallenge);
  });

  Future<void> pumpAt(WidgetTester tester, String location) async {
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
        GoRoute(
          path: Routes.register,
          builder: (_, _) => const RegisterScreen(),
          routes: [GoRoute(path: 'otp', builder: (_, _) => const OtpScreen())],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppSkin.classic.theme,
          routerConfig: router,
        ),
      ),
    );
  }

  Finder inner(String key) => find.descendant(
    of: find.byKey(Key(key)),
    matching: find.byType(TextFormField),
  );

  group('LoginScreen (phone + password)', () {
    testWidgets('validates phone and password', (tester) async {
      await pumpAt(tester, Routes.login);

      await tester.tap(find.byKey(const Key('login.submit')));
      await tester.pump();
      expect(find.text(S.phoneRequired), findsOneWidget);
      expect(find.text(S.passwordRequired), findsOneWidget);

      await tester.enterText(find.byKey(const Key('login.phone')), '12345');
      await tester.tap(find.byKey(const Key('login.submit')));
      await tester.pump();
      expect(find.text(S.phoneInvalid), findsOneWidget);
      verifyNever(
        () => auth.signIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );
    });

    testWidgets('signs in with the internal email of the phone', (
      tester,
    ) async {
      when(
        () => auth.signIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async {});
      when(() => users.getMe()).thenAnswer((_) async => testProfile);
      await pumpAt(tester, Routes.login);

      await tester.enterText(find.byKey(const Key('login.phone')), _phone);
      await tester.enterText(inner('login.password'), 'matkhau1');
      await tester.tap(find.byKey(const Key('login.submit')));
      await tester.pumpAndSettle();

      verify(() => auth.signIn(email: _authEmail, password: 'matkhau1'))
          .called(1);
      expect(container.read(sessionProvider).status, SessionStatus.signedIn);
    });

    testWidgets('shows one generic message for wrong credentials', (
      tester,
    ) async {
      when(
        () => auth.signIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenThrow(const AuthException('invalid_credentials'));
      await pumpAt(tester, Routes.login);

      await tester.enterText(find.byKey(const Key('login.phone')), _phone);
      await tester.enterText(inner('login.password'), 'sai');
      await tester.tap(find.byKey(const Key('login.submit')));
      await tester.pumpAndSettle();

      expect(
        find.text('Số điện thoại hoặc mật khẩu không đúng.'),
        findsOneWidget,
      );
    });
  });

  group('RegisterScreen', () {
    Future<void> fillForm(WidgetTester tester) async {
      await tester.enterText(find.byKey(const Key('register.name')), 'An');
      await tester.enterText(find.byKey(const Key('register.phone')), _phone);
      await tester.enterText(
        find.byKey(const Key('register.email')),
        'a@gmail.com',
      );
      await tester.enterText(inner('register.password'), 'matkhau1');
      await tester.enterText(inner('register.confirm'), 'matkhau1');
      await tester.ensureVisible(find.byKey(const Key('register.submit')));
      await tester.tap(find.byKey(const Key('register.submit')));
    }

    testWidgets('validates all fields', (tester) async {
      await pumpAt(tester, Routes.register);

      await tester.ensureVisible(find.byKey(const Key('register.submit')));
      await tester.tap(find.byKey(const Key('register.submit')));
      await tester.pump();

      expect(find.text(S.displayNameRequired), findsOneWidget);
      expect(find.text(S.phoneRequired), findsOneWidget);
      expect(find.text(S.emailRequired), findsOneWidget);
      expect(find.text(S.passwordRequired), findsNWidgets(2));
      verifyNever(() => otp.requestOtp(any()));
    });

    testWidgets('requests an OTP, shows the demo code, opens the OTP screen', (
      tester,
    ) async {
      await pumpAt(tester, Routes.register);
      await fillForm(tester);
      await tester.pump();
      await tester.pump();

      verify(() => otp.requestOtp(_phone)).called(1);
      expect(find.text(S.otpDemoTitle), findsOneWidget);
      expect(find.text('042917'), findsOneWidget);
      verifyNever(
        () => auth.register(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );

      await tester.tap(find.text(S.otpDemoOk));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text(S.otpTitle), findsOneWidget);
      expect(find.text(S.otpInstruction(_phone)), findsOneWidget);
    });

    testWidgets('shows phone_taken without opening the OTP screen', (
      tester,
    ) async {
      when(() => otp.requestOtp(any()))
          .thenThrow(const ApiException('phone_taken', statusCode: 409));
      await pumpAt(tester, Routes.register);
      await fillForm(tester);
      await tester.pumpAndSettle();

      expect(find.text(S.phoneTakenMessage), findsOneWidget);
      expect(find.text(S.otpDemoTitle), findsNothing);
    });
  });

  group('OtpScreen', () {
    const draft = RegistrationDraft(
      displayName: 'An',
      phone: _phone,
      email: 'a@gmail.com',
      password: 'matkhau1',
    );

    Future<void> openOtp(WidgetTester tester) async {
      await container.read(registrationProvider.notifier).start(draft);
      await pumpAt(tester, Routes.registerOtp);
    }

    testWidgets('wrong code shows an error and creates no account', (
      tester,
    ) async {
      when(
        () => otp.verifyOtp(
          phone: any(named: 'phone'),
          code: any(named: 'code'),
        ),
      ).thenThrow(const ApiException('otp_invalid', statusCode: 400));
      await openOtp(tester);

      await tester.enterText(find.byKey(const Key('otp.code')), '000000');
      await tester.pump();
      await tester.pump();

      expect(find.text('Mã OTP không đúng. Vui lòng thử lại.'), findsOneWidget);
      verifyNever(
        () => auth.register(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );
    });

    testWidgets('incomplete code is rejected locally', (tester) async {
      await openOtp(tester);

      await tester.enterText(find.byKey(const Key('otp.code')), '123');
      await tester.tap(find.byKey(const Key('otp.submit')));
      await tester.pump();

      expect(find.text(S.otpCodeInvalidFormat), findsOneWidget);
      verifyNever(
        () => otp.verifyOtp(
          phone: any(named: 'phone'),
          code: any(named: 'code'),
        ),
      );
    });

    testWidgets('right code creates the account', (tester) async {
      when(
        () => otp.verifyOtp(
          phone: any(named: 'phone'),
          code: any(named: 'code'),
        ),
      ).thenAnswer((_) async {});
      when(
        () => auth.register(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async {});
      when(
        () => users.createProfile(
          displayName: any(named: 'displayName'),
          phone: any(named: 'phone'),
          email: any(named: 'email'),
        ),
      ).thenAnswer((_) async => testProfile);
      await openOtp(tester);

      await tester.enterText(find.byKey(const Key('otp.code')), '042917');
      await tester.pump();
      await tester.pump();

      verify(() => otp.verifyOtp(phone: _phone, code: '042917')).called(1);
      verify(() => auth.register(email: _authEmail, password: 'matkhau1'))
          .called(1);
      expect(container.read(sessionProvider).status, SessionStatus.signedIn);
    });

    testWidgets('resend is available after the 30 s countdown', (tester) async {
      await openOtp(tester);

      expect(find.text(S.otpResendIn(30)), findsOneWidget);
      expect(find.byKey(const Key('otp.resend')), findsNothing);

      await tester.pump(const Duration(seconds: 10));
      expect(find.text(S.otpResendIn(20)), findsOneWidget);

      await tester.pump(const Duration(seconds: 20));
      expect(find.byKey(const Key('otp.resend')), findsOneWidget);

      const next = OtpChallenge(
        expiresIn: Duration(minutes: 5),
        resendAfter: Duration(seconds: 30),
        demoCode: '555555',
      );
      when(() => otp.requestOtp(any())).thenAnswer((_) async => next);
      await tester.tap(find.byKey(const Key('otp.resend')));
      await tester.pump();
      await tester.pump();

      expect(find.text('555555'), findsOneWidget);
      await tester.tap(find.text(S.otpDemoOk));
      await tester.pump();
      expect(find.text(S.otpResendIn(30)), findsOneWidget);
      verify(() => otp.requestOtp(_phone)).called(2);
    });

    testWidgets('without a draft, offers to go back to the form', (
      tester,
    ) async {
      await pumpAt(tester, Routes.registerOtp);
      expect(find.text(S.otpSessionMissing), findsOneWidget);
      expect(find.text(S.otpBackToRegister), findsOneWidget);
    });
  });
}
