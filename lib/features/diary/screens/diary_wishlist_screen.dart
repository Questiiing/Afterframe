import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/theme/app_colors.dart';
import '../models/diary_film.dart';
import '../providers/diary_providers.dart';
import '../utils/diary_format.dart';
import '../widgets/diary_poster.dart';
import '../widgets/record_sheet.dart';
import 'diary_detail_screen.dart';
import 'diary_search_screen.dart';

/// 想看的 — titles added but never watched. They stay out of the calendar and
/// the stats until the first viewing.
class DiaryWishlistScreen extends ConsumerWidget {
  const DiaryWishlistScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<DiaryFilm> films = ref.watch(wishlistProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(
          '想看的',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        actions: <Widget>[
          IconButton(
            tooltip: '添加',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext ctx) => const DiarySearchScreen(),
              ),
            ),
            icon: Icon(Icons.add, color: AppColors.textSecondary),
          ),
        ],
      ),
      body: films.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.bookmark_border,
                        size: 40, color: AppColors.textTertiary),
                    const SizedBox(height: 12),
                    Text(
                      '清单是空的',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '这里放还没看、想留着的片。看了一次之后它就进正片记录。',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.6,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
              itemCount: films.length,
              separatorBuilder: (BuildContext ctx, int i) =>
                  const SizedBox(height: 8),
              itemBuilder: (BuildContext ctx, int index) {
                final DiaryFilm film = films[index];
                return _WishRow(
                  film: film,
                  onOpen: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext ctx) =>
                          DiaryDetailScreen(itemId: film.itemId),
                    ),
                  ),
                  onWatch: () => _logViewing(context, ref, film),
                  onRemove: () =>
                      ref.read(diaryFilmsProvider.notifier).deleteFilm(film.itemId),
                );
              },
            ),
    );
  }

  Future<void> _logViewing(
    BuildContext context,
    WidgetRef ref,
    DiaryFilm film,
  ) async {
    final DiaryFilmsNotifier notifier = ref.read(diaryFilmsProvider.notifier);
    await showRecordSheet(
      context,
      draftId: film.newViewingDraftId,
      title: '记一次观看',
      subtitle: film.title,
      initialDate: DateTime.now(),
      onSave: (WatchRecord record) => notifier.logViewing(
        itemId: film.itemId,
        watchedOn: record.date,
        rating: record.rating,
        note: record.note,
      ),
    );
  }
}

class _WishRow extends StatelessWidget {
  const _WishRow({
    required this.film,
    required this.onOpen,
    required this.onWatch,
    required this.onRemove,
  });

  final DiaryFilm film;
  final VoidCallback onOpen;
  final VoidCallback onWatch;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.surfaceBorder),
        ),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 42,
              height: 60,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: DiaryPoster(
                  title: film.title,
                  imageType: film.item.imageType,
                  imageId: film.item.coverImageId,
                  url: film.posterUrl,
                  initialSize: 16,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    film.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    <String>[
                      if (film.year != null) '${film.year}',
                      film.isTv ? '剧集' : '电影',
                      '豆瓣 ${formatScore(film.doubanRating)}',
                      'IMDb ${formatScore(film.imdbRating)}',
                    ].join(' · '),
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: onWatch,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.brand,
                minimumSize: const Size(0, 30),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Text('看过了', style: TextStyle(fontSize: 11.5)),
            ),
            IconButton(
              onPressed: onRemove,
              iconSize: 16,
              visualDensity: VisualDensity.compact,
              tooltip: '移除',
              icon: Icon(Icons.close, color: AppColors.textTertiary),
            ),
          ],
        ),
      ),
    );
  }
}
