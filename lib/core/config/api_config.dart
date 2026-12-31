class ApiConfig {
  ApiConfig._();

  /// Live production backend (override via --dart-define=API_URL=http://10.0.2.2:5002 for local emulator dev)
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://api.vaaknow.com',
  );

  static String get apiBaseUrl => '$baseUrl/api';

  static const int maxDailySeconds = 900; // 15 minutes student well-being limit
  static const int maxImageBytes = 5 * 1024 * 1024;
  static const int maxVideoBytes = 100 * 1024 * 1024;
}
