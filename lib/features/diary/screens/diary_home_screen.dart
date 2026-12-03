import 'package:core/models/media_type.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/tmdb_api.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../models/diary_film.dart';
import '../models/diary_genres.dart';
import '../providers/diary_providers.dart';
import '../widgets/diary_card.dart';
import '../widgets/diary_genre_sheet.dart';
import 'diary_detail_screen.dart';
import 'diary_search_screen.dart';
import 'diary_wishlist_screen.dart';

enum _SearchScope {
  all('全部'),
  title('片名'),
  director('导演'),
  cast('主演');

  const _SearchScope(this.label);

  final String label;
}

typedef _Person = ({String name, _SearchScope role});

/// Two columns, ten cards a page — the whole diary at a glance.
class DiaryHomeScreen extends ConsumerStatefulWidget {
  const DiaryHomeScreen({super.key});

  @override
  ConsumerState<DiaryHomeScreen> createState() => _DiaryHomeScreenState();
}

class _DiaryHomeScreenState extends ConsumerState<DiaryHomeScreen> {
  static const int _perPage = 10;

  int _page = 0;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  _SearchScope _scope = _SearchScope.all;
  _Person? _person;
  DiaryGenreFilter _genres = emptyDiaryGenreFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openAdd() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => const DiarySearchScreen(),
      ),
    );
  }

  void _search(String value) {
    setState(() {
      _query = value.trim().toLowerCase();
      if (_query.isEmpty) _scope = _SearchScope.all;
      _person = null;
      _page = 0;
    });
  }

  Future<void> _filterGenres() async {
    FocusScope.of(context).unfocus();
    final DiaryGenreFilter? result = await showDiaryGenreFilter(
      context,
      _genres,
    );
    if (result == null || !mounted) return;
    setState(() {
      _genres = result;
      _page = 0;
    });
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
    ref.listen<MediaType?>(diaryTypeFilterProvider, (
      MediaType? previous,
      MediaType? next,
    ) {
      if (previous != next && _page != 0) setState(() => _page = 0);
    });
    ref.listen<DiarySort>(diarySortProvider,
        (DiarySort? previous, DiarySort next) {
      if (previous != next && _page != 0) setState(() => _page = 0);
    });

    final AsyncValue<List<DiaryFilm>> async = ref.watch(diaryFilmsProvider);
    final MediaType? filter = ref.watch(diaryTypeFilterProvider);
    final DiarySort sort = ref.watch(diarySortProvider);
    final List<DiaryFilm> all = async.valueOrNull ?? const <DiaryFilm>[];
    final List<DiaryFilm> watched = all
        .where((DiaryFilm f) => f.watchCount > 0)
        .toList();
    final Map<_Person, Set<int>> people =
        _query.isEmpty || _scope == _SearchScope.title
        ? <_Person, Set<int>>{}
        : _findPeople(
            watched,
            ref.watch(diaryCachedCreditsProvider).valueOrNull ??
                const <DiaryCreditsKey, TmdbCredits>{},
          );
    final Set<int> personResults = <int>{
      if (_person != null)
        ...?people[_person]
      else
        for (final Set<int> ids in people.values) ...ids,
    };
    final List<DiaryFilm> shown = sortDiaryFilms(
      watched
          .where((DiaryFilm f) => filter == null || f.item.mediaType == filter)
          .where(_matchesGenres)
          .where(
            (DiaryFilm film) =>
                _query.isEmpty ||
                personResults.contains(film.itemId) ||
                (_person == null &&
                    (_scope == _SearchScope.title ||
                        _scope == _SearchScope.all) &&
                    <String?>[
                      film.title,
                      film.ratingSearchTitle,
                      film.item.movie?.originalTitle,
                      film.item.tvShow?.originalTitle,
                    ].any(
                      (String? title) =>
                          title?.toLowerCase().contains(_query) ?? false,
                    )),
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
                    onTap: _openAdd,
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
            child: TextField(
              controller: _searchController,
              onChanged: _search,
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: '搜索片名、导演、主演',
                isDense: true,
                filled: true,
                fillColor: AppColors.surface,
                prefixIcon: const Icon(Icons.search, size: 18),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: '清空搜索',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          _search('');
                        },
                      ),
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
          ),
          if (_query.isNotEmpty) _searchOptions(people),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  _typeChip('全部', null, filter),
                  _typeChip('电影', MediaType.movie, filter),
                  _typeChip('剧集', MediaType.tvShow, filter),
                  TextButton(
                    onPressed: _filterGenres,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(0, 40),
                      foregroundColor: _genres.selected.isEmpty
                          ? AppColors.textSecondary
                          : AppColors.brand,
                    ),
                    child: Text(
                      _genres.selected.isEmpty
                          ? '筛选'
                          : '筛选 ${_genres.selected.length}',
                    ),
                  ),
                  PopupMenuButton<DiarySort>(
                    tooltip: '排序 · ${sort.label}',
                    icon: Icon(
                      Icons.sort,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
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
                  ),
                ],
              ),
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
                  return watched.isEmpty
                      ? _EmptyState(onAdd: _openAdd)
                      : Center(
                          child: Text(
                            '没有符合条件的观影记录',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        );
                }
                return LayoutBuilder(
                  builder: (BuildContext ctx, BoxConstraints constraints) {
                    final double cellWidth =
                        (constraints.maxWidth - 14 * 2 - 14) / 2;
                    final double detailsHeight =
                        44 + MediaQuery.textScalerOf(ctx).scale(46);
                    return GridView.builder(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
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

  bool _matchesGenres(DiaryFilm film) {
    if (_genres.selected.isEmpty) return true;
    final DiaryGenres genres = film.genres;
    return _genres.matchAll
        ? _genres.selected.every(genres.contains)
        : _genres.selected.any(genres.contains);
  }

  Map<_Person, Set<int>> _findPeople(
    List<DiaryFilm> films,
    Map<DiaryCreditsKey, TmdbCredits> credits,
  ) {
    final Map<_Person, Set<int>> people = <_Person, Set<int>>{};
    for (final DiaryFilm film in films) {
      final int? id = film.tmdbId;
      final TmdbCredits? cached = id == null
          ? null
          : credits[(tmdbId: id, isTv: film.isTv)];
      void add(_SearchScope role, Iterable<String> names) {
        if (_scope != _SearchScope.all && _scope != role) return;
        for (final String raw in names) {
          final String name = raw.trim();
          if (name.toLowerCase().contains(_query)) {
            people
                .putIfAbsent((name: name, role: role), () => <int>{})
                .add(film.itemId);
          }
        }
      }

      add(_SearchScope.director, <String>{
        ...?cached?.directors,
        ...?film.item.movie?.directors,
      });
      add(_SearchScope.cast, cached?.cast ?? const <String>[]);
    }
    return people;
  }

  Widget _searchOptions(Map<_Person, Set<int>> people) => Column(
    children: <Widget>[
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: <Widget>[
            for (final _SearchScope scope in _SearchScope.values)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(scope == _SearchScope.all ? '全部字段' : scope.label),
                  selected: _scope == scope,
                  onSelected: (_) => setState(() {
                    _scope = scope;
                    _person = null;
                    _page = 0;
                  }),
                ),
              ),
          ],
        ),
      ),
      if (people.isNotEmpty)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: <Widget>[
              for (final MapEntry<_Person, Set<int>> match in people.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      '${match.key.name} · ${match.key.role.label} · 已看 ${match.value.length} 部',
                    ),
                    selected: _person == match.key,
                    onSelected: (bool selected) {
                      FocusScope.of(context).unfocus();
                      setState(() {
                        _person = selected ? match.key : null;
                        _page = 0;
                      });
                    },
                  ),
                ),
            ],
          ),
        ),
    ],
  );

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
