import 'package:core/models/movie.dart';
import 'package:core/models/title_rating.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tonkatsu_box/core/api/ratings/external_rating_lookup.dart';
import 'package:tonkatsu_box/core/api/tmdb_api.dart';
import 'package:tonkatsu_box/features/diary/data/diary_rating_service.dart';

class _Tmdb extends TmdbApi {
  _Tmdb(this.matches);

  final List<Movie> matches;

  @override
  bool get hasApiKey => true;

  @override
  Future<List<Movie>> searchMovies(
    String query, {
    int page = 1,
    int? year,
  }) async => matches;

  @override
  Future<String?> getImdbId(int tmdbId, {required bool isTv}) async =>
      'tt1234567';
}

void main() {
  test('manual movie gets an IMDb score only for a unique exact match', () async {
    final Dio dio = Dio(BaseOptions(responseType: ResponseType.plain));
    addTearDown(dio.close);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (RequestOptions options, RequestInterceptorHandler handler) {
          final String response = switch (options.uri.path) {
            '/j/subject_suggest' =>
              '[{"id":"123","title":"测试电影","type":"movie"}]',
            '/j/subject_abstract' => '{"subject":{"rate":"8.8"}}',
            _ =>
              '{"data":{"title":{"ratingsSummary":{"aggregateRating":9.1}}}}',
          };
          handler.resolve(
            Response<String>(
              requestOptions: options,
              statusCode: 200,
              data: response,
            ),
          );
        },
      ),
    );
    final List<Movie> matches = <Movie>[const Movie(tmdbId: 1, title: '测试电影')];
    final DiaryRatingService service = DiaryRatingService(
      ExternalRatingLookup(dio: dio),
      _Tmdb(matches),
    );

    final (TitleRating unique, String? _) = await service.fetch(
      itemId: 1,
      title: '测试电影',
    );
    expect(unique.doubanRating, 8.8);
    expect(unique.imdbRating, 9.1);

    matches.add(const Movie(tmdbId: 2, title: '测试电影'));
    final (TitleRating ambiguous, String? _) = await service.fetch(
      itemId: 1,
      title: '测试电影',
    );
    expect(ambiguous.doubanRating, 8.8);
    expect(ambiguous.imdbRating, isNull);
  });
}
