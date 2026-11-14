import 'package:core/models/watch_entry.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/theme/app_colors.dart';
import '../models/diary_film.dart';
import '../providers/diary_providers.dart';
import '../utils/diary_format.dart';
import '../widgets/diary_poster.dart';
import 'diary_search_screen.dart';

/// Month grid where each day wears the art of what was watched. Tap a day for
/// its list, long-press to backfill one.
class DiaryCalendarScreen extends ConsumerStatefulWidget {
  const DiaryCalendarScreen({super.key});

  @override
  ConsumerState<DiaryCalendarScreen> createState() =>
      _DiaryCalendarScreenState();
}

class _DiaryCalendarScreenState extends ConsumerState<DiaryCalendarScreen> {
  double _swipeDistance = 0;

  void _shiftMonth(int offset) {
    ref.read(calendarMonthProvider.notifier).shift(offset);
  }

  Future<void> _chooseMonth(DateTime month) async {
    final DateTime? selected = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      builder: (BuildContext context) => _MonthPicker(month: month),
    );
    if (mounted && selected != null) {
      ref.read(calendarMonthProvider.notifier).jumpTo(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final DateTime month = ref.watch(calendarMonthProvider);
    final AsyncValue<List<WatchEntry>> entriesAsync = ref.watch(
      monthEntriesProvider(month),
    );
    final List<DiaryFilm> films =
        ref.watch(diaryFilmsProvider).valueOrNull ?? const <DiaryFilm>[];
    final Map<int, DiaryFilm> byItem = <int, DiaryFilm>{
      for (final DiaryFilm film in films) film.itemId: film,
    };
    final List<WatchEntry> entries =
        entriesAsync.valueOrNull ?? const <WatchEntry>[];

    final Map<String, List<WatchEntry>> byDay = <String, List<WatchEntry>>{};
    for (final WatchEntry entry in entries) {
      byDay
          .putIfAbsent(
            WatchEntry.dateKey(entry.watchedOn),
            () => <WatchEntry>[],
          )
          .add(entry);
    }

    final DateTime today = WatchEntry.dayOnly(DateTime.now());
    final int days = daysInMonth(month.year, month.month);
    final int leading = weekdayIndexMondayFirst(
      DateTime(month.year, month.month),
    );

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
        children: <Widget>[
          Text(
            '日历',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '点一天看当天片单，长按今天或过去的日期可补录',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              IconButton(
                onPressed:
                    month.year == CalendarMonthNotifier.firstYear &&
                        month.month == 1
                    ? null
                    : () => _shiftMonth(-1),
                icon: Icon(
                  Icons.chevron_left,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
                visualDensity: VisualDensity.compact,
              ),
              Expanded(
                child: TextButton(
                  onPressed: () => _chooseMonth(month),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          formatMonthTitle(month),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Icon(Icons.expand_more, size: 16),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed:
                    month.year == CalendarMonthNotifier.lastYear &&
                        month.month == 12
                    ? null
                    : () => _shiftMonth(1),
                icon: Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              for (final String label in <String>[
                '一',
                '二',
                '三',
                '四',
                '五',
                '六',
                '日',
              ])
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) => _swipeDistance = 0,
            onHorizontalDragUpdate: (DragUpdateDetails details) {
              _swipeDistance += details.delta.dx;
            },
            onHorizontalDragEnd: (_) {
              if (_swipeDistance.abs() >= 40) {
                _shiftMonth(_swipeDistance < 0 ? 1 : -1);
              }
            },
            child: LayoutBuilder(
              builder: (BuildContext ctx, BoxConstraints constraints) {
                const double gap = 3;
                final double cellWidth = (constraints.maxWidth - gap * 6) / 7;
                final double cellHeight = cellWidth * 1.12;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: <Widget>[
                    for (int i = 0; i < leading; i++)
                      SizedBox(width: cellWidth, height: cellHeight),
                    for (int day = 1; day <= days; day++)
                      SizedBox(
                        width: cellWidth,
                        height: cellHeight,
                        child: _DayCell(
                          day: day,
                          isToday:
                              today.year == month.year &&
                              today.month == month.month &&
                              today.day == day,
                          entries:
                              byDay[WatchEntry.dateKey(
                                DateTime(month.year, month.month, day),
                              )] ??
                              const <WatchEntry>[],
                          byItem: byItem,
                          onTap: () =>
                              _openDay(DateTime(month.year, month.month, day)),
                          onLongPress:
                              DateTime(
                                month.year,
                                month.month,
                                day,
                              ).isAfter(today)
                              ? null
                              : () => _backfill(
                                  context,
                                  DateTime(month.year, month.month, day),
                                ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              _legendDot(AppColors.movieAccent, '电影'),
              const SizedBox(width: 12),
              _legendDot(AppColors.tvShowAccent, '剧集'),
              const Spacer(),
              Text(
                '重复观看算 2 次、1 部',
                style: TextStyle(fontSize: 10.5, color: AppColors.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _StatsBlock(month: month, monthEntries: entries),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      children: <Widget>[
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Future<void> _backfill(BuildContext context, DateTime day) async {
    if (isFutureDiaryDate(day)) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => DiarySearchScreen(initialDate: day),
      ),
    );
  }

  Future<void> _openDay(DateTime day) async {
    final List<WatchEntry> entries = await ref
        .read(diaryRepositoryProvider)
        .viewingsBetween(day, day);
    if (!mounted) return;

    final List<DiaryFilm> films =
        ref.read(diaryFilmsProvider).valueOrNull ?? const <DiaryFilm>[];
    final Map<int, DiaryFilm> byItem = <int, DiaryFilm>{
      for (final DiaryFilm film in films) film.itemId: film,
    };

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) => _DaySheet(
        day: day,
        entries: entries,
        byItem: byItem,
        onBackfill: isFutureDiaryDate(day)
            ? null
            : () {
                Navigator.of(ctx).pop();
                _backfill(context, day);
              },
      ),
    );
  }
}

class _MonthPicker extends StatefulWidget {
  const _MonthPicker({required this.month});

  final DateTime month;

  @override
  State<_MonthPicker> createState() => _MonthPickerState();
}

class _MonthPickerState extends State<_MonthPicker> {
  late final FixedExtentScrollController _years = FixedExtentScrollController(
    initialItem: widget.month.year - CalendarMonthNotifier.firstYear,
  );
  late final FixedExtentScrollController _months = FixedExtentScrollController(
    initialItem: widget.month.month - 1,
  );

  @override
  void dispose() {
    _years.dispose();
    _months.dispose();
    super.dispose();
  }

  void _confirm() {
    Navigator.of(context).pop(
      DateTime(
        CalendarMonthNotifier.firstYear + _years.selectedItem,
        _months.selectedItem + 1,
      ),
    );
  }

  Widget _wheel(
    FixedExtentScrollController controller,
    int count,
    int start,
    String unit,
  ) {
    return Expanded(
      child: CupertinoPicker.builder(
        scrollController: controller,
        itemExtent: 44,
        childCount: count,
        onSelectedItemChanged: null,
        itemBuilder: (BuildContext context, int index) => Center(
          child: Text(
            '${start + index} $unit',
            style: TextStyle(fontSize: 17, color: AppColors.textPrimary),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text('选择年月'),
            Flexible(
              child: SizedBox(
                height: 188,
                child: Row(
                  children: <Widget>[
                    _wheel(
                      _years,
                      CalendarMonthNotifier.lastYear -
                          CalendarMonthNotifier.firstYear +
                          1,
                      CalendarMonthNotifier.firstYear,
                      '年',
                    ),
                    const SizedBox(width: 12),
                    _wheel(_months, 12, 1, '月'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _confirm, child: const Text('确定')),
          ],
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.isToday,
    required this.entries,
    required this.byItem,
    required this.onTap,
    required this.onLongPress,
  });

  final int day;
  final bool isToday;
  final List<WatchEntry> entries;
  final Map<int, DiaryFilm> byItem;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final List<DiaryFilm> films = <DiaryFilm>[
      for (final WatchEntry entry in entries.take(3))
        if (byItem[entry.itemId] != null) byItem[entry.itemId]!,
    ];

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isToday ? AppColors.brand : AppColors.surfaceBorder,
            width: isToday ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (films.isEmpty)
              const SizedBox.shrink()
            else if (films.length == 1)
              DiaryPoster(
                title: films.first.title,
                imageType: films.first.item.imageType,
                imageId: films.first.item.coverImageId,
                url: films.first.posterUrl,
                initialSize: 12,
                child: const _CellScrim(),
              )
            else
              Row(
                children: <Widget>[
                  for (final DiaryFilm film in films)
                    Expanded(
                      child: DiaryPoster(
                        title: film.title,
                        imageType: film.item.imageType,
                        imageId: film.item.coverImageId,
                        url: film.posterUrl,
                        initialSize: 10,
                        child: const _CellScrim(),
                      ),
                    ),
                ],
              ),
            Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 3, 0, 0),
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: films.isEmpty
                        ? AppColors.textSecondary
                        : Colors.white,
                    shadows: films.isEmpty
                        ? null
                        : const <Shadow>[
                            Shadow(color: Colors.black54, blurRadius: 3),
                          ],
                  ),
                ),
              ),
            ),
            if (entries.length > 1)
              Align(
                alignment: Alignment.bottomRight,
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.62),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      '×${entries.length}',
                      style: const TextStyle(
                        fontSize: 9,
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Slight dark wash so the day number stays readable on pale art.
class _CellScrim extends StatelessWidget {
  const _CellScrim();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Colors.black.withValues(alpha: 0.28),
            Colors.black.withValues(alpha: 0.06),
          ],
        ),
      ),
    );
  }
}

class _DaySheet extends StatelessWidget {
  const _DaySheet({
    required this.day,
    required this.entries,
    required this.byItem,
    required this.onBackfill,
  });

  final DateTime day;
  final List<WatchEntry> entries;
  final Map<int, DiaryFilm> byItem;
  final VoidCallback? onBackfill;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Text(
                  formatDayTitle(day),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${entries.length} 次观看',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (entries.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  '这天还没有记录。',
                  style:
                      TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                ),
              )
            else
              for (final WatchEntry entry in entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SizedBox(
                        width: 38,
                        height: 54,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: DiaryPoster(
                            title: byItem[entry.itemId]?.title ?? '',
                            imageType: byItem[entry.itemId]?.item.imageType,
                            imageId: byItem[entry.itemId]?.item.coverImageId,
                            url: byItem[entry.itemId]?.posterUrl,
                            initialSize: 15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              byItem[entry.itemId]?.title ?? '（已删除）',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              <String>[
                                byItem[entry.itemId]?.isTv ?? false
                                    ? '剧集'
                                    : '电影',
                                entry.rating == null
                                    ? '没打分'
                                    : '我打了 ${formatScore(entry.rating)}',
                              ].join(' · '),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (entry.note != null &&
                                entry.note!.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 5),
                              Container(
                                padding: const EdgeInsets.fromLTRB(
                                    8, 5, 8, 6),
                                decoration: BoxDecoration(
                                  border: Border(
                                    left: BorderSide(
                                      color: AppColors.brand,
                                      width: 2,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  entry.note!,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.55,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                if (onBackfill != null) ...<Widget>[
                  OutlinedButton(
                    onPressed: onBackfill,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      side: BorderSide(color: AppColors.surfaceBorder),
                      foregroundColor: AppColors.textPrimary,
                    ),
                    child: const Text('补录这一天',
                        style: TextStyle(fontSize: 12.5)),
                  ),
                  const SizedBox(width: 8),
                ],
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    backgroundColor: AppColors.brand,
                    foregroundColor: AppColors.onBrand,
                  ),
                  child: const Text('关闭', style: TextStyle(fontSize: 12.5)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsBlock extends ConsumerWidget {
  const _StatsBlock({required this.month, required this.monthEntries});

  final DateTime month;
  final List<WatchEntry> monthEntries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<WatchEntry>> yearAsync =
        ref.watch(yearEntriesProvider(month.year));
    final List<WatchEntry> yearEntries =
        yearAsync.valueOrNull ?? const <WatchEntry>[];

    final int monthTitles = monthEntries
        .map((WatchEntry e) => e.itemId)
        .toSet()
        .length;
    final int yearTitles =
        yearEntries.map((WatchEntry e) => e.itemId).toSet().length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _statColumn(
              '本月',
              monthEntries.length,
              monthTitles,
            ),
          ),
          Container(
            width: 1,
            height: 30,
            color: AppColors.surfaceBorder,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 14),
              child: _statColumn('今年', yearEntries.length, yearTitles),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statColumn(String label, int viewings, int titles) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(fontSize: 10.5, color: AppColors.textTertiary),
        ),
        const SizedBox(height: 3),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Text(
              '$viewings',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.brand,
              ),
            ),
            Text(
              ' 次 · ',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            Text(
              '$titles',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              ' 部',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
      ],
    );
  }
}
