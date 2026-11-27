import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Runtime configuration.
///
/// Production web builds get values compiled in with `--dart-define` (see
/// scripts/vercel_build.sh), which saves a network request before the app
/// can start. Local runs fall back to the bundled `.env` file.
class EnvConfig {
  EnvConfig._();

  static const _defines = {
    'SUPABASE_URL': String.fromEnvironment('SUPABASE_URL'),
    'SUPABASE_ANON_KEY': String.fromEnvironment('SUPABASE_ANON_KEY'),
    'PUBLIC_SHOP_URL': String.fromEnvironment('PUBLIC_SHOP_URL'),
  };

  static bool _dotenvLoaded = false;

  static Future<void> load() async {
    if (_defines['SUPABASE_URL']!.isNotEmpty && _defines['SUPABASE_ANON_KEY']!.isNotEmpty) return;
    await dotenv.load(fileName: '.env');
    _dotenvLoaded = true;
  }

  static String get supabaseUrl => _require('SUPABASE_URL');
  static String get supabaseAnonKey => _require('SUPABASE_ANON_KEY');

  /// Optional public site address for share links from mobile builds.
  static String? get publicShopUrl => _get('PUBLIC_SHOP_URL');

  static String? _get(String key) {
    final defined = _defines[key];
    if (defined != null && defined.isNotEmpty) return defined;
    if (!_dotenvLoaded) return null;
    final value = dotenv.maybeGet(key);
    return (value == null || value.isEmpty) ? null : value;
  }

  static String _require(String key) {
    final value = _get(key);
    if (value == null || value.startsWith('REPLACE_WITH')) {
      throw StateError(
        'Missing/placeholder value for "$key". Pass --dart-define=$key=... '
        'or copy .env.example to .env and fill in your Supabase project credentials.',
      );
    }
    return value;
  }
}
