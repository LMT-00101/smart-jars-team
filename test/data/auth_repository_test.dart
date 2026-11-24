import 'package:flutter_test/flutter_test.dart';
import 'package:smart_jars/data/repositories/auth_repository.dart';

void main() {
  test('maps Firebase auth codes to app codes', () {
    expect(mapFirebaseAuthCode('email-already-in-use'), 'email_in_use');
    expect(mapFirebaseAuthCode('invalid-credential'), 'invalid_credentials');
    expect(mapFirebaseAuthCode('wrong-password'), 'invalid_credentials');
    expect(mapFirebaseAuthCode('user-not-found'), 'invalid_credentials');
    expect(mapFirebaseAuthCode('weak-password'), 'weak_password');
    expect(mapFirebaseAuthCode('network-request-failed'), 'network_error');
    expect(mapFirebaseAuthCode('too-many-requests'), 'too_many_requests');
    expect(mapFirebaseAuthCode('something-else'), 'auth_failed');
  });
}
