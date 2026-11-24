import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth_identity.dart';
import '../../core/exceptions.dart';
import '../../data/models/otp_challenge.dart';
import '../../data/models/user_profile.dart';
import '../../data/providers.dart';

enum SessionStatus {
  /// Not decided yet (server not reached); router keeps the splash screen.
  unknown,
  signedOut,

  /// Signed in to Firebase **and** the backend profile exists.
  signedIn,
}

class SessionState {
  const SessionState._(this.status, this.profile);

  const SessionState.unknown() : this._(SessionStatus.unknown, null);
  const SessionState.signedOut() : this._(SessionStatus.signedOut, null);
  const SessionState.signedIn(UserProfile profile)
    : this._(SessionStatus.signedIn, profile);

  final SessionStatus status;
  final UserProfile? profile;
}

/// Owns the sign-in flow. The router only trusts this state (not raw Firebase
/// auth events), so a half-finished sign-up never reaches the home screen.
///
/// Users sign in with their phone number; Firebase Auth sees the internal
/// email `authEmailForPhone(phone)`.
class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() {
    final sub = ref.read(authRepositoryProvider).authStateChanges().listen((
      user,
    ) {
      // Signed out elsewhere (token revoked, account deleted...).
      if (user == null && state.status == SessionStatus.signedIn) {
        state = const SessionState.signedOut();
      }
    });
    ref.onDispose(sub.cancel);
    return const SessionState.unknown();
  }

  /// Restores the session at startup. Signs out a Firebase user whose
  /// backend profile is missing.
  Future<void> restore() async {
    final auth = ref.read(authRepositoryProvider);
    if (auth.currentUser == null) {
      state = const SessionState.signedOut();
      return;
    }
    try {
      final profile = await ref.read(userRepositoryProvider).getMe();
      state = SessionState.signedIn(profile);
    } on ApiException catch (e) {
      if (!e.isNotFound && !e.isUnauthorized) rethrow;
      await auth.signOut();
      state = const SessionState.signedOut();
    }
  }

  /// Throws [AppException]. A wrong phone/password and an account without
  /// profile all surface as `invalid_credentials`, so the error never reveals
  /// whether a phone number is registered.
  Future<void> signIn({required String phone, required String password}) async {
    final auth = ref.read(authRepositoryProvider);
    await auth.signIn(email: authEmailForPhone(phone), password: password);
    try {
      final profile = await ref.read(userRepositoryProvider).getMe();
      state = SessionState.signedIn(profile);
    } on ApiException catch (e) {
      await auth.signOut();
      if (e.isNotFound) throw const AuthException('invalid_credentials');
      rethrow;
    } catch (_) {
      await auth.signOut();
      rethrow;
    }
  }

  /// Creates the Firebase account (internal email of [phone]), then `POST /users`.
  /// The phone must already be OTP-verified. If the profile cannot be created,
  /// the new Firebase account is deleted so the user can retry.
  ///
  /// If the internal account already exists (an earlier sign-up stopped before
  /// `POST /users`), signing in with the same password resumes the sign-up.
  Future<void> register({
    required String displayName,
    required String phone,
    required String email,
    required String password,
  }) async {
    final auth = ref.read(authRepositoryProvider);
    final authEmail = authEmailForPhone(phone);
    var createdAuthAccount = false;
    try {
      await auth.register(email: authEmail, password: password);
      createdAuthAccount = true;
    } on AuthException catch (e) {
      if (e.code != 'email_in_use') rethrow;
      try {
        await auth.signIn(email: authEmail, password: password);
      } on AuthException {
        throw e;
      }
    }

    try {
      final profile = await ref
          .read(userRepositoryProvider)
          .createProfile(displayName: displayName, phone: phone, email: email);
      state = SessionState.signedIn(profile);
    } catch (_) {
      if (createdAuthAccount) {
        await _ignoreErrors(auth.deleteCurrentUser);
      }
      await _ignoreErrors(auth.signOut);
      rethrow;
    }
  }

  /// Reloads the profile (wallet balance) after a money operation or a
  /// pull-to-refresh. Does nothing unless signed in; errors propagate.
  Future<void> refreshProfile() async {
    if (state.status != SessionStatus.signedIn) return;
    final profile = await ref.read(userRepositoryProvider).getMe();
    if (state.status == SessionStatus.signedIn) {
      state = SessionState.signedIn(profile);
    }
  }

  /// `PATCH /users/me` (name and/or avatar) and keeps the new profile.
  Future<void> updateProfile({
    String? displayName,
    String? avatarBase64,
    bool clearAvatar = false,
  }) async {
    final profile = await ref
        .read(userRepositoryProvider)
        .updateMe(
          displayName: displayName,
          avatarBase64: avatarBase64,
          clearAvatar: clearAvatar,
        );
    if (state.status == SessionStatus.signedIn) {
      state = SessionState.signedIn(profile);
    }
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    state = const SessionState.signedOut();
  }

  static Future<void> _ignoreErrors(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {}
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);

/// What the user typed on the sign-up form.
class RegistrationDraft {
  const RegistrationDraft({
    required this.displayName,
    required this.phone,
    required this.email,
    required this.password,
  });

  final String displayName;
  final String phone;
  final String email;
  final String password;
}

class RegistrationState {
  const RegistrationState({this.draft, this.challenge, this.requestedAt});

  final RegistrationDraft? draft;

  /// Last OTP sent for `draft.phone`.
  final OtpChallenge? challenge;
  final DateTime? requestedAt;
}

/// Current time; overridable in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Sign-up wizard: form → OTP request → OTP verification → account creation.
class RegistrationController extends Notifier<RegistrationState> {
  @override
  RegistrationState build() => const RegistrationState();

  /// Requests an OTP for [draft.phone]. If a code for the same phone is still
  /// valid (e.g. the user went back to fix the form), it is reused instead of
  /// requesting a new one (which the server would refuse for 30 s).
  Future<OtpChallenge> start(RegistrationDraft draft) async {
    final current = state;
    final now = ref.read(clockProvider)();
    if (current.draft?.phone == draft.phone &&
        current.challenge != null &&
        current.requestedAt != null &&
        now.isBefore(current.requestedAt!.add(current.challenge!.expiresIn))) {
      state = RegistrationState(
        draft: draft,
        challenge: current.challenge,
        requestedAt: current.requestedAt,
      );
      return current.challenge!;
    }
    final challenge = await ref
        .read(otpRepositoryProvider)
        .requestOtp(draft.phone);
    state = RegistrationState(
      draft: draft,
      challenge: challenge,
      requestedAt: ref.read(clockProvider)(),
    );
    return challenge;
  }

  /// Requests a new code for the same phone.
  Future<OtpChallenge> resend() async {
    final draft = _requireDraft();
    final challenge = await ref
        .read(otpRepositoryProvider)
        .requestOtp(draft.phone);
    state = RegistrationState(
      draft: draft,
      challenge: challenge,
      requestedAt: ref.read(clockProvider)(),
    );
    return challenge;
  }

  /// Verifies [code], then creates the account. On success the session becomes
  /// signed in (the router moves to Home) and the draft is cleared.
  Future<void> verifyAndRegister(String code) async {
    final draft = _requireDraft();
    await ref
        .read(otpRepositoryProvider)
        .verifyOtp(phone: draft.phone, code: code);
    await ref
        .read(sessionProvider.notifier)
        .register(
          displayName: draft.displayName,
          phone: draft.phone,
          email: draft.email,
          password: draft.password,
        );
    state = const RegistrationState();
  }

  RegistrationDraft _requireDraft() {
    final draft = state.draft;
    if (draft == null) throw const AppException('registration_missing');
    return draft;
  }
}

final registrationProvider =
    NotifierProvider<RegistrationController, RegistrationState>(
      RegistrationController.new,
    );
