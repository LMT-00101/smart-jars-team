/// Where the money of a transfer (`POST /transfers`) comes from: the wallet,
/// a savings jar or a linked card.
sealed class TransferSource {
  const TransferSource();

  Map<String, dynamic> toMap();
}

class WalletSource extends TransferSource {
  const WalletSource();

  @override
  Map<String, dynamic> toMap() => {'kind': 'wallet'};

  @override
  bool operator ==(Object other) => other is WalletSource;

  @override
  int get hashCode => 0;
}

class JarSource extends TransferSource {
  const JarSource(this.jarId);

  final String jarId;

  @override
  Map<String, dynamic> toMap() => {'kind': 'jar', 'id': jarId};

  @override
  bool operator ==(Object other) => other is JarSource && other.jarId == jarId;

  @override
  int get hashCode => jarId.hashCode;
}

/// A linked card: the bank debits it, app balances do not change.
class CardSource extends TransferSource {
  const CardSource(this.linkedBankId);

  final String linkedBankId;

  @override
  Map<String, dynamic> toMap() => {
    'kind': 'bank',
    'linkedBankId': linkedBankId,
  };

  @override
  bool operator ==(Object other) =>
      other is CardSource && other.linkedBankId == linkedBankId;

  @override
  int get hashCode => linkedBankId.hashCode;
}

/// Who receives a transfer: another Smart Jars user or a bank account.
sealed class TransferTarget {
  const TransferTarget();

  Map<String, dynamic> toMap();
}

/// Another Smart Jars user; the account number is their phone number.
class UserTarget extends TransferTarget {
  const UserTarget(this.accountNo);

  final String accountNo;

  @override
  Map<String, dynamic> toMap() => {'kind': 'user', 'accountNo': accountNo};

  @override
  bool operator ==(Object other) =>
      other is UserTarget && other.accountNo == accountNo;

  @override
  int get hashCode => accountNo.hashCode;
}

class BankTarget extends TransferTarget {
  const BankTarget({
    required this.bankBin,
    required this.bankShortName,
    required this.accountNumber,
    required this.holderName,
  });

  final String bankBin;
  final String bankShortName;
  final String accountNumber;
  final String holderName;

  @override
  Map<String, dynamic> toMap() => {
    'kind': 'bank',
    'bankBin': bankBin,
    'bankShortName': bankShortName,
    'accountNumber': accountNumber,
    'holderName': holderName,
  };

  @override
  bool operator ==(Object other) =>
      other is BankTarget &&
      other.bankBin == bankBin &&
      other.bankShortName == bankShortName &&
      other.accountNumber == accountNumber &&
      other.holderName == holderName;

  @override
  int get hashCode =>
      Object.hash(bankBin, bankShortName, accountNumber, holderName);
}
