/// Receipts (`/receipts`): the draft read from a photo, the saved receipt and
/// the month list. Dates are calendar days (`YYYY-MM-DD` in the API).
library;

/// `2026-11-20` → local `DateTime(2026, 11, 20)`; null when missing/invalid.
DateTime? parseIsoDate(String? value) {
  if (value == null) return null;
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value.trim());
  if (m == null) return null;
  final date = DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  return date.month == int.parse(m[2]!) && date.day == int.parse(m[3]!)
      ? date
      : null;
}

/// Calendar day as `YYYY-MM-DD`.
String isoDate(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

int? _int(Object? value) => (value as num?)?.toInt();

/// Where the data of a receipt came from.
abstract final class OcrSource {
  static const gemini = 'gemini';
  static const mlkit = 'mlkit';
  static const manual = 'manual';
}

class ReceiptItem {
  const ReceiptItem({
    required this.name,
    required this.qty,
    required this.amount,
    this.unitPrice,
  });

  factory ReceiptItem.fromMap(Map<String, dynamic> map) => ReceiptItem(
    name: map['name'] as String? ?? '',
    qty: _int(map['qty']) ?? 1,
    unitPrice: _int(map['unitPrice']),
    amount: _int(map['amount']) ?? 0,
  );

  final String name;
  final int qty;
  final int? unitPrice;

  /// Line total in dong.
  final int amount;

  ReceiptItem copyWith({String? name, int? qty, int? amount}) => ReceiptItem(
    name: name ?? this.name,
    qty: qty ?? this.qty,
    unitPrice: unitPrice,
    amount: amount ?? this.amount,
  );

  Map<String, dynamic> toMap() => {
    'name': name,
    'qty': qty,
    'unitPrice': unitPrice,
    'amount': amount,
  };

  @override
  bool operator ==(Object other) =>
      other is ReceiptItem &&
      other.name == name &&
      other.qty == qty &&
      other.unitPrice == unitPrice &&
      other.amount == amount;

  @override
  int get hashCode => Object.hash(name, qty, unitPrice, amount);
}

/// What was read from a photo (`POST /receipts/scan`, or ML Kit offline, or
/// nothing for manual entry). Every field may be missing or wrong: the user
/// reviews it before saving.
class ReceiptDraft {
  const ReceiptDraft({
    required this.ocrSource,
    this.merchant,
    this.purchasedAt,
    this.total,
    this.subtotal,
    this.discount,
    this.items = const [],
    this.category = 'other',
    this.rawText = '',
  });

  /// Empty draft for manual entry.
  const ReceiptDraft.empty() : this(ocrSource: OcrSource.manual);

  factory ReceiptDraft.fromMap(Map<String, dynamic> map) => ReceiptDraft(
    merchant: map['merchant'] as String?,
    purchasedAt: parseIsoDate(map['purchasedAt'] as String?),
    total: _int(map['total']),
    subtotal: _int(map['subtotal']),
    discount: _int(map['discount']),
    items: [
      for (final item in map['items'] as List<dynamic>? ?? const [])
        ReceiptItem.fromMap(item as Map<String, dynamic>),
    ],
    category: map['category'] as String? ?? 'other',
    rawText: map['rawText'] as String? ?? '',
    ocrSource: map['ocrSource'] as String? ?? OcrSource.gemini,
  );

  final String? merchant;
  final DateTime? purchasedAt;
  final int? total;
  final int? subtotal;
  final int? discount;
  final List<ReceiptItem> items;
  final String category;
  final String rawText;

  /// `gemini` | `mlkit` | `manual`.
  final String ocrSource;

  Map<String, dynamic> toMap() => {
    'merchant': merchant,
    'purchasedAt': purchasedAt == null ? null : isoDate(purchasedAt!),
    'total': total,
    'subtotal': subtotal,
    'discount': discount,
    'items': [for (final i in items) i.toMap()],
    'category': category,
    'rawText': rawText,
    'ocrSource': ocrSource,
  };

  @override
  bool operator ==(Object other) =>
      other is ReceiptDraft &&
      other.merchant == merchant &&
      other.purchasedAt == purchasedAt &&
      other.total == total &&
      other.subtotal == subtotal &&
      other.discount == discount &&
      _listEquals(other.items, items) &&
      other.category == category &&
      other.rawText == rawText &&
      other.ocrSource == ocrSource;

  @override
  int get hashCode => Object.hash(
    merchant,
    purchasedAt,
    total,
    subtotal,
    discount,
    Object.hashAll(items),
    category,
    rawText,
    ocrSource,
  );
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Reviewed receipt to save (`POST /receipts`).
class NewReceipt {
  const NewReceipt({
    required this.jarId,
    required this.merchant,
    required this.purchasedAt,
    required this.total,
    required this.category,
    required this.ocrSource,
    this.subtotal,
    this.discount,
    this.items = const [],
    this.note,
    this.imageBase64,
    this.rawText,
  });

  final String jarId;
  final String merchant;
  final DateTime purchasedAt;
  final int total;
  final int? subtotal;
  final int? discount;
  final List<ReceiptItem> items;
  final String category;
  final String? note;

  /// JPEG ≤ 600 px, ≤ 300 KB (see `compressForStorage`).
  final String? imageBase64;
  final String ocrSource;
  final String? rawText;

  /// API body; empty optional fields are left out.
  Map<String, dynamic> toMap() {
    final trimmedNote = note?.trim() ?? '';
    final text = rawText ?? '';
    return {
      'jarId': jarId,
      'merchant': merchant.trim(),
      'purchasedAt': isoDate(purchasedAt),
      'total': total,
      'subtotal': ?subtotal,
      'discount': ?discount,
      'items': [for (final i in items) i.toMap()],
      'category': category,
      if (trimmedNote.isNotEmpty) 'note': trimmedNote,
      'imageBase64': ?imageBase64,
      'ocrSource': ocrSource,
      if (text.isNotEmpty)
        'rawText': text.length > 5000 ? text.substring(0, 5000) : text,
    };
  }
}

/// A saved receipt. In the month list [imageBase64] and [rawText] are null
/// (not downloaded); `GET /receipts/{id}` fills them.
class Receipt {
  const Receipt({
    required this.id,
    required this.merchant,
    required this.purchasedAt,
    required this.total,
    required this.category,
    required this.jarId,
    required this.txId,
    required this.ocrSource,
    required this.hasImage,
    this.subtotal,
    this.discount,
    this.items = const [],
    this.note,
    this.imageBase64,
    this.rawText,
    this.createdAt,
  });

  factory Receipt.fromMap(Map<String, dynamic> map) => Receipt(
    id: map['id'] as String,
    merchant: map['merchant'] as String? ?? '',
    purchasedAt: parseIsoDate(map['purchasedAt'] as String?) ?? DateTime(1970),
    total: _int(map['total']) ?? 0,
    subtotal: _int(map['subtotal']),
    discount: _int(map['discount']),
    items: [
      for (final item in map['items'] as List<dynamic>? ?? const [])
        ReceiptItem.fromMap(item as Map<String, dynamic>),
    ],
    category: map['category'] as String? ?? 'other',
    jarId: map['jarId'] as String? ?? '',
    txId: map['txId'] as String? ?? '',
    ocrSource: map['ocrSource'] as String? ?? OcrSource.manual,
    note: map['note'] as String?,
    hasImage: map['hasImage'] as bool? ?? map['imageBase64'] != null,
    imageBase64: map['imageBase64'] as String?,
    rawText: map['rawText'] as String?,
    createdAt: map['createdAt'] == null
        ? null
        : DateTime.parse(map['createdAt'] as String),
  );

  final String id;
  final String merchant;
  final DateTime purchasedAt;
  final int total;
  final int? subtotal;
  final int? discount;
  final List<ReceiptItem> items;
  final String category;
  final String jarId;
  final String txId;
  final String ocrSource;
  final String? note;
  final bool hasImage;
  final String? imageBase64;
  final String? rawText;
  final DateTime? createdAt;

  Map<String, dynamic> toMap() => {
    'id': id,
    'merchant': merchant,
    'purchasedAt': isoDate(purchasedAt),
    'total': total,
    'subtotal': subtotal,
    'discount': discount,
    'items': [for (final i in items) i.toMap()],
    'category': category,
    'jarId': jarId,
    'txId': txId,
    'ocrSource': ocrSource,
    'note': note,
    'hasImage': hasImage,
    'imageBase64': imageBase64,
    'rawText': rawText,
    'createdAt': createdAt?.toUtc().toIso8601String(),
  };
}

/// `GET /receipts?month=&category=`.
class ReceiptList {
  const ReceiptList({
    required this.month,
    required this.total,
    required this.byCategory,
    required this.items,
  });

  factory ReceiptList.fromMap(Map<String, dynamic> map) => ReceiptList(
    month: map['month'] as String? ?? '',
    total: _int(map['total']) ?? 0,
    byCategory: {
      for (final e
          in (map['byCategory'] as Map<String, dynamic>? ?? const {}).entries)
        e.key: _int(e.value) ?? 0,
    },
    items: [
      for (final item in map['items'] as List<dynamic>? ?? const [])
        Receipt.fromMap(item as Map<String, dynamic>),
    ],
  );

  /// `YYYY-MM`.
  final String month;

  /// Whole month, all categories.
  final int total;

  /// Whole month per category code.
  final Map<String, int> byCategory;

  /// Newest first (filtered by category when asked).
  final List<Receipt> items;
}
