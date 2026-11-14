/// Date strings the diary shows. Hand-rolled so no locale data is needed.
library;

import 'package:core/models/watch_entry.dart';

bool isFutureDiaryDate(DateTime day) =>
    WatchEntry.dayOnly(day).isAfter(WatchEntry.dayOnly(DateTime.now()));

String _two(int value) => value < 10 ? '0$value' : '$value';

/// `2026-11-14`.
String formatDiaryDate(DateTime date) =>
    '${date.year}-${_two(date.month)}-${_two(date.day)}';

/// `11-09`, the card's "last watched" stamp.
String formatMonthDay(DateTime date) =>
    '${_two(date.month)}-${_two(date.day)}';

/// `11 月 9 日`, the day sheet's title.
String formatDayTitle(DateTime date) =>
    '${date.month} 月 ${date.day} 日';

/// `2026 年 11 月`, the calendar header.
String formatMonthTitle(DateTime month) =>
    '${month.year} 年 ${month.month} 月';

/// One decimal place; an unscored viewing reads `—`.
String formatScore(double? score) =>
    score == null ? '—' : score.toStringAsFixed(1);

/// `昨天` / `前天` / `11 月 9 日`.
String formatRelativeDay(DateTime day, {required DateTime today}) {
  final DateTime a = DateTime(day.year, day.month, day.day);
  final DateTime b = DateTime(today.year, today.month, today.day);
  final int diff = b.difference(a).inDays;
  return switch (diff) {
    0 => '今天',
    1 => '昨天',
    2 => '前天',
    _ => formatDayTitle(a),
  };
}

/// Monday-first weekday index (0 = Monday) for the calendar grid.
int weekdayIndexMondayFirst(DateTime day) => (day.weekday + 6) % 7;

/// Days in [month], 1-based month.
int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;
