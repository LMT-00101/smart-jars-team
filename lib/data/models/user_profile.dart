/// Profile of the signed-in user, as returned by `GET /users/me`.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.phone,
    required this.accountNo,
    required this.walletBalance,
    this.avatarBase64,
    this.createdAt,
  });

  factory UserProfile.fromMap(Map<String, dynamic> map) => UserProfile(
    uid: map['uid'] as String,
    displayName: map['displayName'] as String? ?? '',
    email: map['email'] as String?,
    phone: map['phone'] as String? ?? '',
    accountNo: map['accountNo'] as String? ?? '',
    walletBalance: (map['walletBalance'] as num?)?.toInt() ?? 0,
    avatarBase64: map['avatarBase64'] as String?,
    createdAt: map['createdAt'] == null
        ? null
        : DateTime.parse(map['createdAt'] as String),
  );

  final String uid;
  final String displayName;
  final String? email;
  final String phone;
  final String accountNo;

  /// Money not yet assigned to any jar, in dong.
  final int walletBalance;
  final String? avatarBase64;
  final DateTime? createdAt;

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'displayName': displayName,
    'email': email,
    'phone': phone,
    'accountNo': accountNo,
    'walletBalance': walletBalance,
    'avatarBase64': avatarBase64,
    'createdAt': createdAt?.toUtc().toIso8601String(),
  };

  UserProfile copyWith({
    String? displayName,
    int? walletBalance,
    String? avatarBase64,
    bool clearAvatar = false,
  }) => UserProfile(
    uid: uid,
    displayName: displayName ?? this.displayName,
    email: email,
    phone: phone,
    accountNo: accountNo,
    walletBalance: walletBalance ?? this.walletBalance,
    avatarBase64: clearAvatar ? null : (avatarBase64 ?? this.avatarBase64),
    createdAt: createdAt,
  );

  @override
  bool operator ==(Object other) =>
      other is UserProfile &&
      other.uid == uid &&
      other.displayName == displayName &&
      other.email == email &&
      other.phone == phone &&
      other.accountNo == accountNo &&
      other.walletBalance == walletBalance &&
      other.avatarBase64 == avatarBase64 &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(
    uid,
    displayName,
    email,
    phone,
    accountNo,
    walletBalance,
    avatarBase64,
    createdAt,
  );
}
