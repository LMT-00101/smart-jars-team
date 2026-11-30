/// A Vietnamese bank from the VietQR list (`GET https://api.vietqr.io/v2/banks`).
class Bank {
  const Bank({
    required this.bin,
    required this.code,
    required this.shortName,
    required this.name,
    this.logo,
  });

  /// Parses one item of the VietQR `data` array (fields `bin`, `code`,
  /// `shortName`, `name`, `logo`; the others are ignored).
  factory Bank.fromMap(Map<String, dynamic> map) => Bank(
    bin: map['bin'] as String? ?? '',
    code: map['code'] as String? ?? '',
    shortName: map['shortName'] as String? ?? '',
    name: map['name'] as String? ?? '',
    logo: map['logo'] as String?,
  );

  /// 6-digit bank id, e.g. `970436`.
  final String bin;

  /// Short code, e.g. `VCB`.
  final String code;

  /// e.g. `Vietcombank`.
  final String shortName;

  /// Full Vietnamese name.
  final String name;

  /// Logo URL (https).
  final String? logo;

  Map<String, dynamic> toMap() => {
    'bin': bin,
    'code': code,
    'shortName': shortName,
    'name': name,
    'logo': logo,
  };

  /// Whether [query] (already lower-cased) matches the short name, code, full
  /// name or BIN.
  bool matches(String query) {
    if (query.isEmpty) return true;
    return shortName.toLowerCase().contains(query) ||
        code.toLowerCase().contains(query) ||
        name.toLowerCase().contains(query) ||
        bin.contains(query);
  }

  @override
  bool operator ==(Object other) =>
      other is Bank &&
      other.bin == bin &&
      other.code == code &&
      other.shortName == shortName &&
      other.name == name &&
      other.logo == logo;

  @override
  int get hashCode => Object.hash(bin, code, shortName, name, logo);
}
