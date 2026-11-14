import 'dart:typed_data';

import 'package:core/models/custom_media.dart';
import 'package:core/models/title_rating.dart';
import 'package:core/models/watch_entry.dart';
import 'package:core/utils/cover_image_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/image_cache_service.dart';
import '../../../shared/theme/app_colors.dart';
import '../../collections/widgets/custom_item/cover_image_picker.dart';
import '../data/diary_rating_service.dart';
import '../models/diary_film.dart';
import '../providers/diary_providers.dart';
import '../providers/diary_settings.dart';
import '../utils/diary_format.dart';
import '../widgets/diary_poster.dart';
import '../widgets/record_sheet.dart';

/// Everything about one title: poster, my newest score, the note I left, and
/// every time I watched it. 剧情简介 is deliberately absent.
class DiaryDetailScreen extends ConsumerStatefulWidget {
  const DiaryDetailScreen({super.key, required this.itemId});

  final int itemId;

  @override
  ConsumerState<DiaryDetailScreen> createState() => _DiaryDetailScreenState();
}

class _DiaryDetailScreenState extends ConsumerState<DiaryDetailScreen> {
  static const Color _douban = Color(0xFF1F9D55);
  static const Color _imdb = Color(0xFFB08421);

  bool _busy = false;

  DiaryFilmsNotifier get _notifier => ref.read(diaryFilmsProvider.notifier);

  Future<void> _logAgain(DiaryFilm film) async {
    final WatchRecord? record = await showRecordSheet(
      context,
      title: '记一次观看',
      subtitle: _subtitle(film),
      initialDate: DateTime.now(),
    );
    if (record == null || !mounted) return;
    await _notifier.logViewing(
      itemId: film.itemId,
      watchedOn: record.date,
      rating: record.rating,
      note: record.note,
    );
    await _fillExternalRatings(film);
  }

  Future<void> _editViewing(DiaryFilm film, WatchEntry entry) async {
    final WatchRecord? record = await showRecordSheet(
      context,
      title: '修改这次观看',
      subtitle: _subtitle(film),
      initialDate: entry.watchedOn,
      initialRating: entry.rating,
      initialNote: entry.note,
      startedUnscored: entry.rating == null,
      confirmLabel: '保存修改',
    );
    if (record == null || !mounted) return;
    await _notifier.updateViewing(
      entry.copyWith(
        watchedOn: WatchEntry.dayOnly(record.date),
        rating: record.rating,
        note: record.note,
        clearRating: record.rating == null,
      ),
    );
  }

  Future<void> _deleteViewing(WatchEntry entry) async {
    final bool confirmed = await _confirm(
      title: '删除这次记录？',
      message: '${formatDiaryDate(entry.watchedOn)} 的这次观看会一起删掉。',
      confirmLabel: '删除',
    );
    if (!confirmed || !mounted) return;
    await _notifier.deleteViewing(entry.id);
  }

  Future<void> _changeCover(DiaryFilm film) async {
    final CoverPickResult? picked = await pickCustomCoverImage(
      context,
      currentUrl: film.posterUrl ?? '',
    );
    if (picked == null || !mounted) return;

    final ImageCacheService cache = ref.read(imageCacheServiceProvider);
    final Uint8List? bytes = picked.bytes;
    if (bytes != null) {
      final String marker = CustomMedia.localCoverMarkerFor(
        DateTime.now().millisecondsSinceEpoch,
      );
      final bool saved = await cache.saveImageBytes(
        ImageType.coverOverride,
        overrideCoverImageId(marker),
        bytes,
      );
      if (!saved) return;
      await _notifier.setCover(film.itemId, marker);
      return;
    }

    final String? url = picked.url;
    if (url == null) return;
    await _notifier.setCover(film.itemId, url);
    await cache.downloadImage(
      type: ImageType.coverOverride,
      imageId: overrideCoverImageId(url),
      remoteUrl: url,
    );
  }

  Future<void> _rename(DiaryFilm film) async {
    final TextEditingController controller =
        TextEditingController(text: film.title);
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('改片名'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: '片名'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (name == null || !mounted) return;
    await _notifier.rename(film.itemId, name.isEmpty ? null : name);
  }

  Future<void> _deleteFilm(DiaryFilm film) async {
    final bool confirmed = await _confirm(
      title: '从记录里删掉这部？',
      message: '「${film.title}」和它的全部观看记录都会删除。',
      confirmLabel: '删除',
    );
    if (!confirmed || !mounted) return;
    await _notifier.deleteFilm(film.itemId);
    if (mounted) Navigator.of(context).pop();
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(title),
        content: Text(message, style: const TextStyle(fontSize: 13)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  /// 豆瓣 / IMDb scores are looked up lazily: the first viewing triggers it,
  /// later viewings only retry when nothing came back.
  Future<void> _fillExternalRatings(DiaryFilm film) async {
    if (!film.hasExternalRating) {
      await _refreshRatings(film);
    }
  }

  Future<void> _refreshRatings(DiaryFilm film) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final (TitleRating rating, String? _) =
          await ref.read(diaryRatingServiceProvider).fetch(
                itemId: film.itemId,
                title: film.title,
                year: film.year,
                doubanId: film.rating?.doubanId,
                imdbId: film.rating?.imdbId,
                tmdbId: film.item.movie?.tmdbId ??
                    film.item.tvShow?.tmdbId,
                isTv: film.isTv,
              );
      // 抓不到就静默：底部弹提示条太吵，分数那块自己显示“—”。
      if (!rating.isEmpty) {
        await _notifier.saveRating(rating);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _subtitle(DiaryFilm film) {
    final String kind = film.isTv ? '剧集' : '电影';
    final int? year = film.year;
    return year == null ? kind : '${film.title} · $year · $kind';
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<DiaryFilm?> filmAsync =
        ref.watch(diaryFilmProvider(widget.itemId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          '详情',
          style: TextStyle(fontSize: 16, color: AppColors.textPrimary),
        ),
        actions: <Widget>[
          filmAsync.valueOrNull == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: _ActionChip(
                    label: '再记一次',
                    onTap: () => _logAgain(filmAsync.value!),
                  ),
                ),
        ],
      ),
      body: filmAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object error, StackTrace stack) => Center(
          child: Text(
            '读取失败',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
        data: (DiaryFilm? film) {
          if (film == null) {
            return Center(
              child: Text(
                '这部已经不在了',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            );
          }
          return _buildBody(film);
        },
      ),
    );
  }

  Widget _buildBody(DiaryFilm film) {
    final AsyncValue<List<WatchEntry>> viewingsAsync =
        ref.watch(itemViewingsProvider(widget.itemId));
    final List<WatchEntry> viewings =
        viewingsAsync.valueOrNull ?? const <WatchEntry>[];
    final WatchEntry? latest = viewings.isEmpty ? null : viewings.first;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 132,
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: DiaryPoster(
                    title: film.title,
                    imageType: film.item.imageType,
                    imageId: film.item.coverImageId,
                    url: film.posterUrl,
                    initialSize: 34,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Material(
                        color: Colors.black.withValues(alpha: 0.6),
                        child: InkWell(
                          onTap: () => _changeCover(film),
                          child: const SizedBox(
                            height: 26,
                            child: Center(
                              child: Text(
                                '换海报',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    film.title,
                    style: TextStyle(
                      fontSize: 19,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _metaLine(film),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: <Widget>[
                      Text(
                        formatScore(film.myRating),
                        style: TextStyle(
                          fontSize: 34,
                          height: 1,
                          fontWeight: FontWeight.w700,
                          color: AppColors.brand,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '我的评分',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      if (ref.watch(showDoubanScoresProvider))
                        _InfoPill(
                          text: '豆瓣 ${formatScore(film.doubanRating)}',
                          color: _douban,
                        ),
                      if (ref.watch(showImdbScoresProvider))
                        _InfoPill(
                          text: 'IMDb ${formatScore(film.imdbRating)}',
                          color: _imdb,
                        ),
                      _InfoPill(
                        text: '看过 ${film.watchCount} 次',
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        if (latest != null && latest.note != null && latest.note!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '我的短评（最近一次 · ${formatDiaryDate(latest.watchedOn)}）',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 7),
                Container(
                  padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    border: Border(
                      left: BorderSide(color: AppColors.brand, width: 3),
                    ),
                  ),
                  child: Text(
                    latest.note!,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.65,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Text(
            '观影历史',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        if (viewings.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              '还没有观看记录，点右上角「再记一次」。',
              style: TextStyle(fontSize: 12, color: AppColors.textTertiary),
            ),
          )
        else
          for (int i = 0; i < viewings.length; i++)
            _HistoryRow(
              entry: viewings[i],
              ordinal: viewings.length - i,
              onEdit: () => _editViewing(film, viewings[i]),
              onDelete: () => _deleteViewing(viewings[i]),
            ),
        const SizedBox(height: 14),
        _FactsSection(
          film: film,
          cast: _cast(film),
          busy: _busy,
          onRefreshRatings: () => _refreshRatings(film),
        ),
        const SizedBox(height: 18),
        Row(
          children: <Widget>[
            TextButton.icon(
              onPressed: () => _rename(film),
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('改片名'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
              ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () => _deleteFilm(film),
              icon: const Icon(Icons.delete_outline, size: 16),
              label: const Text('删掉这部'),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
            ),
          ],
        ),
      ],
    );
  }

  /// TMDB cast for this title; empty for hand-made cards (no TMDB id).
  List<String> _cast(DiaryFilm film) {
    final int? tmdbId =
        film.item.movie?.tmdbId ?? film.item.tvShow?.tmdbId;
    if (tmdbId == null || tmdbId <= 0) return const <String>[];
    return ref
            .watch(diaryCastProvider((tmdbId: tmdbId, isTv: film.isTv)))
            .valueOrNull ??
        const <String>[];
  }

  String _metaLine(DiaryFilm film) {
    final List<String> parts = <String>[];
    final int? year = film.year;
    if (year != null) parts.add('$year');
    parts.add(film.isTv ? '剧集' : '电影');
    final int? runtime = film.item.movie?.runtime;
    if (runtime != null && runtime > 0) parts.add('$runtime 分钟');
    final String? genres = film.item.movie?.genresString ??
        film.item.tvShow?.genres?.take(2).join(' / ');
    if (genres != null && genres.isNotEmpty) parts.add(genres);
    return parts.join(' · ');
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.brand.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.brand,
          ),
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.entry,
    required this.ordinal,
    required this.onEdit,
    required this.onDelete,
  });

  final WatchEntry entry;
  final int ordinal;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(11, 9, 6, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                formatDiaryDate(entry.watchedOn),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '第 $ordinal 次',
                style: TextStyle(
                  fontSize: 10.5,
                  color: AppColors.textTertiary,
                ),
              ),
              const Spacer(),
              if (entry.rating != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: AppColors.brand,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    formatScore(entry.rating),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onBrand,
                    ),
                  ),
                ),
              IconButton(
                onPressed: onEdit,
                iconSize: 16,
                visualDensity: VisualDensity.compact,
                tooltip: '修改',
                icon: Icon(Icons.edit_outlined,
                    color: AppColors.textTertiary),
              ),
              IconButton(
                onPressed: onDelete,
                iconSize: 16,
                visualDensity: VisualDensity.compact,
                tooltip: '删除',
                icon: Icon(Icons.delete_outline,
                    color: AppColors.textTertiary),
              ),
            ],
          ),
          if (entry.note != null && entry.note!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4, right: 6),
              child: Text(
                entry.note!,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.6,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FactsSection extends StatelessWidget {
  const _FactsSection({
    required this.film,
    required this.cast,
    required this.busy,
    required this.onRefreshRatings,
  });

  final DiaryFilm film;
  final List<String> cast;
  final bool busy;
  final VoidCallback onRefreshRatings;

  @override
  Widget build(BuildContext context) {
    final List<Widget> rows = <Widget>[];
    void add(String label, String? value) {
      if (value == null || value.isEmpty) return;
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 62,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textTertiary,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ));
    }

    add('导演', film.item.movie?.directors?.join(' / '));
    add('主演', cast.isEmpty ? null : cast.join(' / '));
    add('类型',
        film.item.movie?.genresString ?? film.item.tvShow?.genres?.join(' / '));
    final int? runtime = film.item.movie?.runtime;
    if (runtime != null && runtime > 0) add('时长', '$runtime 分钟');
    add('豆瓣', formatScore(film.doubanRating));
    add('IMDb', formatScore(film.imdbRating));
    final DateTime? updated = film.rating?.updatedAt;
    if (updated != null) add('评分更新', formatDiaryDate(updated));

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                '影片资料',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              if (busy)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                TextButton(
                  onPressed: onRefreshRatings,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 28),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    foregroundColor: AppColors.brand,
                  ),
                  child: const Text('刷新评分',
                      style: TextStyle(fontSize: 11.5)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '还没有更多资料。',
                style:
                    TextStyle(fontSize: 11.5, color: AppColors.textTertiary),
              ),
            )
          else
            ...rows,
        ],
      ),
    );
  }
}
