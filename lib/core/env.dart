/// Build-time configuration passed with `--dart-define`.
///
/// Example: `flutter run --dart-define=API_BASE_URL=https://<name>.onrender.com/api/v1`
abstract final class Env {
  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');
}
