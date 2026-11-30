/// A money jar of the signed-in user, as returned by `GET /jars`.
class Jar {
  const Jar({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.balance,
    required this.isSavings,
    required this.order,
    this.createdAt,
  });

  factory Jar.fromMap(Map<String, dynamic> map) => Jar(
    id: map['id'] as String,
    name: map['name'] as String? ?? '',
    icon: map['icon'] as String? ?? 'other',
    color: map['color'] as String? ?? '#9E9E9E',
    balance: (map['balance'] as num?)?.toInt() ?? 0,
    isSavings: map['isSavings'] as bool? ?? false,
    order: (map['order'] as num?)?.toInt() ?? 0,
    createdAt: map['createdAt'] == null
        ? null
        : DateTime.parse(map['createdAt'] as String),
  );

  final String id;
  final String name;

  /// Icon key (see `jarIconKeys` in `core/jar_style.dart`).
  final String icon;

  /// `#RRGGBB`.
  final String color;

  /// In dong.
  final int balance;
  final bool isSavings;
  final int order;
  final DateTime? createdAt;

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'icon': icon,
    'color': color,
    'balance': balance,
    'isSavings': isSavings,
    'order': order,
    'createdAt': createdAt?.toUtc().toIso8601String(),
  };

  Jar copyWith({
    String? name,
    String? icon,
    String? color,
    int? balance,
    bool? isSavings,
    int? order,
  }) => Jar(
    id: id,
    name: name ?? this.name,
    icon: icon ?? this.icon,
    color: color ?? this.color,
    balance: balance ?? this.balance,
    isSavings: isSavings ?? this.isSavings,
    order: order ?? this.order,
    createdAt: createdAt,
  );

  @override
  bool operator ==(Object other) =>
      other is Jar &&
      other.id == id &&
      other.name == name &&
      other.icon == icon &&
      other.color == color &&
      other.balance == balance &&
      other.isSavings == isSavings &&
      other.order == order &&
      other.createdAt == createdAt;

  @override
  int get hashCode =>
      Object.hash(id, name, icon, color, balance, isSavings, order, createdAt);

  @override
  String toString() => 'Jar($id, $name, $balance)';
}
