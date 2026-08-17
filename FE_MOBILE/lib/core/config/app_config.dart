/// Build-time configuration supplied with `--dart-define`.
class AppConfig {
  const AppConfig._(this.apiBaseUrl);

  static const String _rawApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://tumble-distrust-recognize.ngrok-free.dev/api/v1',
  );

  factory AppConfig.fromEnvironment() =>
      AppConfig.fromApiBaseUrl(_rawApiBaseUrl);

  /// Parses a URL independently of compile-time environment values.
  factory AppConfig.fromApiBaseUrl(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw const FormatException(
        'API_BASE_URL is not configured. Provide an absolute URL with '
        '--dart-define=API_BASE_URL=https://api.example.com/api/v1',
      );
    }
    if (value != trimmed || value.contains(RegExp(r'\s'))) {
      throw const FormatException(
        'Invalid API_BASE_URL. Whitespace is not allowed in the URL.',
      );
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      throw const FormatException(
        'Invalid API_BASE_URL. Expected an absolute URL such as '
        'https://api.example.com/api/v1',
      );
    }

    return AppConfig._('${trimmed.replaceFirst(RegExp(r'/+$'), '')}/');
  }

  final String apiBaseUrl;
}
