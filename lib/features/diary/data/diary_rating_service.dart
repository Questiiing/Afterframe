import 'package:core/models/title_rating.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/ratings/external_rating_lookup.dart';
import '../../../core/api/ratings/external_ratings.dart';
import '../../../core/api/tmdb_api.dart';

final Provider<ExternalRatingLookup> externalRatingLookupProvider =
    Provider<ExternalRatingLookup>((Ref ref) => ExternalRatingLookup());

/// Turns the scraped 豆瓣 / IMDb numbers into the row we cache per title.
final Provider<DiaryRatingService> diaryRatingServiceProvider =
    Provider<DiaryRatingService>((Ref ref) {
  return DiaryRatingService(
    ref.watch(externalRatingLookupProvider),
    ref.watch(tmdbApiProvider),
  );
});

class DiaryRatingService {
  const DiaryRatingService(this._lookup, this._tmdb);

  final ExternalRatingLookup _lookup;
  final TmdbApi _tmdb;

  /// Never throws: a failed scrape keeps whatever the row already had and
  /// surfaces [ExternalRatings.error] for the caller to show.
  Future<(TitleRating, String?)> fetch({
    required int itemId,
    required String title,
    int? year,
    String? doubanId,
    String? imdbId,
    int? tmdbId,
    bool isTv = false,
  }) async {
    // 豆瓣页里拿不到 IMDb 号，只能问 TMDB 的 external_ids。
    String? resolvedImdbId = imdbId;
    if ((resolvedImdbId == null || resolvedImdbId.isEmpty) &&
        tmdbId != null &&
        tmdbId > 0) {
      resolvedImdbId = await _tmdb.getImdbId(tmdbId, isTv: isTv);
    }
    final ExternalRatings result = await _lookup.fetch(
      title: title,
      year: year,
      knownDoubanId: doubanId,
      knownImdbId: resolvedImdbId,
    );
    return (
      TitleRating(
        itemId: itemId,
        doubanId: result.doubanId ?? doubanId,
        doubanRating: result.doubanRating,
        imdbId: result.imdbId ?? resolvedImdbId,
        imdbRating: result.imdbRating,
        updatedAt: DateTime.now(),
      ),
      result.error,
    );
  }

  Future<List<DoubanSuggestion>> searchDouban(
    String title, {
    int? year,
    String? type,
  }) =>
      _lookup.searchDouban(title, year: year, type: type);
}
