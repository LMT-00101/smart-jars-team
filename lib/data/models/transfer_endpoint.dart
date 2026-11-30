/// Source or target of a jar transfer: the wallet or one of the user's jars.
sealed class TransferEndpoint {
  const TransferEndpoint();

  Map<String, dynamic> toMap();
}

/// Money in the app not yet put into a jar ("Ví").
class WalletEndpoint extends TransferEndpoint {
  const WalletEndpoint();

  @override
  Map<String, dynamic> toMap() => {'kind': 'wallet'};

  @override
  bool operator ==(Object other) => other is WalletEndpoint;

  @override
  int get hashCode => 0;
}

class JarEndpoint extends TransferEndpoint {
  const JarEndpoint(this.jarId);

  final String jarId;

  @override
  Map<String, dynamic> toMap() => {'kind': 'jar', 'id': jarId};

  @override
  bool operator ==(Object other) =>
      other is JarEndpoint && other.jarId == jarId;

  @override
  int get hashCode => jarId.hashCode;
}
