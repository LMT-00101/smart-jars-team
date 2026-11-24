import '../models/account_info.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';

abstract class UserRepository {
  /// `POST /users`: creates profile, account number and default jars (idempotent).
  /// Needs an OTP-verified [phone] and the token of its internal Firebase account.
  /// [email] is the user's real email, stored as profile info.
  Future<UserProfile> createProfile({
    required String displayName,
    required String phone,
    required String email,
  });

  /// `GET /users/me`. Throws `ApiException` 404 `user_not_found` if no profile.
  Future<UserProfile> getMe();

  /// `PATCH /users/me`. Pass [clearAvatar] to remove the avatar.
  Future<UserProfile> updateMe({
    String? displayName,
    String? avatarBase64,
    bool clearAvatar = false,
  });

  /// `GET /accounts/{accountNo}`.
  Future<AccountInfo> lookupAccount(String accountNo);
}

class ApiUserRepository implements UserRepository {
  ApiUserRepository(this._api);

  final ApiClient _api;

  @override
  Future<UserProfile> createProfile({
    required String displayName,
    required String phone,
    required String email,
  }) async {
    final json = await _api.post(
      '/users',
      body: {
        'displayName': displayName.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
      },
    );
    return UserProfile.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<UserProfile> getMe() async {
    final json = await _api.get('/users/me');
    return UserProfile.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<UserProfile> updateMe({
    String? displayName,
    String? avatarBase64,
    bool clearAvatar = false,
  }) async {
    final json = await _api.patch(
      '/users/me',
      body: {
        if (displayName != null) 'displayName': displayName.trim(),
        if (clearAvatar)
          'avatarBase64': null
        else
          'avatarBase64': ?avatarBase64,
      },
    );
    return UserProfile.fromMap(json as Map<String, dynamic>);
  }

  @override
  Future<AccountInfo> lookupAccount(String accountNo) async {
    final json = await _api.get(
      '/accounts/${Uri.encodeComponent(accountNo.trim())}',
    );
    return AccountInfo.fromMap(json as Map<String, dynamic>);
  }
}
