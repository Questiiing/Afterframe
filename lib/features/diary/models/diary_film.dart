import 'package:core/models/collection_item.dart';
import 'package:core/models/data_source.dart';
import 'package:core/models/media_type.dart';
import 'package:core/models/title_rating.dart';
import 'package:core/models/watch_entry.dart';

import 'diary_genres.dart';

/// A card on the home grid: the title plus everything the six fields need.
class DiaryFilm {
  const DiaryFilm({
    required this.item,
    required this.stats,
    this.rating,
    this.genreOverride,
  });

  final CollectionItem item;

  /// Viewing aggregates — how many times, when last, what score then.
  final WatchStats stats;

  /// 豆瓣 / IMDb cache; null until a lookup has run.
  final TitleRating? rating;
  final DiaryGenres? genreOverride;

  DiaryGenres get genres =>
      genreOverride ??
      DiaryGenres.fromMetadata(item.genres ?? const <String>[]);

  int get itemId => item.id;

  String get title => item.overrideName ?? item.itemName;

  String get ratingSearchTitle =>
      item.movie?.title ?? item.tvShow?.title ?? title;

  int? get tmdbId {
    final DataSource? source = item.movie?.source ?? item.tvShow?.source;
    if (source != DataSource.tmdb) return null;
    return item.movie?.tmdbId ?? item.tvShow?.tmdbId;
  }

  int? get year => item.movie?.releaseYear ?? item.tvShow?.firstAirYear;

  String? get posterUrl => item.coverUrl;

  String? get thumbUrl => item.thumbnailUrl;

  bool get isTv => item.mediaType == MediaType.tvShow;

  String get newViewingDraftId => tmdbId == null
      ? 'item:$itemId'
      : 'tmdb:${isTv ? 'tv' : 'movie'}:$tmdbId';

  /// The score of the newest viewing, not an average.
  double? get myRating => stats.lastRating;

  double? get doubanRating => rating?.doubanRating;

  double? get imdbRating => rating?.imdbRating;

  int get watchCount => stats.count;

  /// Showings after the first; the badge hides at 0.
  int get rewatchCount => stats.rewatchCount;

  DateTime? get lastWatchedOn => stats.lastWatchedOn;

  bool get hasMissingExternalRating =>
      doubanRating == null || imdbRating == null;
}
