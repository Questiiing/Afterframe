import 'dart:async';

import 'package:core/models/image_type.dart';
import 'package:core/models/media_type.dart';
import 'package:core/models/movie.dart';
import 'package:core/models/title_rating.dart';
import 'package:core/models/tv_show.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/tmdb_api.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/cached_image.dart';
import '../data/diary_rating_service.dart';
import '../models/diary_film.dart';
import '../providers/diary_providers.dart';
import '../widgets/record_sheet.dart';

/// One row of the result list — a movie or a show, flattened.
class _SearchHit {
  const _SearchHit({
    required this.title,
    required this.year,
    required this.isTv,
    required this.posterUrl,
    this.movie,
    this.tvShow,
    this.watchCount = 0,
  });

  final String title;
  final int? year;
  final bool isTv;
  final String? posterUrl;
  final Movie? movie;
  final TvShow? tvShow;
  final int watchCount;
}

/// 添加一部看过的 — TMDB search first, manual card when nothing matches.
class DiarySearchScreen extends ConsumerStatefulWidget {
  const DiarySearchScreen({super.key, this.initialDate});

  /// Set when the calendar hands over a day to backfill.
  final DateTime? initialDate;

  @override
  ConsumerState<DiarySearchScreen> createState() => _DiarySearchScreenState();
}

class _DiarySearchScreenState extends ConsumerState<DiarySearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;

  List<_SearchHit> _hits = const <_SearchHit>[];
  bool _loading = false;
  String? _error;
  String _query = '';
  int _requestId = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final String query = value.trim();
    if (query.isEmpty) {
      setState(() {
        _hits = const <_SearchHit>[];
        _query = '';
        _error = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 420), () => _search(query));
  }

  Future<void> _search(String query) async {
    final int id = ++_requestId;
    setState(() {
      _loading = true;
      _query = query;
      _error = null;
    });

    try {
      final TmdbApi api = ref.read(tmdbApiProvider);
      final List<Movie> movies = await api.searchMovies(query);
      final List<TvShow> shows = await api.searchTvShows(query);
      if (!mounted || id != _requestId) return;

      final Map<int, DiaryFilm> known = <int, DiaryFilm>{
        for (final DiaryFilm film
            in ref.read(watchedFilmsProvider) ) film.itemId: film,
      };

      setState(() {
        _hits = <_SearchHit>[
          for (final Movie movie in movies)
            _SearchHit(
              title: movie.title,
              year: movie.releaseYear,
              isTv: false,
              posterUrl: movie.posterUrl,
              movie: movie,
              watchCount: _countFor(known, MediaType.movie, movie.tmdbId),
            ),
          for (final TvShow show in shows)
            _SearchHit(
              title: show.title,
              year: show.firstAirYear,
              isTv: true,
              posterUrl: show.posterUrl,
              tvShow: show,
              watchCount: _countFor(known, MediaType.tvShow, show.tmdbId),
            ),
        ];
        _loading = false;
      });
    } catch (error) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _loading = false;
        _error = '搜索失败，检查网络后再试。';
      });
    }
  }

  /// Already in the diary? Show how many times — the row says 已看过 N 次.
  int _countFor(Map<int, DiaryFilm> known, MediaType type, int externalId) {
    for (final DiaryFilm film in known.values) {
      if (film.item.mediaType != type) continue;
      final int? id = film.item.movie?.tmdbId ?? film.item.tvShow?.tmdbId;
      if (id == externalId) return film.watchCount;
    }
    return 0;
  }

  Future<void> _pick(_SearchHit hit) async {
    final WatchRecord? record = await showRecordSheet(
      context,
      title: '记一次观看',
      subtitle: hit.year == null
          ? hit.title
          : '${hit.title} · ${hit.year} · ${hit.isTv ? '剧集' : '电影'}',
      initialDate: widget.initialDate ?? DateTime.now(),
    );
    if (record == null || !mounted) return;

    final DiaryFilmsNotifier notifier = ref.read(diaryFilmsProvider.notifier);
    int itemId;
    if (hit.isTv) {
      itemId = await notifier.addTvShow(
        hit.tvShow!,
        watchedOn: record.date,
        rating: record.rating,
        note: record.note,
      );
    } else {
      itemId = await notifier.addMovie(
        hit.movie!,
        watchedOn: record.date,
        rating: record.rating,
        note: record.note,
      );
    }

    unawaited(_fetchRatings(itemId, hit));
    if (mounted) Navigator.of(context).pop();
  }

  /// 加入想看：建卡但不写观看记录，所以不进日历、不进统计。
  Future<void> _addToWishlist(_SearchHit hit) async {
    final DiaryFilmsNotifier notifier = ref.read(diaryFilmsProvider.notifier);
    final int itemId = hit.isTv
        ? await notifier.addTvShow(hit.tvShow!)
        : await notifier.addMovie(hit.movie!);
    unawaited(_fetchRatings(itemId, hit));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('已加入想看：${hit.title}')),
    );
    Navigator.of(context).pop();
  }

  /// 豆瓣 / IMDb in the background — the card fills in when it lands.
  Future<void> _fetchRatings(int itemId, _SearchHit hit) async {
    try {
      final (TitleRating rating, String? _) =
          await ref.read(diaryRatingServiceProvider).fetch(
                itemId: itemId,
                title: hit.title,
                year: hit.year,
              );
      if (!rating.isEmpty) {
        await ref.read(diaryFilmsProvider.notifier).saveRating(rating);
      }
    } catch (_) {
      // Offline or upstream down — the title is already saved.
    }
  }

  Future<void> _manual() async {
    final TextEditingController titleController = TextEditingController();
    final bool? isTv = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('手动创建卡片'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              controller: titleController,
              autofocus: true,
              decoration: const InputDecoration(hintText: '片名'),
            ),
            const SizedBox(height: 10),
            Text(
              '只填片名和日期就能先记上，海报和评分以后再补。',
              style: TextStyle(fontSize: 11.5, color: AppColors.textTertiary),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('电影'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('剧集'),
          ),
        ],
      ),
    );
    if (isTv == null || !mounted) return;

    final String title = titleController.text.trim();
    titleController.dispose();
    if (title.isEmpty) return;

    final WatchRecord? record = await showRecordSheet(
      context,
      title: '记一次观看',
      subtitle: title,
      initialDate: widget.initialDate ?? DateTime.now(),
    );
    if (record == null || !mounted) return;

    await ref.read(diaryFilmsProvider.notifier).addManualFilm(
          title: title,
          mediaType: isTv ? MediaType.tvShow : MediaType.movie,
          watchedOn: record.date,
          rating: record.rating,
          note: record.note,
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          '添加一部看过的',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
            child: TextField(
              controller: _controller,
              autofocus: true,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: '片名，中文或原名都行',
                isDense: true,
                filled: true,
                fillColor: AppColors.surface,
                prefixIcon: Icon(Icons.search,
                    size: 18, color: AppColors.textTertiary),
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
            child: Row(
              children: <Widget>[
                Text(
                  '数据源：TMDB（中文）· 评分：豆瓣 + IMDb 自动补全',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: _buildResults()),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
              child: InkWell(
                onTap: _manual,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 11),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.surfaceBorder),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.add_circle_outline,
                          size: 17, color: AppColors.brand),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '搜不到？手动创建卡片',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '只填片名和日期就能先记上，海报和评分以后再补。',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResults() {
    if (_error != null) {
      return Center(
        child: Text(
          _error!,
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
      );
    }
    if (_hits.isEmpty) {
      return Center(
        child: Text(
          _query.isEmpty ? '输入片名开始搜索' : '没有匹配的结果',
          style: TextStyle(fontSize: 12.5, color: AppColors.textTertiary),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      itemCount: _hits.length,
      separatorBuilder: (BuildContext ctx, int i) => const SizedBox(
        height: 8,
      ),
      itemBuilder: (BuildContext ctx, int index) {
        final _SearchHit hit = _hits[index];
        return InkWell(
          onTap: () => _pick(hit),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 44,
                  height: 64,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: CachedImage(
                      imageType: hit.isTv
                          ? ImageType.tvShowPoster
                          : ImageType.moviePoster,
                      imageId: hit.posterUrl ?? hit.title,
                      remoteUrl: hit.posterUrl ?? '',
                      fit: BoxFit.cover,
                      memCacheWidth: 120,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        hit.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _hitMeta(hit),
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (hit.watchCount == 0)
                  IconButton(
                    tooltip: '加入想看',
                    onPressed: () => _addToWishlist(hit),
                    icon: Icon(
                      Icons.bookmark_add_outlined,
                      size: 18,
                      color: AppColors.textTertiary,
                    ),
                  )
                else
                  Icon(Icons.add, size: 18, color: AppColors.textTertiary),
              ],
            ),
          ),
        );
      },
    );
  }

  String _hitMeta(_SearchHit hit) {
    final List<String> parts = <String>[];
    if (hit.year != null) parts.add('${hit.year}');
    parts.add(hit.isTv ? '剧集' : '电影');
    final int? runtime = hit.movie?.runtime;
    if (runtime != null && runtime > 0) parts.add('$runtime 分钟');
    if (hit.watchCount > 0) {
      parts.add('已看过 ${hit.watchCount} 次');
    } else {
      parts.add('未看过');
    }
    return parts.join(' · ');
  }
}
