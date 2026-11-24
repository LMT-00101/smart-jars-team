import 'package:flutter_test/flutter_test.dart';
import 'package:smart_jars/core/auth_identity.dart';

void main() {
  test('internal Firebase email is derived from the phone number', () {
    expect(authEmailForPhone('0912345678'), '0912345678@smartjars.example.com');
    expect(
      authEmailForPhone(' 0912345678 '),
      '0912345678@smartjars.example.com',
    );
  });

  test('domain matches the backend constant', () {
    expect(authEmailDomain, 'smartjars.example.com');
  });
}
