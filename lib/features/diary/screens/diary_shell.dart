import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/theme/app_colors.dart';
import '../models/diary_film.dart';
import '../providers/diary_providers.dart';
import 'diary_calendar_screen.dart';
import 'diary_home_screen.dart';
import 'diary_settings_screen.dart';

/// Three tabs, nothing else: 首页 / 日历 / 设置.
class DiaryShell extends ConsumerStatefulWidget {
  const DiaryShell({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<DiaryShell> createState() => _DiaryShellState();
}

class _DiaryShellState extends ConsumerState<DiaryShell> {
  late int _index = widget.initialTab;

  @override
  void initState() {
    super.initState();
    // 后台把旧记录里存下的俄语片名换成当前语言，界面照常先渲染。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final DiaryFilmsNotifier diary = ref.read(diaryFilmsProvider.notifier);
      unawaited(diary.refreshLocalizedTitles());
      unawaited(diary.fillMissingRatings());
      unawaited(
        ref
            .read(diaryCreditsLoaderProvider)
            .fillMissing(ref.read(watchedFilmsProvider)),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(watchedFilmsProvider, (_, List<DiaryFilm> films) {
      unawaited(ref.read(diaryCreditsLoaderProvider).fillMissing(films));
    });
    ref.listen(diaryCreditsLoaderProvider, (_, DiaryCreditsLoader loader) {
      unawaited(loader.fillMissing(ref.read(watchedFilmsProvider)));
    });
    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: _index,
        children: const <Widget>[
          DiaryHomeScreen(),
          DiaryCalendarScreen(),
          DiarySettingsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (int index) => setState(() => _index = index),
        height: 60,
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.brand.withValues(alpha: 0.14),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: <Widget>[
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined, color: AppColors.textTertiary),
            selectedIcon: Icon(Icons.grid_view_rounded, color: AppColors.brand),
            label: '首页',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined,
                color: AppColors.textTertiary),
            selectedIcon:
                Icon(Icons.calendar_month, color: AppColors.brand),
            label: '日历',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined, color: AppColors.textTertiary),
            selectedIcon: Icon(Icons.settings, color: AppColors.brand),
            label: '设置',
          ),
        ],
      ),
    );
  }
}
