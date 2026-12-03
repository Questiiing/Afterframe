import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';
import '../models/diary_genres.dart';

typedef DiaryGenreFilter = ({Set<DiaryGenre> selected, bool matchAll});

const DiaryGenreFilter emptyDiaryGenreFilter = (
  selected: <DiaryGenre>{},
  matchAll: false,
);

Future<DiaryGenreFilter?> showDiaryGenreFilter(
  BuildContext context,
  DiaryGenreFilter current,
) {
  final Set<DiaryGenre> selected = current.selected.toSet();
  bool matchAll = current.matchAll;
  return _showSheet<DiaryGenreFilter>(context, (
    BuildContext ctx,
    StateSetter setState,
  ) {
    return _GenreSheet(
      title: '分类筛选',
      onReset: () => setState(() {
        selected.clear();
        matchAll = false;
      }),
      confirmLabel: '确认筛选',
      onConfirm: () =>
          Navigator.pop(ctx, (selected: selected, matchAll: matchAll)),
      children: <Widget>[
        const Text('影片类型'),
        _GenreChoices(
          selected: selected,
          onTap: (DiaryGenre genre) => setState(() {
            if (!selected.remove(genre)) selected.add(genre);
          }),
        ),
        const Divider(),
        const Text('匹配方式'),
        SegmentedButton<bool>(
          segments: const <ButtonSegment<bool>>[
            ButtonSegment<bool>(value: false, label: Text('满足任一标签')),
            ButtonSegment<bool>(value: true, label: Text('满足全部标签')),
          ],
          selected: <bool>{matchAll},
          onSelectionChanged: (Set<bool> values) =>
              setState(() => matchAll = values.single),
        ),
      ],
    );
  });
}

Future<DiaryGenres?> showDiaryGenreEditor(
  BuildContext context,
  DiaryGenres current,
) {
  final Set<DiaryGenre> primary = current.primary.toSet();
  final Set<DiaryGenre> secondary = current.secondary.toSet();
  bool editPrimary = true;
  return _showSheet<DiaryGenres>(context, (
    BuildContext ctx,
    StateSetter setState,
  ) {
    final Set<DiaryGenre> selected = editPrimary ? primary : secondary;
    final Set<DiaryGenre> other = editPrimary ? secondary : primary;
    return _GenreSheet(
      title: '编辑分类',
      onReset: () => setState(() {
        primary.clear();
        secondary.clear();
      }),
      resetLabel: '清空',
      confirmLabel: '保存分类',
      onConfirm: () => Navigator.pop(
        ctx,
        DiaryGenres(primary: primary, secondary: secondary),
      ),
      children: <Widget>[
        SegmentedButton<bool>(
          segments: <ButtonSegment<bool>>[
            ButtonSegment<bool>(
              value: true,
              label: Text('主要类型 ${primary.length}'),
            ),
            ButtonSegment<bool>(
              value: false,
              label: Text('次要类型 ${secondary.length}'),
            ),
          ],
          selected: <bool>{editPrimary},
          onSelectionChanged: (Set<bool> values) =>
              setState(() => editPrimary = values.single),
        ),
        _GenreChoices(
          selected: selected,
          onTap: (DiaryGenre genre) => setState(() {
            if (selected.remove(genre)) return;
            other.remove(genre);
            selected.add(genre);
          }),
        ),
      ],
    );
  });
}

Future<T?> _showSheet<T>(BuildContext context, StatefulWidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (_) => StatefulBuilder(builder: builder),
  );
}

class _GenreSheet extends StatelessWidget {
  const _GenreSheet({
    required this.title,
    required this.onReset,
    this.resetLabel = '重置',
    required this.confirmLabel,
    required this.onConfirm,
    required this.children,
  });

  final String title;
  final VoidCallback onReset;
  final String resetLabel;
  final String confirmLabel;
  final VoidCallback onConfirm;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton(onPressed: onReset, child: Text(resetLabel)),
            ],
          ),
          for (final Widget child in children)
            Padding(padding: const EdgeInsets.only(top: 10), child: child),
          const SizedBox(height: 16),
          FilledButton(onPressed: onConfirm, child: Text(confirmLabel)),
        ],
      ),
    ),
  );
}

class _GenreChoices extends StatelessWidget {
  const _GenreChoices({required this.selected, required this.onTap});

  final Set<DiaryGenre> selected;
  final ValueChanged<DiaryGenre> onTap;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: <Widget>[
      for (final DiaryGenre genre in DiaryGenre.values)
        Semantics(
          selected: selected.contains(genre),
          button: true,
          child: Material(
            color: selected.contains(genre)
                ? AppColors.brand
                : diarySecondaryGenreBackground,
            borderRadius: BorderRadius.circular(6),
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => onTap(genre),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Text(
                  genre.label,
                  style: TextStyle(
                    fontSize: 13,
                    color: selected.contains(genre)
                        ? AppColors.onBrand
                        : diarySecondaryGenreText,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

const Color diarySecondaryGenreBackground = Color(0xFFF3F4F6);
const Color diarySecondaryGenreText = Color(0xFF4B5563);

class DiaryGenreTag extends StatelessWidget {
  const DiaryGenreTag({super.key, required this.genre, required this.primary});

  final DiaryGenre genre;
  final bool primary;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${primary ? '主要' : '次要'}类型 ${genre.label}',
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: primary
            ? const Color(0xFF374151)
            : diarySecondaryGenreBackground,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        genre.label,
        style: TextStyle(
          fontSize: 12,
          color: primary ? Colors.white : diarySecondaryGenreText,
          fontWeight: primary ? FontWeight.w500 : FontWeight.w400,
        ),
      ),
    ),
  );
}
