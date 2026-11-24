import 'package:flutter_test/flutter_test.dart';
import 'package:smart_jars/app/router.dart';
import 'package:smart_jars/features/auth/providers.dart';

void main() {
  test('unknown session stays on splash', () {
    expect(redirectFor(SessionStatus.unknown, Routes.splash), isNull);
    expect(redirectFor(SessionStatus.unknown, Routes.home), Routes.splash);
    expect(redirectFor(SessionStatus.unknown, Routes.login), Routes.splash);
  });

  test('signed out can only see login and register', () {
    expect(redirectFor(SessionStatus.signedOut, Routes.login), isNull);
    expect(redirectFor(SessionStatus.signedOut, Routes.register), isNull);
    expect(redirectFor(SessionStatus.signedOut, Routes.registerOtp), isNull);
    expect(redirectFor(SessionStatus.signedOut, Routes.forgotPassword), isNull);
    expect(redirectFor(SessionStatus.signedOut, Routes.splash), Routes.login);
    expect(redirectFor(SessionStatus.signedOut, Routes.settings), Routes.login);
  });

  test('signed in goes to home from auth pages and splash', () {
    expect(redirectFor(SessionStatus.signedIn, Routes.splash), Routes.home);
    expect(redirectFor(SessionStatus.signedIn, Routes.login), Routes.home);
    expect(redirectFor(SessionStatus.signedIn, Routes.register), Routes.home);
    expect(
      redirectFor(SessionStatus.signedIn, Routes.registerOtp),
      Routes.home,
    );
    expect(
      redirectFor(SessionStatus.signedIn, Routes.forgotPassword),
      Routes.home,
    );
    expect(redirectFor(SessionStatus.signedIn, Routes.history), isNull);
  });
}
