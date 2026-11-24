/// One side of a transaction (`source` / `target`).
class TxParty {
  const TxParty({required this.kind, required this.label, this.id});

  factory TxParty.fromMap(Map<String, dynamic> map) => TxParty(
    kind: map['kind'] as String? ?? '',
    id: map['id'] as String?,
    label: map['label'] as String? ?? '',
  );

  /// `wallet`, `jar`, `merchant`, `bank`, `user`...
  final String kind;
  final String? id;

  /// Display text chosen by the backend (e.g. `Ví`, the jar name).
  final String label;

  Map<String, dynamic> toMap() => {'kind': kind, 'id': id, 'label': label};

  @override
  bool operator ==(Object other) =>
      other is TxParty &&
      other.kind == kind &&
      other.id == id &&
      other.label == label;

  @override
  int get hashCode => Object.hash(kind, id, label);
}

/// Outgoing payments to someone else that can be disputed ("Yêu cầu hoàn/hủy").
const refundableTypes = {'expense', 'p2pOut', 'bankTransfer', 'phoneTopup'};

/// A refund can be requested this many days after the transaction (backend rule).
const refundWindowDays = 30;

/// Purchase details of an expense saved from a receipt (`order` in Swagger).
class TxOrder {
  const TxOrder({
    required this.originalPrice,
    required this.discount,
    this.service,
    this.orderCode,
    this.description,
  });

  factory TxOrder.fromMap(Map<String, dynamic> map) => TxOrder(
    originalPrice: (map['originalPrice'] as num?)?.toInt() ?? 0,
    discount: (map['discount'] as num?)?.toInt() ?? 0,
    service: map['service'] as String?,
    orderCode: map['orderCode'] as String?,
    description: map['description'] as String?,
  );

  /// Price before discount ("Giá gốc").
  final int originalPrice;

  /// "Giá giảm".
  final int discount;
  final String? service;
  final String? orderCode;
  final String? description;

  Map<String, dynamic> toMap() => {
    'originalPrice': originalPrice,
    'discount': discount,
    'service': service,
    'orderCode': orderCode,
    'description': description,
  };

  @override
  bool operator ==(Object other) =>
      other is TxOrder &&
      other.originalPrice == originalPrice &&
      other.discount == discount &&
      other.service == service &&
      other.orderCode == orderCode &&
      other.description == description;

  @override
  int get hashCode =>
      Object.hash(originalPrice, discount, service, orderCode, description);
}

/// A money transaction as returned by the API (`Transaction` in Swagger).
class MoneyTransaction {
  const MoneyTransaction({
    required this.id,
    required this.code,
    required this.type,
    required this.title,
    required this.amount,
    required this.direction,
    required this.status,
    required this.source,
    required this.target,
    this.createdAt,
    this.category,
    this.note,
    this.receiptId,
    this.failureReason,
    this.order,
    this.refundRequestedAt,
    this.refundReason,
  });

  factory MoneyTransaction.fromMap(Map<String, dynamic> map) =>
      MoneyTransaction(
        id: map['id'] as String,
        code: map['code'] as String? ?? '',
        type: map['type'] as String? ?? '',
        title: map['title'] as String? ?? '',
        amount: (map['amount'] as num?)?.toInt() ?? 0,
        direction: map['direction'] as String? ?? '',
        status: map['status'] as String? ?? '',
        createdAt: map['createdAt'] == null
            ? null
            : DateTime.parse(map['createdAt'] as String),
        source: TxParty.fromMap(map['source'] as Map<String, dynamic>),
        target: TxParty.fromMap(map['target'] as Map<String, dynamic>),
        category: map['category'] as String?,
        note: map['note'] as String?,
        receiptId: map['receiptId'] as String?,
        failureReason: map['failureReason'] as String?,
        order: map['order'] == null
            ? null
            : TxOrder.fromMap(map['order'] as Map<String, dynamic>),
        refundRequestedAt: map['refundRequestedAt'] == null
            ? null
            : DateTime.parse(map['refundRequestedAt'] as String),
        refundReason: map['refundReason'] as String?,
      );

  final String id;

  /// `SJ` + yyMMdd + 6 characters.
  final String code;

  /// topup | withdraw | jarTransfer | expense | p2pOut | p2pIn | bankTransfer | phoneTopup
  final String type;
  final String title;

  /// In dong, always positive; see [direction].
  final int amount;

  /// in | out | internal
  final String direction;

  /// success | failed | refundRequested
  final String status;
  final DateTime? createdAt;
  final TxParty source;
  final TxParty target;
  final String? category;
  final String? note;
  final String? receiptId;

  /// Why a failed transaction failed (English code, e.g. `bank_limit_exceeded`).
  final String? failureReason;

  /// Set for expenses saved from a receipt; null otherwise.
  final TxOrder? order;

  /// When the user asked for a refund/cancellation (status `refundRequested`).
  final DateTime? refundRequestedAt;
  final String? refundReason;

  bool get isSuccess => status == 'success';
  bool get isFailed => status == 'failed';
  bool get isRefundRequested => status == 'refundRequested';

  /// Whether "Yêu cầu hoàn/hủy" is offered: a successful outgoing payment to
  /// someone else, at most [refundWindowDays] days old (same rule as the API).
  bool canRequestRefund(DateTime now) {
    final at = createdAt;
    if (!isSuccess || !refundableTypes.contains(type) || at == null) {
      return false;
    }
    // A slightly future createdAt (phone clock behind) counts as age 0.
    return now.difference(at) <= const Duration(days: refundWindowDays);
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'code': code,
    'type': type,
    'title': title,
    'amount': amount,
    'direction': direction,
    'status': status,
    'createdAt': createdAt?.toUtc().toIso8601String(),
    'source': source.toMap(),
    'target': target.toMap(),
    'category': category,
    'note': note,
    'receiptId': receiptId,
    'failureReason': failureReason,
    'order': order?.toMap(),
    'refundRequestedAt': refundRequestedAt?.toUtc().toIso8601String(),
    'refundReason': refundReason,
  };

  @override
  bool operator ==(Object other) =>
      other is MoneyTransaction &&
      other.id == id &&
      other.code == code &&
      other.type == type &&
      other.title == title &&
      other.amount == amount &&
      other.direction == direction &&
      other.status == status &&
      other.createdAt == createdAt &&
      other.source == source &&
      other.target == target &&
      other.category == category &&
      other.note == note &&
      other.receiptId == receiptId &&
      other.failureReason == failureReason &&
      other.order == order &&
      other.refundRequestedAt == refundRequestedAt &&
      other.refundReason == refundReason;

  @override
  int get hashCode => Object.hash(
    id,
    code,
    type,
    title,
    amount,
    direction,
    status,
    createdAt,
    source,
    target,
    category,
    note,
    receiptId,
    failureReason,
    order,
    refundRequestedAt,
    refundReason,
  );
}
