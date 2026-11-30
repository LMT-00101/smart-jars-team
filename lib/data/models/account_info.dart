/// Public info of a Smart Jars account (`GET /accounts/{accountNo}`).
class AccountInfo {
  const AccountInfo({required this.accountNo, required this.displayName});

  factory AccountInfo.fromMap(Map<String, dynamic> map) => AccountInfo(
    accountNo: map['accountNo'] as String,
    displayName: map['displayName'] as String? ?? '',
  );

  final String accountNo;
  final String displayName;

  Map<String, dynamic> toMap() => {
    'accountNo': accountNo,
    'displayName': displayName,
  };

  @override
  bool operator ==(Object other) =>
      other is AccountInfo &&
      other.accountNo == accountNo &&
      other.displayName == displayName;

  @override
  int get hashCode => Object.hash(accountNo, displayName);
}
