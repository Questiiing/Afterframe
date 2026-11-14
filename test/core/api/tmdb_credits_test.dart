import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tonkatsu_box/core/api/tmdb_api.dart';

void main() {
  test(
    'gets movie and series directors from their respective credits',
    () async {
      final Dio dio = Dio();
      addTearDown(dio.close);
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest:
              (RequestOptions options, RequestInterceptorHandler handler) {
                final bool series =
                    options.uri.path == '/3/tv/1/aggregate_credits';
                expect(
                  options.uri.path,
                  anyOf('/3/movie/1/credits', '/3/tv/1/aggregate_credits'),
                );
                handler.resolve(
                  Response<Map<String, dynamic>>(
                    requestOptions: options,
                    statusCode: 200,
                    data: <String, dynamic>{
                      'cast': <Map<String, String>>[
                        <String, String>{'name': '主演'},
                      ],
                      'crew': <Map<String, dynamic>>[
                        if (series)
                          <String, dynamic>{
                            'name': '剧集导演',
                            'jobs': <Map<String, String>>[
                              <String, String>{'job': 'Director'},
                            ],
                          }
                        else
                          <String, String>{'name': '电影导演', 'job': 'Director'},
                        <String, String>{
                          'name': '摄影',
                          'job': 'Director of Photography',
                        },
                      ],
                    },
                  ),
                );
              },
        ),
      );
      final TmdbApi api = TmdbApi(dio: dio)..setApiKey('test');
    final TmdbCredits movie = (await api.getCredits(1, isTv: false))!;
    final TmdbCredits series = (await api.getCredits(1, isTv: true))!;
      expect(movie.directors, <String>['电影导演']);
      expect(series.directors, <String>['剧集导演']);
      expect(movie.cast, <String>['主演']);
      expect(series.cast, <String>['主演']);
    },
  );
}
