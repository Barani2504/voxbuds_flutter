import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:vox_motion/vox_motion.dart';

/// Environment configuration loaded from `--dart-define` overrides and `.env`.
///
/// Precedence for each setting:
/// 1. Compile-time `--dart-define` (e.g. `--dart-define=SUPABASE_ANON_KEY=...`)
/// 2. Runtime `.env` asset loaded via `flutter_dotenv`
/// 3. Built-in fallback for public defaults ([defaultSupabaseUrl])
abstract final class VoxEnv {
  /// Configured Supabase backend project URL.
  static const String defaultSupabaseUrl =
      'https://mjmfgmqljfgqwcmrrfvs.supabase.co';

  static const String _defineSupabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
  );
  static const String _defineSupabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );
  static const String _defineJamendoClientId = String.fromEnvironment(
    'JAMENDO_CLIENT_ID',
  );

  static bool _loaded = false;
  static Map<String, String> _overrides = const {};

  /// Loads `.env` once at startup. Safe in headless tests and offline boots.
  static Future<void> load({String fileName = '.env'}) async {
    if (_loaded || isFlutterTestEnv) {
      _loaded = true;
      return;
    }
    try {
      await dotenv.load(fileName: fileName);
    } on Object {
      // Missing or unreadable .env still preserves `--dart-define` and defaults.
    }
    _loaded = true;
  }

  /// Injects in-memory overrides for unit tests without touching disk assets.
  static void setTestOverrides(Map<String, String> values) {
    _overrides = Map<String, String>.unmodifiable(values);
  }

  /// Clears test overrides.
  static void clearTestOverrides() {
    _overrides = const {};
  }

  /// Parses raw `.env` text into key-value pairs (useful for diagnostics/tests).
  static Map<String, String> parseDotEnvString(String source) {
    final result = <String, String>{};
    for (final rawLine in source.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final eqIndex = line.indexOf('=');
      if (eqIndex <= 0) continue;
      final key = line.substring(0, eqIndex).trim();
      var value = line.substring(eqIndex + 1).trim();
      if (value.length >= 2 &&
          ((value.startsWith('"') && value.endsWith('"')) ||
              (value.startsWith("'") && value.endsWith("'")))) {
        value = value.substring(1, value.length - 1);
      }
      result[key] = value;
    }
    return result;
  }

  static String _read(String key, {String fallback = ''}) {
    final testValue = _overrides[key];
    if (testValue != null && testValue.isNotEmpty) return testValue.trim();

    if (dotenv.isInitialized) {
      final envValue = dotenv.maybeGet(key);
      if (envValue != null && envValue.trim().isNotEmpty) {
        return envValue.trim();
      }
    }
    return fallback;
  }

  /// Active Supabase project URL.
  static String get supabaseUrl => _defineSupabaseUrl.isNotEmpty
      ? _defineSupabaseUrl.trim()
      : _read('SUPABASE_URL', fallback: defaultSupabaseUrl);

  /// Active Supabase client anon/publishable key from `.env` or `--dart-define`.
  static String get supabaseAnonKey => _defineSupabaseAnonKey.isNotEmpty
      ? _defineSupabaseAnonKey.trim()
      : _read('SUPABASE_ANON_KEY');

  /// Optional Jamendo client ID from `.env` or `--dart-define`.
  static String get jamendoClientId => _defineJamendoClientId.isNotEmpty
      ? _defineJamendoClientId.trim()
      : _read('JAMENDO_CLIENT_ID');

  /// `true` when both [supabaseUrl] and [supabaseAnonKey] are present.
  static bool get isSupabaseConfigured =>
      supabaseUrl.startsWith('https://') && supabaseAnonKey.isNotEmpty;
}
