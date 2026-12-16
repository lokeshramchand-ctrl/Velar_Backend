abstract final class AppConfig {
  static const String apiKey = String.fromEnvironment('VELAR_API_KEY', defaultValue: placeholderApiKey);

  static const String placeholderApiKey = 'velar_test_key_123';

  static const String devEmail = String.fromEnvironment('DEV_EMAIL');
  static const String devPassword = String.fromEnvironment('DEV_PASSWORD');
}
