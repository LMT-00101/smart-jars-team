import 'package:flutter_test/flutter_test.dart';
import 'package:smart_jars/core/strings.dart';
import 'package:smart_jars/core/validators.dart';

void main() {
  group('jarName', () {
    test('required and at most 30 characters', () {
      expect(Validators.jarName(null), S.jarNameRequired);
      expect(Validators.jarName('  '), S.jarNameRequired);
      expect(Validators.jarName('a' * 31), S.jarNameTooLong);
      expect(Validators.jarName(' Du lịch '), isNull);
    });
  });

  group('amount', () {
    test('required, positive, not above the balance', () {
      expect(Validators.amount(null), S.amountRequired);
      expect(Validators.amount(0), S.amountPositive);
      expect(Validators.amount(-5), S.amountPositive);
      expect(Validators.amount(50000), isNull);
      expect(Validators.amount(50000, max: 50000), isNull);
      expect(Validators.amount(50001, max: 50000), S.amountOverBalance);
    });
  });

  group('displayName', () {
    test('required and at most 50 characters', () {
      expect(Validators.displayName(null), S.displayNameRequired);
      expect(Validators.displayName('   '), S.displayNameRequired);
      expect(Validators.displayName('a' * 51), S.displayNameTooLong);
      expect(Validators.displayName('Nguyễn Văn A'), isNull);
    });
  });

  group('email', () {
    test('validates format', () {
      expect(Validators.email(''), S.emailRequired);
      expect(Validators.email('abc'), S.emailInvalid);
      expect(Validators.email('a@b'), S.emailInvalid);
      expect(Validators.email('a b@c.com'), S.emailInvalid);
      expect(Validators.email(' user@example.com '), isNull);
    });
  });

  group('phone', () {
    test('10 digits starting with 0', () {
      expect(Validators.phone(''), S.phoneRequired);
      expect(Validators.phone('912345678'), S.phoneInvalid);
      expect(Validators.phone('1912345678'), S.phoneInvalid);
      expect(Validators.phone('09123456789'), S.phoneInvalid);
      expect(Validators.phone('09123a5678'), S.phoneInvalid);
      expect(Validators.phone('0912345678'), isNull);
    });
  });

  group('password', () {
    test('at least 8 characters with letters and digits', () {
      expect(Validators.password(''), S.passwordRequired);
      expect(Validators.password('abc123'), S.passwordTooShort);
      expect(Validators.password('abcdefgh'), S.passwordNeedsLetterAndDigit);
      expect(Validators.password('12345678'), S.passwordNeedsLetterAndDigit);
      expect(Validators.password('matkhau1'), isNull);
      expect(Validators.password('mậtkhẩu99'), isNull);
    });

    test('requiredPassword only checks emptiness', () {
      expect(Validators.requiredPassword(''), S.passwordRequired);
      expect(Validators.requiredPassword('x'), isNull);
    });
  });

  group('confirmPassword', () {
    test('must match', () {
      expect(Validators.confirmPassword('', 'matkhau1'), S.passwordRequired);
      expect(
        Validators.confirmPassword('matkhau2', 'matkhau1'),
        S.confirmPasswordMismatch,
      );
      expect(Validators.confirmPassword('matkhau1', 'matkhau1'), isNull);
    });
  });

  group('bank account', () {
    test('account number: 6–19 digits, spaces ignored', () {
      expect(Validators.bankAccountNumber(''), S.accountNumberRequired);
      expect(Validators.bankAccountNumber('12345'), S.accountNumberInvalid);
      expect(Validators.bankAccountNumber('12345a'), S.accountNumberInvalid);
      expect(
        Validators.bankAccountNumber('12345678901234567890'),
        S.accountNumberInvalid,
      );
      expect(Validators.bankAccountNumber('123456'), isNull);
      expect(Validators.bankAccountNumber('0123 4567 89'), isNull);
    });

    test('holder name: required, at most 50 characters', () {
      expect(Validators.holderName('   '), S.holderNameRequired);
      expect(Validators.holderName('A' * 51), S.holderNameTooLong);
      expect(Validators.holderName('NGUYEN VAN A'), isNull);
    });
  });
}
