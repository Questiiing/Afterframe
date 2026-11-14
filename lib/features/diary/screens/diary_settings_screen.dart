import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/diary_backup_service.dart';
import '../../../features/settings/providers/settings_provider.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_theme_id.dart';
import '../providers/diary_settings.dart';

/// Four rows, no more: 豆瓣 / IMDb / 外观 / 备份.
class DiarySettingsScreen extends ConsumerWidget {
  const DiarySettingsScreen({super.key});

  static const String lastBackupKey = 'diary_last_backup_at';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool douban = ref.watch(showDoubanScoresProvider);
    final bool imdb = ref.watch(showImdbScoresProvider);
    final AppThemeId theme = ref.watch(
      settingsNotifierProvider.select((SettingsState s) => s.appTheme),
    );
    final SharedPreferences prefs = ref.watch(sharedPreferencesProvider);
    final int? lastBackupMs = prefs.getInt(lastBackupKey);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: <Widget>[
          Text(
            '设置',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.surfaceBorder),
            ),
            child: Column(
              children: <Widget>[
                _SwitchRow(
                  label: '豆瓣评分',
                  value: douban,
                  onChanged: (bool v) =>
                      ref.read(showDoubanScoresProvider.notifier).set(v),
                ),
                _divider(),
                _SwitchRow(
                  label: 'IMDb 评分',
                  value: imdb,
                  onChanged: (bool v) =>
                      ref.read(showImdbScoresProvider.notifier).set(v),
                ),
                _divider(),
                _ValueRow(
                  label: '外观',
                  value: theme == AppThemeId.light ? '浅色' : '深色',
                  onTap: () => _pickTheme(context, ref, theme),
                ),
                _divider(),
                _ValueRow(
                  label: '备份与导出',
                  value: lastBackupMs == null
                      ? '每周自动 · 还没备份过'
                      : '每周自动 · 上次 ${_formatStamp(lastBackupMs)}',
                  onTap: () => _backup(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '想看的清单放在首页右上角的入口里，不进日历、不进统计。',
              style: TextStyle(
                fontSize: 11,
                height: 1.6,
                color: AppColors.textTertiary,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              '余帧 v0.1',
              style: TextStyle(fontSize: 10.5, color: AppColors.textTertiary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(
        height: 1,
        margin: const EdgeInsets.only(left: 14),
        color: AppColors.surfaceBorder,
      );

  static String _formatStamp(int millis) {
    final DateTime date =
        DateTime.fromMillisecondsSinceEpoch(millis).toLocal();
    String two(int v) => v < 10 ? '0$v' : '$v';
    return '${two(date.month)}-${two(date.day)}';
  }

  Future<void> _pickTheme(
    BuildContext context,
    WidgetRef ref,
    AppThemeId current,
  ) async {
    final AppThemeId? picked = await showModalBottomSheet<AppThemeId>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final AppThemeId id in <AppThemeId>[
              AppThemeId.light,
              AppThemeId.dark,
            ])
              ListTile(
                title: Text(
                  id == AppThemeId.light ? '浅色' : '深色',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textPrimary,
                  ),
                ),
                trailing: id == current
                    ? Icon(Icons.check, size: 18, color: AppColors.brand)
                    : null,
                onTap: () => Navigator.of(ctx).pop(id),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    await ref.read(settingsNotifierProvider.notifier).setAppTheme(picked);
  }

  Future<void> _backup(BuildContext context, WidgetRef ref) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final SharedPreferences prefs = ref.read(sharedPreferencesProvider);
    final int? lastBackupMs = prefs.getInt(lastBackupKey);

    final bool? run = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '备份与导出',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                lastBackupMs == null
                    ? '还没有备份过。备份会把片单、评分和短评打包成一个文件，你自己挑地方存。'
                    : '上次备份：${_formatStamp(lastBackupMs)}。备份是一个文件，存到哪由你决定。',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.65,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.brand,
                    foregroundColor: AppColors.onBrand,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('立即备份', style: TextStyle(fontSize: 13)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (run != true) return;

    messenger.showSnackBar(
      const SnackBar(content: Text('正在备份…')),
    );
    try {
      final DiaryBackupResult result =
          await ref.read(diaryBackupServiceProvider).createBackup();
      if (result.success) {
        await prefs.setInt(lastBackupKey, DateTime.now().millisecondsSinceEpoch);
        messenger.showSnackBar(
          SnackBar(content: Text('备份完成：${result.filePath ?? ''}')),
        );
      } else if (result.error != null) {
        messenger.showSnackBar(SnackBar(content: Text(result.error!)));
      }
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('备份失败：$error')));
    }
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeTrackColor: AppColors.brand,
          ),
        ],
      ),
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
              ),
            ),
            Text(
              value,
              style: TextStyle(fontSize: 12, color: AppColors.textTertiary),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right,
                size: 16, color: AppColors.textTertiary),
          ],
        ),
      ),
    );
  }
}