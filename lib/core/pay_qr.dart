/// QR codes of Smart Jars accounts: `smartjars://pay?acc=<account number>`.
library;

const payQrScheme = 'smartjars';
const payQrHost = 'pay';

final RegExp _accountNo = RegExp(r'^0\d{9}$');

/// Content of the personal QR code of [accountNo].
String payQrData(String accountNo) =>
    '$payQrScheme://$payQrHost?acc=${Uri.encodeQueryComponent(accountNo)}';

/// Account number in a scanned QR code, or null when it is not a valid
/// Smart Jars payment code.
String? parsePayQr(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null ||
      uri.scheme.toLowerCase() != payQrScheme ||
      uri.host.toLowerCase() != payQrHost) {
    return null;
  }
  final acc = uri.queryParameters['acc'];
  return acc != null && _accountNo.hasMatch(acc) ? acc : null;
}

/// Account number from pasted text: a Smart Jars QR link, or a phone number
/// written with spaces, dots, dashes or the +84 prefix. Null when the text
/// is not an account number.
String? accountFromText(String text) {
  final fromQr = parsePayQr(text);
  if (fromQr != null) return fromQr;
  var digits = text.trim().replaceAll(RegExp(r'[\s.\-()]'), '');
  if (digits.startsWith('+84')) {
    digits = '0${digits.substring(3)}';
  } else if (digits.startsWith('84') && digits.length == 11) {
    digits = '0${digits.substring(2)}';
  }
  return _accountNo.hasMatch(digits) ? digits : null;
}
