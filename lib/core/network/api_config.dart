class ApiConfig {
  ApiConfig._();

  /// Override at build time with:
  /// flutter run --dart-define=API_BASE_URL=http://192.168.1.9:8000/api
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.1.9:8000/api',
  );

  static Uri endpoint(String path) {
    return Uri.parse('${baseUrl.replaceFirst(RegExp(r'/$'), '')}/$path');
  }
}
