import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../models/diary_film.dart';
import '../providers/diary_settings.dart';
import '../utils/diary_format.dart';
import 'diary_poster.dart';

/// One cell of the home grid: poster plus the six fields that fit in two
/// columns — title+year, my score / 豆瓣 / IMDb, rewatch badge, last date.
class DiaryCard extends ConsumerWidget {
  const DiaryCard({
    required this.film,
    required this.onTap,
    super.key,
  });

  final DiaryFilm film;
  final VoidCallback onTap;

  static const Color _douban = Color(0xFF1F9D55);
  static const Color _imdb = Color(0xFFB08421);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateTime? last = film.lastWatchedOn;
    final bool showDouban = ref.watch(showDoubanScoresProvider);
    final bool showImdb = ref.watch(showImdbScoresProvider);
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.surfaceBorder),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AspectRatio(
                  aspectRatio: AppSpacing.posterAspectRatio,
                  child: DiaryPoster(
                    title: film.title,
                    imageType: film.item.imageType,
                    imageId: film.item.coverImageId,
                    url: film.posterUrl,
                    child: Stack(
                      children: <Widget>[
                        if (film.isTv)
                          const DiaryPosterBadge(text: '剧集'),
                        if (film.rewatchCount > 0)
                          DiaryPosterBadge(
                            text: '×${film.watchCount}',
                            alignment: Alignment.bottomRight,
                          ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              film.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (film.year != null) ...<Widget>[
                            const SizedBox(width: 6),
                            Text(
                              '${film.year}',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          _scorePill(film.myRating),
                          if (showDouban) ...<Widget>[
                            const SizedBox(width: 7),
                            Text(
                              '豆瓣 ${formatScore(film.doubanRating)}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: _douban,
                              ),
                            ),
                          ],
                          if (showImdb) ...<Widget>[
                            const Spacer(),
                            Text(
                              'IMDb ${formatScore(film.imdbRating)}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: _imdb,
                              ),
                            ),
                          ] else
                            const Spacer(),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          if (last != null)
                            Expanded(
                              child: Text(
                                '${formatMonthDay(last)} 看过',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.textTertiary,
                                ),
                              ),
                            )
                          else
                            const Spacer(),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// My score is the loudest number on the card — the whole point of the app.
  Widget _scorePill(double? score) {
    final bool rated = score != null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: rated
            ? AppColors.brand
            : AppColors.surfaceBorder.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        formatScore(score),
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: rated ? AppColors.onBrand : AppColors.textTertiary,
        ),
      ),
    );
  }
}
