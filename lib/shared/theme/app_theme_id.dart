import 'app_palette.dart';

/// Selectable app themes. [id] is the SharedPreferences value — stable,
/// never rename.
enum AppThemeId {
  light('light'),
  dark('dark');

  const AppThemeId(this.id);

  final String id;

  AppPalette get palette => switch (this) {
        AppThemeId.light => AppPalette.light,
        AppThemeId.dark => AppPalette.dark,
      };

  static AppThemeId fromId(String? id) => AppThemeId.values.firstWhere(
        (AppThemeId theme) => theme.id == id,
        orElse: () => AppThemeId.light,
      );
}
