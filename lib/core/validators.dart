import 'strings.dart';

/// Form validators: return a Vietnamese error message, or null when valid.
abstract final class Validators {
  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp _phone = RegExp(r'^0\d{9}$');
  static final RegExp _letter = RegExp(r'[A-Za-zÀ-ỹ]');
  static final RegExp _digit = RegExp(r'\d');

  static const int maxDisplayNameLength = 50;
  static const int minPasswordLength = 8;

  static String? displayName(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return S.displayNameRequired;
    if (v.length > maxDisplayNameLength) return S.displayNameTooLong;
    return null;
  }

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return S.emailRequired;
    if (!_email.hasMatch(v)) return S.emailInvalid;
    return null;
  }

  /// Vietnamese mobile number: 10 digits starting with 0 (also the account number).
  static String? phone(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return S.phoneRequired;
    if (!_phone.hasMatch(v)) return S.phoneInvalid;
    return null;
  }

  /// Sign-up password: at least 8 characters with both letters and digits.
  static String? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return S.passwordRequired;
    if (v.length < minPasswordLength) return S.passwordTooShort;
    if (!_letter.hasMatch(v) || !_digit.hasMatch(v)) {
      return S.passwordNeedsLetterAndDigit;
    }
    return null;
  }

  /// Login password: only required (rules may have changed since sign-up).
  static String? requiredPassword(String? value) =>
      (value == null || value.isEmpty) ? S.passwordRequired : null;

  static const int maxJarNameLength = 30;

  static String? jarName(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return S.jarNameRequired;
    if (v.length > maxJarNameLength) return S.jarNameTooLong;
    return null;
  }

  /// Money amount in dong: required, > 0 and, when [max] is given (balance of
  /// the source), not more than it.
  static String? amount(int? value, {int? max}) {
    if (value == null) return S.amountRequired;
    if (value <= 0) return S.amountPositive;
    if (max != null && value > max) return S.amountOverBalance;
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return S.passwordRequired;
    if (value != password) return S.confirmPasswordMismatch;
    return null;
  }

  static final RegExp _accountNumber = RegExp(r'^\d{6,19}$');
  static const int maxHolderNameLength = 50;

  /// Bank account / card number: 6–19 digits (spaces ignored).
  static String? bankAccountNumber(String? value) {
    final v = (value ?? '').replaceAll(RegExp(r'\s'), '');
    if (v.isEmpty) return S.accountNumberRequired;
    if (!_accountNumber.hasMatch(v)) return S.accountNumberInvalid;
    return null;
  }

  static String? holderName(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return S.holderNameRequired;
    if (v.length > maxHolderNameLength) return S.holderNameTooLong;
    return null;
  }
}
