import 'package:core/models/title_rating.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/ratings/external_rating_lookup.dart';
import '../../../core/api/ratings/external_ratings.dart';

final Provider<ExternalRatingLookup> externalRatingLookupProvider =
    Provider<ExternalRatingLookup>((Ref ref) => ExternalRatingLookup());

/// Turns the scraped 豆瓣 / IMDb numbers into the row we cache per title.
final Provider<DiaryRatingService> diaryRatingServiceProvider =
    Provider<DiaryRatingService>((Ref ref) {
  return DiaryRatingService(ref.watch(externalRatingLookupProvider));
});

class DiaryRatingService {
  const DiaryRatingService(this._lookup);

  final ExternalRatingLookup _lookup;

  /// Never throws: a failed scrape keeps whatever the row already had and
  /// surfaces [ExternalRatings.error] for the caller to show.
  Future<(TitleRating, String?)> fetch({
    required int itemId,
    required String title,
    int? year,
    String? doubanId,
    String? imdbId,
  }) async {
    final ExternalRatings result = await _lookup.fetch(
      title: title,
      year: year,
      knownDoubanId: doubanId,
      knownImdbId: imdbId,
    );
    return (
      TitleRating(
        itemId: itemId,
        doubanId: result.doubanId ?? doubanId,
        doubanRating: result.doubanRating,
        imdbId: result.imdbId ?? imdbId,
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
