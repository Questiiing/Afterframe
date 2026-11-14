import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/settings/providers/settings_provider.dart';
import '../../shared/constants/api_defaults.dart';

/// TMDB credentials, resolved in main() before runApp() and injected via a
/// ProviderScope override. 余帧 has a single data source, so this is one key.
class ApiKeys {
  const ApiKeys({this.tmdbApiKey});

  /// Key precedence: user key → built-in (ApiDefaults) → null.
  factory ApiKeys.fromPrefs(SharedPreferences prefs) {
    final String? userKey = prefs.getString(SettingsKeys.tmdbApiKey);
    if (userKey != null && userKey.isNotEmpty) {
      return ApiKeys(tmdbApiKey: userKey);
    }
    return ApiKeys(tmdbApiKey: ApiDefaults.hasTmdbKey ? ApiDefaults.tmdbApiKey : null);
  }

  final String? tmdbApiKey;
}

/// Derived from [settingsNotifierProvider] rather than overridden in main(),
/// so a key pasted under Settings → TMDB Key takes effect without a restart.
final Provider<ApiKeys> apiKeysProvider = Provider<ApiKeys>((Ref ref) {
  final String? key = ref.watch(settingsNotifierProvider).tmdbApiKey;
  return ApiKeys(tmdbApiKey: key);
});
