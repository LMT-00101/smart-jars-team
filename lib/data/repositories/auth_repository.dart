import 'package:firebase_auth/firebase_auth.dart';

import '../../core/exceptions.dart';

/// Minimal view of the Firebase user the app needs.
class AuthUser {
  const AuthUser({required this.uid, this.email});

  final String uid;
  final String? email;
}

/// Firebase Authentication is only used to sign up / sign in and to get the ID token.
abstract class AuthRepository {
  AuthUser? get currentUser;

  Stream<AuthUser?> authStateChanges();

  Future<String?> idToken({bool forceRefresh = false});

  /// Throws [AuthException].
  Future<void> signIn({required String email, required String password});

  /// Creates the Firebase account and signs in. Throws [AuthException].
  Future<void> register({required String email, required String password});

  /// Deletes the signed-in Firebase account (used to roll back a failed sign-up).
  Future<void> deleteCurrentUser();

  /// Re-authenticates with [currentPassword], then sets [newPassword].
  /// Throws [AuthException] (`invalid_credentials` for a wrong current
  /// password, `weak_password`, `requires_recent_login`...).
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<void> signOut();
}

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth);

  final FirebaseAuth _auth;

  static AuthUser? _map(User? user) =>
      user == null ? null : AuthUser(uid: user.uid, email: user.email);

  @override
  AuthUser? get currentUser => _map(_auth.currentUser);

  @override
  Stream<AuthUser?> authStateChanges() => _auth.authStateChanges().map(_map);

  @override
  Future<String?> idToken({bool forceRefresh = false}) async =>
      _auth.currentUser?.getIdToken(forceRefresh);

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(
        () => _auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        ),
      );

  @override
  Future<void> register({required String email, required String password}) =>
      _guard(
        () => _auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        ),
      );

  @override
  Future<void> deleteCurrentUser() async =>
      _guard(() async => _auth.currentUser?.delete());

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) => _guard(() async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw FirebaseAuthException(code: 'user-not-found');
    }
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: currentPassword),
    );
    await user.updatePassword(newPassword);
    return null;
  });

  static Future<void> _guard(Future<Object?> Function() action) async {
    try {
      await action();
    } on FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseAuthCode(e.code), message: e.message);
    }
  }
}

/// Maps a [FirebaseAuthException.code] to an app error code.
String mapFirebaseAuthCode(String code) => switch (code) {
  'email-already-in-use' => 'email_in_use',
  'invalid-credential' ||
  'invalid-login-credentials' ||
  'wrong-password' ||
  'user-not-found' => 'invalid_credentials',
  'invalid-email' => 'invalid_email',
  'weak-password' => 'weak_password',
  'too-many-requests' => 'too_many_requests',
  'user-disabled' => 'user_disabled',
  'network-request-failed' => 'network_error',
  'requires-recent-login' => 'requires_recent_login',
  _ => 'auth_failed',
};
