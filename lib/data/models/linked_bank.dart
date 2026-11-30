/// A card / bank account linked by the user (`GET /linked-banks`).
/// Only the last 4 digits of the number are known (`accountMasked`).
class LinkedBank {
  const LinkedBank({
    required this.id,
    required this.bankBin,
    required this.bankShortName,
    required this.accountMasked,
    required this.holderName,
    this.logo,
    this.createdAt,
  });

  factory LinkedBank.fromMap(Map<String, dynamic> map) => LinkedBank(
    id: map['id'] as String,
    bankBin: map['bankBin'] as String? ?? '',
    bankShortName: map['bankShortName'] as String? ?? '',
    logo: map['logo'] as String?,
    accountMasked: map['accountMasked'] as String? ?? '',
    holderName: map['holderName'] as String? ?? '',
    createdAt: map['createdAt'] == null
        ? null
        : DateTime.parse(map['createdAt'] as String),
  );

  final String id;
  final String bankBin;
  final String bankShortName;
  final String? logo;

  /// e.g. `****6789`.
  final String accountMasked;

  /// Upper case, e.g. `NGUYEN VAN A`.
  final String holderName;
  final DateTime? createdAt;

  /// Same text the backend uses in transactions: `Vietcombank ****6789`.
  String get label => '$bankShortName $accountMasked';

  Map<String, dynamic> toMap() => {
    'id': id,
    'bankBin': bankBin,
    'bankShortName': bankShortName,
    'logo': logo,
    'accountMasked': accountMasked,
    'holderName': holderName,
    'createdAt': createdAt?.toUtc().toIso8601String(),
  };

  @override
  bool operator ==(Object other) =>
      other is LinkedBank &&
      other.id == id &&
      other.bankBin == bankBin &&
      other.bankShortName == bankShortName &&
      other.logo == logo &&
      other.accountMasked == accountMasked &&
      other.holderName == holderName &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(
    id,
    bankBin,
    bankShortName,
    logo,
    accountMasked,
    holderName,
    createdAt,
  );
}
