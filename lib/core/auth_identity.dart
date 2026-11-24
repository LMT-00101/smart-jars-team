/// Firebase Auth identifies users by an internal email derived from the phone
/// number; the user never sees it (their real email is only profile info).
/// Must match `backend/src/services/auth_identity.ts`.
const String authEmailDomain = 'smartjars.example.com';

/// `0912345678` → `0912345678@smartjars.example.com`.
String authEmailForPhone(String phone) => '${phone.trim()}@$authEmailDomain';
