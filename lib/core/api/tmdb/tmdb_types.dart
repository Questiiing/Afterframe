import 'package:core/models/movie.dart';
import 'package:core/models/tv_show.dart';

class TmdbCredits {
  const TmdbCredits({
    this.cast = const <String>[],
    this.directors = const <String>[],
  });

  factory TmdbCredits.fromJson(
    Map<String, dynamic> json, {
    required int castLimit,
  }) {
    final Iterable<Map<String, dynamic>> cast =
        (json['cast'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>();
    final Iterable<Map<String, dynamic>> crew =
        (json['crew'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>();

    return TmdbCredits(
      cast: _names(cast).take(castLimit).toList(),
      directors: _names(crew.where(_isDirector)).toSet().toList(),
    );
  }

  final List<String> cast;
  final List<String> directors;

  static Iterable<String> _names(Iterable<Map<String, dynamic>> people) =>
      people
          .map((Map<String, dynamic> person) => person['name'])
          .whereType<String>()
          .map((String name) => name.trim())
          .where((String name) => name.isNotEmpty);

  static bool _isDirector(Map<String, dynamic> person) {
    final List<dynamic>? jobs = person['jobs'] as List<dynamic>?;
    return person['job'] == 'Director' ||
        (jobs?.whereType<Map<String, dynamic>>().any(
              (Map<String, dynamic> job) => job['job'] == 'Director',
            ) ??
            false);
  }
}

class TmdbPagedResult<T> {
  const TmdbPagedResult({
    required this.results,
    required this.page,
    required this.totalPages,
    required this.totalResults,
  });

  final List<T> results;
  final int page;
  final int totalPages;
  final int totalResults;

  bool get hasMore => page < totalPages;
}

/// `/find/{id}` returns both movies and TV shows because an external ID
/// (IMDB / TVDB) may belong to either type.
class TmdbFindResult {
  const TmdbFindResult({
    this.movies = const <Movie>[],
    this.tvShows = const <TvShow>[],
  });

  final List<Movie> movies;
  final List<TvShow> tvShows;

  bool get isEmpty => movies.isEmpty && tvShows.isEmpty;

  Movie? get firstMovie => movies.isNotEmpty ? movies.first : null;
  TvShow? get firstTvShow => tvShows.isNotEmpty ? tvShows.first : null;
}

class TmdbApiException implements Exception {
  const TmdbApiException(this.message, {this.statusCode, this.detail});

  final String message;
  final int? statusCode;
  final String? detail;

  @override
  String toString() => 'TmdbApiException: $message (status: $statusCode)';
}

class TmdbGenre {
  const TmdbGenre({required this.id, required this.name});

  factory TmdbGenre.fromJson(Map<String, dynamic> json) {
    return TmdbGenre(
      id: json['id'] as int,
      name: json['name'] as String,
    );
  }

  final int id;
  final String name;
}

enum TmdbMediaType { movie, tv }

class MultiSearchResult {
  const MultiSearchResult({
    required this.mediaType,
    this.movie,
    this.tvShow,
  });

  final TmdbMediaType mediaType;
  final Movie? movie;
  final TvShow? tvShow;
}

/// `next_episode_to_air` of `/tv/{id}`; `airDate` is TMDB's `yyyy-MM-dd`.
typedef TmdbNextEpisode = ({int season, int episode, String airDate});
