import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../shared/constants/api_defaults.dart';
import '../../../shared/theme/app_theme_id.dart';

/// SharedPreferences instance loaded in main() and injected via
/// `sharedPreferencesProvider.overrideWithValue(...)`.
class SettingsKeys {
  const SettingsKeys._();

  static const String tmdbApiKey = 'tmdb_api_key';

  static const String tmdbLanguage = 'tmdb_language';
  static const String tmdbLanguageDefault = 'zh-CN';

  static const String appLanguage = 'app_language';
  static const String appLanguageDefault = 'zh';

  static const String appTheme = 'app_theme';

  static const String textScale = 'text_scale';
  static const double textScaleDefault = 1.0;

  static const String uiScale = 'ui_scale';
  static const double uiScaleDefault = 1.0;

  static const String skipPickerOnce = 'skip_picker_once';
}

/// The few knobs 余帧 actually has: theme, zoom, text scale, TMDB access.
class SettingsState {
  const SettingsState({
    this.tmdbApiKey,
    this.tmdbLanguage = SettingsKeys.tmdbLanguageDefault,
    this.appLanguage = SettingsKeys.appLanguageDefault,
    this.appTheme = AppThemeId.light,
    this.textScale = SettingsKeys.textScaleDefault,
    this.uiScale = SettingsKeys.uiScaleDefault,
  });

  final String? tmdbApiKey;

  final String tmdbLanguage;

  final String appLanguage;

  final AppThemeId appTheme;

  final double textScale;

  final double uiScale;

  bool get hasTmdbKey => tmdbApiKey != null && tmdbApiKey!.isNotEmpty;

  /// True when the key is the one compiled into the build, not a user's own.
  bool get isTmdbKeyBuiltIn => tmdbApiKey == ApiDefaults.tmdbApiKey;

  SettingsState copyWith({
    String? tmdbApiKey,
    String? tmdbLanguage,
    String? appLanguage,
    AppThemeId? appTheme,
    double? textScale,
    double? uiScale,
  }) {
    return SettingsState(
      tmdbApiKey: tmdbApiKey ?? this.tmdbApiKey,
      tmdbLanguage: tmdbLanguage ?? this.tmdbLanguage,
      appLanguage: appLanguage ?? this.appLanguage,
      appTheme: appTheme ?? this.appTheme,
      textScale: textScale ?? this.textScale,
      uiScale: uiScale ?? this.uiScale,
    );
  }
}

class SettingsNotifier extends Notifier<SettingsState> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  SettingsState build() {
    final String? userKey = _prefs.getString(SettingsKeys.tmdbApiKey);
    return SettingsState(
      tmdbApiKey: (userKey != null && userKey.isNotEmpty)
          ? userKey
          : (ApiDefaults.hasTmdbKey ? ApiDefaults.tmdbApiKey : null),
      tmdbLanguage: _prefs.getString(SettingsKeys.tmdbLanguage) ??
          SettingsKeys.tmdbLanguageDefault,
      appLanguage: _prefs.getString(SettingsKeys.appLanguage) ??
          SettingsKeys.appLanguageDefault,
      appTheme: AppThemeId.fromId(_prefs.getString(SettingsKeys.appTheme)),
      textScale:
          _prefs.getDouble(SettingsKeys.textScale) ?? SettingsKeys.textScaleDefault,
      uiScale:
          _prefs.getDouble(SettingsKeys.uiScale) ?? SettingsKeys.uiScaleDefault,
    );
  }

  Future<void> setAppTheme(AppThemeId theme) async {
    if (theme == state.appTheme) return;
    await _prefs.setString(SettingsKeys.appTheme, theme.id);
    state = state.copyWith(appTheme: theme);
  }

  Future<void> setAppLanguage(String language) async {
    if (language == state.appLanguage) return;
    await _prefs.setString(SettingsKeys.appLanguage, language);
    state = state.copyWith(appLanguage: language);
  }

  Future<void> setTmdbLanguage(String language) async {
    if (language == state.tmdbLanguage) return;
    await _prefs.setString(SettingsKeys.tmdbLanguage, language);
    state = state.copyWith(tmdbLanguage: language);
  }

  Future<void> setTmdbApiKey(String? key) async {
    final String? cleaned = (key == null || key.trim().isEmpty) ? null : key.trim();
    if (cleaned == null) {
      await _prefs.remove(SettingsKeys.tmdbApiKey);
    } else {
      await _prefs.setString(SettingsKeys.tmdbApiKey, cleaned);
    }
    state = state.copyWith(tmdbApiKey: cleaned);
  }

  Future<void> setTextScale(double scale) async {
    final double clamped = scale.clamp(0.85, 1.3);
    await _prefs.setDouble(SettingsKeys.textScale, clamped);
    state = state.copyWith(textScale: clamped);
  }

  Future<void> setUiScale(double scale) async {
    final double clamped = scale.clamp(0.5, 2.0);
    await _prefs.setDouble(SettingsKeys.uiScale, clamped);
    state = state.copyWith(uiScale: clamped);
  }

  /// Ctrl+wheel zoom, one step at a time.
  Future<void> stepUiScale(int steps) => setUiScale(state.uiScale + steps * 0.1);
}

final Provider<SharedPreferences> sharedPreferencesProvider =
    Provider<SharedPreferences>((Ref ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden');
});

final NotifierProvider<SettingsNotifier, SettingsState> settingsNotifierProvider =
    NotifierProvider<SettingsNotifier, SettingsState>(SettingsNotifier.new);
