import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../settings/providers/settings_provider.dart';

/// Whether the 豆瓣 column is shown. Off means the score is still stored —
/// only the display changes.
final NotifierProvider<DoubanScoreToggle, bool> showDoubanScoresProvider =
    NotifierProvider<DoubanScoreToggle, bool>(DoubanScoreToggle.new);

class DoubanScoreToggle extends Notifier<bool> {
  static const String key = 'diary_show_douban';

  @override
  bool build() {
    final SharedPreferences prefs = ref.watch(sharedPreferencesProvider);
    return prefs.getBool(key) ?? true;
  }

  Future<void> set(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(key, value);
    state = value;
  }
}

final NotifierProvider<ImdbScoreToggle, bool> showImdbScoresProvider =
    NotifierProvider<ImdbScoreToggle, bool>(ImdbScoreToggle.new);

class ImdbScoreToggle extends Notifier<bool> {
  static const String key = 'diary_show_imdb';

  @override
  bool build() {
    final SharedPreferences prefs = ref.watch(sharedPreferencesProvider);
    return prefs.getBool(key) ?? true;
  }

  Future<void> set(bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(key, value);
    state = value;
  }
}
