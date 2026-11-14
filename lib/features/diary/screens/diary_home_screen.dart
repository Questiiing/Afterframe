import 'package:core/models/media_type.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../models/diary_film.dart';
import '../providers/diary_providers.dart';
import '../widgets/diary_card.dart';
import 'diary_detail_screen.dart';
import 'diary_search_screen.dart';
import 'diary_wishlist_screen.dart';

/// Two columns, ten cards a page — the whole diary at a glance.
class DiaryHomeScreen extends ConsumerStatefulWidget {
  const DiaryHomeScreen({super.key});

  @override
  ConsumerState<DiaryHomeScreen> createState() => _DiaryHomeScreenState();
}

class _DiaryHomeScreenState extends ConsumerState<DiaryHomeScreen> {
  static const int _perPage = 10;

  int _page = 0;

  void _openSearch() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => const DiarySearchScreen(),
      ),
    );
  }

  void _openWishlist() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => const DiaryWishlistScreen(),
      ),
    );
  }

  Future<void> _openDetail(DiaryFilm film) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => DiaryDetailScreen(itemId: film.itemId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<MediaType?>(diaryTypeFilterProvider,
        (MediaType? previous, MediaType? next) {
      if ((previous ?? next) != next && _page != 0) setState(() => _page = 0);
    });
    ref.listen<DiarySort>(diarySortProvider,
        (DiarySort? previous, DiarySort next) {
      if (previous != next && _page != 0) setState(() => _page = 0);
    });

    final AsyncValue<List<DiaryFilm>> async = ref.watch(diaryFilmsProvider);
    final MediaType? filter = ref.watch(diaryTypeFilterProvider);
    final DiarySort sort = ref.watch(diarySortProvider);
    final List<DiaryFilm> all = async.valueOrNull ?? const <DiaryFilm>[];
    final List<DiaryFilm> watched =
        all.where((DiaryFilm f) => f.watchCount > 0).toList();
    final List<DiaryFilm> shown = sortDiaryFilms(
      watched
          .where(
            (DiaryFilm f) => filter == null || f.item.mediaType == filter,
          )
          .toList(),
      sort,
    );
    final int viewings = watched.fold<int>(
      0,
      (int sum, DiaryFilm f) => sum + f.watchCount,
    );

    final int pages = shown.isEmpty ? 1 : ((shown.length - 1) ~/ _perPage) + 1;
    final int page = _page.clamp(0, pages - 1);
    final int start = page * _perPage;
    final List<DiaryFilm> slice = shown.skip(start).take(_perPage).toList();

    return SafeArea(
      bottom: false,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '观影记录',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '共 ${watched.length} 部 · $viewings 次观看',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _openWishlist,
                  tooltip: '想看的清单',
                  icon: Icon(
                    Icons.bookmark_border,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 2),
                Material(
                  color: AppColors.brand,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _openSearch,
                    child: SizedBox(
                      width: 34,
                      height: 34,
                      child: Icon(Icons.add, color: AppColors.onBrand, size: 20),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
            child: InkWell(
              onTap: _openSearch,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.surfaceBorder),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.search,
                      size: 17,
                      color: AppColors.textTertiary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '搜索电影 / 剧集',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
            child: Row(
              children: <Widget>[
                _typeChip('全部', null, filter),
                const SizedBox(width: 8),
                _typeChip('电影', MediaType.movie, filter),
                const SizedBox(width: 8),
                _typeChip('剧集', MediaType.tvShow, filter),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: PopupMenuButton<DiarySort>(
                      tooltip: '排序',
                      initialValue: sort,
                      onSelected: (DiarySort value) =>
                          ref.read(diarySortProvider.notifier).set(value),
                      itemBuilder: (BuildContext ctx) =>
                          <PopupMenuEntry<DiarySort>>[
                            for (final DiarySort value in DiarySort.values)
                              PopupMenuItem<DiarySort>(
                                value: value,
                                child: Text(
                                  value.label,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                          ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                '排序：${sort.label}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.expand_more,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (Object error, StackTrace stack) => _ErrorState(
                onRetry: () => ref.read(diaryFilmsProvider.notifier).reload(),
              ),
              data: (List<DiaryFilm> _) {
                if (shown.isEmpty) {
                  return _EmptyState(onAdd: _openSearch);
                }
                return LayoutBuilder(
                  builder: (BuildContext ctx, BoxConstraints constraints) {
                    final double cellWidth =
                        (constraints.maxWidth - 14 * 2 - 14) / 2;
                    final double detailsHeight =
                        44 + MediaQuery.textScalerOf(ctx).scale(46);
                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                        mainAxisExtent: cellWidth * 1.5 + detailsHeight,
                      ),
                      itemCount: slice.length,
                      itemBuilder: (BuildContext ctx, int index) {
                        final DiaryFilm film = slice[index];
                        return DiaryCard(
                          film: film,
                          onTap: () => _openDetail(film),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
          if (shown.length > _perPage)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  _pagerButton(
                    '上一页',
                    page > 0 ? () => setState(() => _page = page - 1) : null,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Text(
                      '${page + 1} / $pages',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  _pagerButton(
                    '下一页',
                    page < pages - 1
                        ? () => setState(() => _page = page + 1)
                        : null,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _pagerButton(String label, VoidCallback? onTap) {
    final bool enabled = onTap != null;
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 11),
        side: BorderSide(color: AppColors.surfaceBorder),
        foregroundColor:
            enabled ? AppColors.textPrimary : AppColors.textTertiary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
        ),
      ),
      child: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }

  Widget _typeChip(String label, MediaType? type, MediaType? current) {
    final bool active = (type == null && current == null) || type == current;
    return GestureDetector(
      onTap: () => ref.read(diaryTypeFilterProvider.notifier).set(type),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: active
              ? AppColors.brand.withValues(alpha: 0.12)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? AppColors.brand : AppColors.surfaceBorder,
          ),
        ),
        child: Text(
          label,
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

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.movie_outlined,
              size: 44,
              color: AppColors.textTertiary,
            ),
            const SizedBox(height: 12),
            Text(
              '还没有记录',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '看完一部就记一条：日期、评分、短评。',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onAdd,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.brand,
                foregroundColor: AppColors.onBrand,
              ),
              child: const Text('添加第一部'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.error_outline, color: AppColors.error, size: 32),
          const SizedBox(height: 10),
          Text(
            '读取失败',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: onRetry, child: const Text('重试')),
        ],
      ),
    );
  }
}
