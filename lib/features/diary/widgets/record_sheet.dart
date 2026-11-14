import 'package:core/models/watch_entry.dart';
import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../utils/diary_format.dart';

/// What the user chose in the sheet. `rating == null` is a deliberate
/// "不打分" — still a viewing, just without a score.
class WatchRecord {
  const WatchRecord({
    required this.date,
    this.rating,
    this.note,
  });

  final DateTime date;
  final double? rating;
  final String? note;
}

/// Bottom sheet that logs one viewing. Returns `null` when dismissed.
Future<WatchRecord?> showRecordSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  DateTime? initialDate,
  double? initialRating,
  String? initialNote,
  String confirmLabel = '保存这次观看',
  bool startedUnscored = false,
}) {
  return showModalBottomSheet<WatchRecord>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (BuildContext ctx) => _RecordSheet(
      title: title,
      subtitle: subtitle,
      initialDate: initialDate,
      initialRating: initialRating,
      initialNote: initialNote,
      confirmLabel: confirmLabel,
      startedUnscored: startedUnscored,
    ),
  );
}

class _RecordSheet extends StatefulWidget {
  const _RecordSheet({
    required this.title,
    required this.subtitle,
    required this.initialDate,
    required this.initialRating,
    required this.initialNote,
    required this.confirmLabel,
    required this.startedUnscored,
  });

  final String title;
  final String? subtitle;
  final DateTime? initialDate;
  final double? initialRating;
  final String? initialNote;
  final String confirmLabel;

  /// 修改一条本来就是空分的记录时为 true；新记录一律带默认 7 分。
  final bool startedUnscored;

  @override
  State<_RecordSheet> createState() => _RecordSheetState();
}

class _RecordSheetState extends State<_RecordSheet> {
  late DateTime _date;
  late double _score;
  late bool _unscored;
  late final TextEditingController _note;

  @override
  void initState() {
    super.initState();
    final DateTime today = WatchEntry.dayOnly(DateTime.now());
    final DateTime initial = widget.initialDate ?? today;
    _date = isFutureDiaryDate(initial) ? today : WatchEntry.dayOnly(initial);
    _score = widget.initialRating ?? 7.0;
    _unscored = widget.startedUnscored;
    _note = TextEditingController(text: widget.initialNote ?? '');
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime today = WatchEntry.dayOnly(DateTime.now());
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(today) ? today : _date,
      firstDate: DateTime(1900),
      lastDate: today,
    );
    if (mounted && picked != null) setState(() => _date = picked);
  }

  void _setRelative(int daysAgo) {
    final DateTime now = DateTime.now();
    final DateTime target = now.subtract(Duration(days: daysAgo));
    setState(() => _date = DateTime(target.year, target.month, target.day));
  }

  void _submit() {
    if (isFutureDiaryDate(_date)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('观看日期不能晚于今天')),
      );
      return;
    }
    Navigator.of(context).pop<WatchRecord>(
      WatchRecord(
        date: _date,
        rating: _unscored ? null : _score,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final DateTime today = DateTime.now();
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                '记一次观看',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              if (widget.subtitle != null) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  widget.subtitle!,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),

              _label('观看日期'),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 16),
                      label: Text(
                        formatDiaryDate(_date),
                        style: const TextStyle(fontSize: 13),
                      ),
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        minimumSize: const Size.fromHeight(44),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _chip('今天', () => _setRelative(0), _sameDay(_date, today)),
                  const SizedBox(width: 6),
                  _chip('昨天', () => _setRelative(1),
                      _isDaysAgo(_date, today, 1)),
                  const SizedBox(width: 6),
                  _chip('前天', () => _setRelative(2),
                      _isDaysAgo(_date, today, 2)),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              Row(
                children: <Widget>[
                  _label('我的评分（0.1 步进）'),
                  const Spacer(),
                  ActionChip(
                    label: Text(
                      '不打分',
                      style: TextStyle(
                        fontSize: 11,
                        color: _unscored
                            ? AppColors.onBrand
                            : AppColors.textSecondary,
                      ),
                    ),
                    onPressed: () => setState(() => _unscored = !_unscored),
                    backgroundColor: _unscored
                        ? AppColors.brand
                        : AppColors.surfaceLight,
                    side: BorderSide(
                      color: _unscored
                          ? AppColors.brand
                          : AppColors.surfaceBorder,
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: <Widget>[
                  Text(
                    _unscored ? '—' : _score.toStringAsFixed(1),
                    style: TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w700,
                      height: 1,
                      color: _unscored
                          ? AppColors.textTertiary
                          : AppColors.brand,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '/ 10',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _score,
                min: 0,
                max: 10,
                divisions: 100,
                activeColor: _unscored
                    ? AppColors.textTertiary
                    : AppColors.brand,
                onChanged: _unscored
                    ? null
                    : (double value) => setState(
                          () => _score = double.parse(value.toStringAsFixed(1)),
                        ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  for (final String tick in <String>['0', '5', '10'])
                    Text(
                      tick,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textTertiary,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              _label('短评（可选）'),
              TextField(
                controller: _note,
                maxLines: 4,
                minLines: 3,
                maxLength: 600,
                style: const TextStyle(fontSize: 13.5, height: 1.6),
                decoration: InputDecoration(
                  hintText: '写点什么…（纯文本，只给自己看）',
                  filled: true,
                  fillColor: AppColors.background,
                  counterText: '',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.surfaceBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.surfaceBorder),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                height: AppSpacing.buttonHeight,
                child: FilledButton(
                  onPressed: _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.brand,
                    foregroundColor: AppColors.onBrand,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: Text(
                    widget.confirmLabel,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool _isDaysAgo(DateTime day, DateTime today, int days) =>
      _sameDay(day, today.subtract(Duration(days: days)));

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _chip(String text, VoidCallback onTap, bool active) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? AppColors.brand.withValues(alpha: 0.12)
              : AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? AppColors.brand : AppColors.surfaceBorder,
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: active ? AppColors.brand : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
