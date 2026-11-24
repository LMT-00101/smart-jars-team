import '../../core/search_text.dart';
import '../models/receipt.dart';

/// Offline fallback: turns the text ML Kit read on a receipt into a draft.
/// Best effort only (the user reviews it): merchant = first meaningful line,
/// date = first valid `dd/MM/yyyy`-like date not in the future, total = the
/// amount on the most specific "total" line (else the biggest amount). Items
/// are not extracted (columns are not reliable in plain OCR text).
ReceiptDraft parseReceiptText(String text, {required DateTime today}) {
  final lines = text
      .split(RegExp(r'\r?\n'))
      .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
      .where((l) => l.isNotEmpty)
      .toList();
  return ReceiptDraft(
    merchant: _merchant(lines),
    purchasedAt: _date(lines, today),
    total: _total(lines),
    rawText: text.length > 5000 ? text.substring(0, 5000) : text,
    ocrSource: OcrSource.mlkit,
  );
}

/// Amounts on a line: `120.000`, `1,250,000`, `95000` (4–9 digits). Dates,
/// times and phone numbers (10+ digits) are not amounts.
final RegExp _amount = RegExp(
  r'(?<![\d.,/:])(\d{1,3}(?:[.,]\d{3})+|\d{4,9})(?![\d/:]|[.,]\d)',
);

List<int> amountsIn(String line) => [
  for (final m in _amount.allMatches(line))
    int.parse(m[1]!.replaceAll(RegExp(r'[.,]'), '')),
].where((v) => v >= 1000 && v <= 1000000000).toList();

/// Most specific first.
const _totalKeywords = [
  'tong thanh toan',
  'khach phai tra',
  'can thanh toan',
  'tong cong',
  'tong tien',
  'thanh toan',
  'total',
  'tong',
  'cong',
];

/// Lines that mention money but are not what was paid.
const _notTotal = ['tien khach dua', 'tien thua', 'tra lai', 'change', 'cash'];

int? _total(List<String> lines) {
  final normalized = lines.map(normalizeSearch).toList();
  for (final keyword in _totalKeywords) {
    for (var i = normalized.length - 1; i >= 0; i--) {
      final line = normalized[i];
      if (!line.contains(keyword) || _notTotal.any(line.contains)) continue;
      var amounts = amountsIn(lines[i]);
      // "Tổng cộng" on one line, the amount on the next.
      if (amounts.isEmpty && i + 1 < lines.length) {
        amounts = amountsIn(lines[i + 1]);
      }
      if (amounts.isNotEmpty) return amounts.reduce((a, b) => a > b ? a : b);
    }
  }
  final all = lines.expand(amountsIn).toList();
  return all.isEmpty ? null : all.reduce((a, b) => a > b ? a : b);
}

final RegExp _dateRe = RegExp(
  r'(?<!\d)(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{4}|\d{2})(?!\d)',
);

DateTime? _date(List<String> lines, DateTime today) {
  final day = DateTime(today.year, today.month, today.day);
  for (final line in lines) {
    for (final m in _dateRe.allMatches(line)) {
      final d = int.parse(m[1]!);
      final mo = int.parse(m[2]!);
      var y = int.parse(m[3]!);
      if (y < 100) y += 2000;
      final date = DateTime(y, mo, d);
      final valid = date.year == y && date.month == mo && date.day == d;
      if (valid && !date.isAfter(day) && day.year - y <= 5) return date;
    }
  }
  return null;
}

/// Headers that are not the shop name.
const _notMerchant = [
  'hoa don',
  'phieu',
  'receipt',
  'invoice',
  'dia chi',
  'dc:',
  'd/c',
  'dt:',
  'tel',
  'hotline',
  'mst',
  'ma so thue',
  'so hd',
  'ngay',
  'gio',
  'thu ngan',
  'nhan vien',
  'ban',
  'www',
  'http',
];

String? _merchant(List<String> lines) {
  for (final line in lines.take(6)) {
    final n = normalizeSearch(line);
    if (_notMerchant.any((w) => n.startsWith(w) || n.contains(' $w'))) {
      continue;
    }
    final letters = RegExp(r'[a-z]').allMatches(n).length;
    if (letters < 3 || letters < n.replaceAll(' ', '').length / 2) continue;
    return line.length > 100 ? line.substring(0, 100) : line;
  }
  return null;
}
