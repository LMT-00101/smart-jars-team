/// Result of `POST /auth/otp/request`.
class OtpChallenge {
  const OtpChallenge({
    required this.expiresIn,
    required this.resendAfter,
    this.demoCode,
  });

  factory OtpChallenge.fromMap(Map<String, dynamic> map) => OtpChallenge(
    expiresIn: Duration(seconds: (map['expiresInSeconds'] as num).toInt()),
    resendAfter: Duration(seconds: (map['resendAfterSeconds'] as num).toInt()),
    demoCode: map['demoCode'] as String?,
  );

  /// How long the code stays valid (5 minutes).
  final Duration expiresIn;

  /// Wait before a new code can be requested (30 seconds).
  final Duration resendAfter;

  /// The code itself, only returned by the simulated SMS gateway (demo).
  final String? demoCode;

  Map<String, dynamic> toMap() => {
    'expiresInSeconds': expiresIn.inSeconds,
    'resendAfterSeconds': resendAfter.inSeconds,
    'demoCode': demoCode,
  };

  @override
  bool operator ==(Object other) =>
      other is OtpChallenge &&
      other.expiresIn == expiresIn &&
      other.resendAfter == resendAfter &&
      other.demoCode == demoCode;

  @override
  int get hashCode => Object.hash(expiresIn, resendAfter, demoCode);
}
