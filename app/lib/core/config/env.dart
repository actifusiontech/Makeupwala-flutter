import 'package:flutter_dotenv/flutter_dotenv.dart';

class Env {
  static const String _dartDefineApiBaseUrl =
      String.fromEnvironment('API_BASE_URL');
  static const String _dartDefineEnv = String.fromEnvironment('ENV');
  static const String _defaultApiBaseUrl =
      'https://api.fiyonlab.com/api/v1/makeupwala';

  static String _normalizeBaseUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return _defaultApiBaseUrl;
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  static String get apiBaseUrl {
    if (_dartDefineApiBaseUrl.isNotEmpty) {
      return _normalizeBaseUrl(_dartDefineApiBaseUrl);
    }
    final dotenvUrl = dotenv.isInitialized ? dotenv.env['API_BASE_URL'] : null;
    if (dotenvUrl != null && dotenvUrl.trim().isNotEmpty) {
      return _normalizeBaseUrl(dotenvUrl);
    }
    return _defaultApiBaseUrl;
  }

  static String get environment {
    if (_dartDefineEnv.isNotEmpty) return _dartDefineEnv;
    final dotenvEnv = dotenv.isInitialized ? dotenv.env['ENV'] : null;
    if (dotenvEnv != null && dotenvEnv.trim().isNotEmpty) {
      return dotenvEnv.trim();
    }
    return 'development';
  }
}
