import 'package:flutter_test/flutter_test.dart';
import 'package:smart_jars/app/router.dart';
import 'package:smart_jars/core/pay_qr.dart';
import 'package:smart_jars/core/search_text.dart';
import 'package:smart_jars/features/scan/screens/scan_screen.dart';

void main() {
  group('pay QR', () {
    test('payQrData builds the Smart Jars link', () {
      expect(payQrData('0912345678'), 'smartjars://pay?acc=0912345678');
    });

    test('parsePayQr reads a valid code (scheme/host ignore case)', () {
      expect(parsePayQr('smartjars://pay?acc=0912345678'), '0912345678');
      expect(parsePayQr('  SmartJars://PAY?acc=0987654321 '), '0987654321');
      expect(parsePayQr(payQrData('0912345678')), '0912345678');
    });

    test('parsePayQr rejects other codes', () {
      for (final raw in [
        'https://example.com/pay?acc=0912345678',
        'smartjars://receive?acc=0912345678',
        'smartjars://pay',
        'smartjars://pay?acc=123',
        'smartjars://pay?acc=1912345678',
        'smartjars://pay?acc=09123456789',
        'hello',
        '',
      ]) {
        expect(parsePayQr(raw), isNull, reason: raw);
      }
    });

    test('accountFromText accepts links and written phone numbers', () {
      expect(accountFromText('0912345678'), '0912345678');
      expect(accountFromText(' 0912 345 678 '), '0912345678');
      expect(accountFromText('0912.345.678'), '0912345678');
      expect(accountFromText('+84 912 345 678'), '0912345678');
      expect(accountFromText('84912345678'), '0912345678');
      expect(accountFromText('smartjars://pay?acc=0987654321'), '0987654321');
      expect(accountFromText('STK: abc'), isNull);
      expect(accountFromText('12345'), isNull);
      expect(accountFromText(''), isNull);
    });

    test('a scanned Smart Jars code opens the pre-filled transfer form', () {
      expect(
        locationForScannedCode('smartjars://pay?acc=0987654321'),
        '/transfer?acc=0987654321',
      );
      expect(locationForScannedCode('https://vnexpress.net'), isNull);
    });
  });

  group('Routes.transferTo', () {
    test('builds the query', () {
      expect(Routes.transferTo(), '/transfer');
      expect(
        Routes.transferTo(accountNo: '0912345678'),
        '/transfer?acc=0912345678',
      );
      expect(Routes.transferTo(toBank: true), '/transfer?to=bank');
      expect(Routes.transferTo(bankBin: '970436'), '/transfer?bankBin=970436');
    });
  });

  group('normalizeSearch', () {
    test('removes case, diacritics and extra spaces', () {
      expect(
        normalizeSearch('  Chuyển   TIỀN đến Đà Nẵng '),
        'chuyen tien den da nang',
      );
      expect(normalizeSearch('Học tập'), 'hoc tap');
      expect(normalizeSearch('Ưu đãi Ỷ Ữ'), 'uu dai y u');
      expect(normalizeSearch('Vietcombank'), 'vietcombank');
    });

    test('searchMatches compares normalized text', () {
      expect(searchMatches('Chuyển tiền ngân hàng', 'chuyen tien'), isTrue);
      expect(searchMatches('Du lịch', 'DU LICH'), isTrue);
      expect(searchMatches('Du lịch', 'đầu tư'), isFalse);
    });
  });
}
