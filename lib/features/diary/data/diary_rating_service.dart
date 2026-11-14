import 'package:core/models/movie.dart';
import 'package:core/models/title_rating.dart';
import 'package:core/models/tv_show.dart';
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
    bool fetchDouban = true,
    bool fetchImdb = true,
  }) async {
    final String? resolvedImdbId = fetchImdb && (imdbId == null || imdbId.isEmpty)
        ? await _findImdbId(tmdbId, title, isTv: isTv)
        : imdbId;
    final ExternalRatings result = await _lookup.fetch(
      title: title,
      year: year,
      knownDoubanId: doubanId,
      knownImdbId: resolvedImdbId,
      fetchDouban: fetchDouban,
      fetchImdb: fetchImdb,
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

  Future<String?> _findImdbId(int? tmdbId, String title, {required bool isTv}) async {
    if (!_tmdb.hasApiKey) return null;
    try {
      int? id = tmdbId;
      if (id == null || id <= 0) {
        final String wanted = title.trim().toLowerCase();
        bool matches(String name, String? originalName) =>
            name.trim().toLowerCase() == wanted ||
            originalName?.trim().toLowerCase() == wanted;
        final Set<int> exactMatches = isTv
            ? <int>{
                for (final TvShow show in await _tmdb.searchTvShows(title))
                  if (matches(show.title, show.originalTitle)) show.tmdbId,
              }
            : <int>{
                for (final Movie movie in await _tmdb.searchMovies(title))
                  if (matches(movie.title, movie.originalTitle)) movie.tmdbId,
              };
        if (exactMatches.length != 1) return null;
        id = exactMatches.single;
      }
      return await _tmdb.getImdbId(id, isTv: isTv);
    } on TmdbApiException {
      return null;
    }
  }

  Future<List<DoubanSuggestion>> searchDouban(
    String title, {
    int? year,
    String? type,
  }) =>
      _lookup.searchDouban(title, year: year, type: type);
}
