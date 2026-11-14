import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tonkatsu_box/core/services/api_key_initializer.dart';
import 'package:tonkatsu_box/features/settings/providers/settings_provider.dart';
import 'package:tonkatsu_box/shared/constants/api_defaults.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a user key in prefs wins over the build key', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SettingsKeys.tmdbApiKey: 'user-key',
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    expect(ApiKeys.fromPrefs(prefs).tmdbApiKey, 'user-key');
  });

  test('an empty pref falls back to the build key', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SettingsKeys.tmdbApiKey: '',
    });
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    expect(
      ApiKeys.fromPrefs(prefs).tmdbApiKey,
      ApiDefaults.hasTmdbKey ? ApiDefaults.tmdbApiKey : isNull,
    );
  });

  test('no pref at all still resolves to the build key', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    expect(
      ApiKeys.fromPrefs(prefs).tmdbApiKey,
      ApiDefaults.hasTmdbKey ? ApiDefaults.tmdbApiKey : isNull,
    );
  });
}
