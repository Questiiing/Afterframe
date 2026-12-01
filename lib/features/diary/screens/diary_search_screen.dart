import 'dart:async';

import 'package:core/models/image_type.dart';
import 'package:core/models/media_type.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/tmdb_api.dart';
import '../../../shared/theme/app_colors.dart';
import '../models/diary_film.dart';
import '../providers/diary_providers.dart';
import '../utils/diary_format.dart';
import '../widgets/diary_poster.dart';
import '../widgets/record_sheet.dart';

extension on MultiSearchResult {
  bool get isTv => mediaType == TmdbMediaType.tv;
  String get title => movie?.title ?? tvShow!.title;
  int get id => movie?.tmdbId ?? tvShow!.tmdbId;
  int? get year => movie?.releaseYear ?? tvShow?.firstAirYear;
  String? get posterUrl => movie?.posterUrl ?? tvShow?.posterUrl;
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

  List<MultiSearchResult> _hits = const <MultiSearchResult>[];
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

  void _startSearch(String value, {bool immediately = false}) {
    _debounce?.cancel();
    final int id = ++_requestId;
    final String query = value.trim();
    setState(() {
      _hits = const <MultiSearchResult>[];
      _query = query;
      _error = null;
      _loading = query.isNotEmpty;
    });
    if (query.isEmpty) return;
    if (immediately) {
      unawaited(_search(query, id));
      return;
    }
    _debounce = Timer(
      const Duration(milliseconds: 420),
      () => _search(query, id),
    );
  }

  Future<void> _search(String query, int id) async {
    try {
      final List<MultiSearchResult> hits = await ref
          .read(tmdbApiProvider)
          .multiSearch(query);
      if (!mounted || id != _requestId) return;
      setState(() {
        _hits = hits;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _loading = false;
        _error = _explain(error);
      });
    }
  }

  String _explain(Object error) {
    if (error is TmdbApiException) {
      if (error.message == 'API key not set') {
        return '请先到「设置 → TMDB Key」填写 Key。';
      }
      final int? code = error.statusCode;
      if (code == 401) return 'TMDB Key 无效，去「设置 → TMDB Key」换一个。';
      if (code == 429) return 'TMDB 限流了，过一会儿再搜。';
      if (code != null) return 'TMDB 返回错误 $code，稍后再试。';
      if (error.message == 'Connection timeout') return '连接 TMDB 超时，请重试。';
      if (error.message == 'No internet connection') {
        return '连不上 TMDB，请检查网络后重试。';
      }
    }
    return '搜索失败，请重试。';
  }

  String _draftId(String titleId) {
    final DateTime? day = widget.initialDate;
    return day == null ? titleId : 'day:${formatDiaryDate(day)}:$titleId';
  }

  Future<void> _pick(MultiSearchResult hit) async {
    final DiaryFilmsNotifier notifier = ref.read(diaryFilmsProvider.notifier);
    final bool saved = await showRecordSheet(
      context,
      draftId: _draftId('tmdb:${hit.mediaType.name}:${hit.id}'),
      title: '记一次观看',
      subtitle: hit.year == null
          ? hit.title
          : '${hit.title} · ${hit.year} · ${hit.isTv ? '剧集' : '电影'}',
      initialDate: widget.initialDate ?? DateTime.now(),
      onSave: (WatchRecord record) => hit.isTv
          ? notifier.addTvShow(
              hit.tvShow!,
              watchedOn: record.date,
              rating: record.rating,
              note: record.note,
            )
          : notifier.addMovie(
              hit.movie!,
              watchedOn: record.date,
              rating: record.rating,
              note: record.note,
            ),
    );
    if (saved && mounted) Navigator.of(context).pop();
  }

  /// 加入想看：建卡但不写观看记录，所以不进日历、不进统计。
  Future<void> _addToWishlist(MultiSearchResult hit) async {
    final DiaryFilmsNotifier notifier = ref.read(diaryFilmsProvider.notifier);
    if (hit.isTv) {
      await notifier.addTvShow(hit.tvShow!);
    } else {
      await notifier.addMovie(hit.movie!);
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _manual() async {
    String title = '';
    final bool? isTv = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('手动创建卡片'),
        actionsOverflowButtonSpacing: 8,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              onChanged: (String value) => title = value.trim(),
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
    if (isTv == null || title.isEmpty || !mounted) return;

    final DiaryFilmsNotifier notifier = ref.read(diaryFilmsProvider.notifier);
    final MediaType type = isTv ? MediaType.tvShow : MediaType.movie;
    final bool saved = await showRecordSheet(
      context,
      draftId: _draftId('manual:${type.name}:$title'),
      title: '记一次观看',
      subtitle: title,
      initialDate: widget.initialDate ?? DateTime.now(),
      onSave: (WatchRecord record) => notifier.addManualFilm(
        title: title,
        mediaType: type,
        watchedOn: record.date,
        rating: record.rating,
        note: record.note,
      ),
    );
    if (saved && mounted) Navigator.of(context).pop();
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
        actions: <Widget>[
          IconButton(
            tooltip: '手动创建卡片',
            icon: Icon(Icons.add, size: 22, color: AppColors.textPrimary),
            onPressed: _manual,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
            child: TextField(
              controller: _controller,
              autofocus: true,
              onChanged: _startSearch,
              onSubmitted: (String value) =>
                  _startSearch(value, immediately: true),
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: '片名，中文或原名都行',
                isDense: true,
                filled: true,
                fillColor: AppColors.surface,
                prefixIcon: Icon(
                  Icons.search,
                  size: 18,
                  color: AppColors.textTertiary,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: '刷新搜索',
                        icon: const Icon(Icons.refresh),
                        onPressed: _loading
                            ? null
                            : () => _startSearch(_query, immediately: true),
                      ),
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 13,
                  horizontal: 12,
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
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '数据源：TMDB（中文）· 评分：豆瓣 + IMDb 自动补全',
                style: TextStyle(fontSize: 10.5, color: AppColors.textTertiary),
              ),
            ),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: _buildResults()),
        ],
      ),
    );
  }

  Widget _buildResults() {
    if (_loading) return const SizedBox.shrink();
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              _error!,
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            TextButton.icon(
              onPressed: () => _startSearch(_query, immediately: true),
              icon: const Icon(Icons.refresh),
              label: const Text('重新搜索'),
            ),
          ],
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
    final Map<(bool, int?), int> counts = <(bool, int?), int>{
      for (final DiaryFilm film in ref.watch(watchedFilmsProvider))
        (film.isTv, film.tmdbId): film.watchCount,
    };
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      itemCount: _hits.length,
      separatorBuilder: (BuildContext ctx, int i) => const SizedBox(height: 8),
      itemBuilder: (BuildContext ctx, int index) {
        final MultiSearchResult hit = _hits[index];
        final int watchCount = counts[(hit.isTv, hit.id)] ?? 0;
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
                    child: DiaryPoster(
                      title: hit.title,
                      imageType: hit.isTv
                          ? ImageType.tvShowPoster
                          : ImageType.moviePoster,
                      url: hit.posterUrl,
                      initialSize: 16,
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
                        _hitMeta(hit, watchCount),
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (watchCount == 0)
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

  String _hitMeta(MultiSearchResult hit, int watchCount) {
    final List<String> parts = <String>[];
    if (hit.year != null) parts.add('${hit.year}');
    parts.add(hit.isTv ? '剧集' : '电影');
    final int? runtime = hit.movie?.runtime;
    if (runtime != null && runtime > 0) parts.add('$runtime 分钟');
    if (watchCount > 0) {
      parts.add('已看过 $watchCount 次');
    } else {
      parts.add('未看过');
    }
    return parts.join(' · ');
  }
}
