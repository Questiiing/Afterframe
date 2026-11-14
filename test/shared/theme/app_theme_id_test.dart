import 'package:flutter_test/flutter_test.dart';
import 'package:tonkatsu_box/shared/theme/app_palette.dart';
import 'package:tonkatsu_box/shared/theme/app_theme_id.dart';

void main() {
  group('AppThemeId', () {
    group('fromId', () {
      test('возвращает light для "light"', () {
        expect(AppThemeId.fromId('light'), AppThemeId.light);
      });

      test('возвращает dark для "dark"', () {
        expect(AppThemeId.fromId('dark'), AppThemeId.dark);
      });

      test('возвращает light для null', () {
        expect(AppThemeId.fromId(null), AppThemeId.light);
      });

      test('возвращает light для неизвестного значения', () {
        expect(AppThemeId.fromId('neon'), AppThemeId.light);
      });
    });

    group('palette', () {
      test('каждой теме соответствует своя палитра', () {
        expect(AppThemeId.light.palette, same(AppPalette.light));
        expect(AppThemeId.dark.palette, same(AppPalette.dark));
      });
    });

    group('id', () {
      test('id уникален для каждой темы', () {
        final Set<String> ids =
            AppThemeId.values.map((AppThemeId t) => t.id).toSet();
        expect(ids.length, AppThemeId.values.length);
      });
    });
  });
}
