import 'dart:async';

import 'package:core/models/collection_item.dart';
import 'package:core/models/item_status.dart';
import 'package:core/models/media_type.dart';
import 'package:core/models/movie.dart';
import 'package:core/models/title_rating.dart';
import 'package:core/models/tv_show.dart';
import 'package:core/models/watch_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tonkatsu_box/core/api/tmdb_api.dart';
import 'package:tonkatsu_box/core/database/database_service.dart';
import 'package:tonkatsu_box/features/diary/data/diary_rating_service.dart';
import 'package:tonkatsu_box/features/diary/data/diary_repository.dart';
import 'package:tonkatsu_box/features/diary/models/diary_film.dart';
import 'package:tonkatsu_box/features/diary/providers/diary_providers.dart';
import 'package:tonkatsu_box/features/diary/screens/diary_calendar_screen.dart';
import 'package:tonkatsu_box/features/diary/screens/diary_detail_screen.dart';
import 'package:tonkatsu_box/features/diary/screens/diary_search_screen.dart';
import 'package:tonkatsu_box/features/diary/screens/diary_settings_screen.dart';

import '../../helpers/pump_app.dart';

const Movie _movie = Movie(tmdbId: 11, title: '测试电影');

class _DiaryRepository extends DiaryRepository {
  _DiaryRepository({this.film}) : super(DatabaseService());

  DiaryFilm? film;

  @override
  Future<List<DiaryFilm>> loadFilms() async => <DiaryFilm>[?film];

  @override
  Future<DiaryFilm?> loadFilm(int itemId) async => film;

  @override
  Future<List<WatchEntry>> viewings(int itemId) async => <WatchEntry>[
    WatchEntry(
      id: 1,
      itemId: itemId,
      watchedOn: DateTime(2020),
      createdAt: DateTime(2020),
      note: '只应出现一次的短评',
    ),
  ];

  @override
  Future<List<WatchEntry>> viewingsBetween(DateTime from, DateTime to) async =>
      const <WatchEntry>[];

  @override
  Future<int> addMovie(
    Movie movie, {
    DateTime? watchedOn,
    double? rating,
    String? note,
  }) async {
    film = _film(movie);
    return 1;
  }

  @override
  Future<void> saveRating(TitleRating rating) async {
    film = _film(_movie, rating: rating);
  }
}

DiaryFilm _film(Movie movie, {TitleRating? rating}) => DiaryFilm(
  item: CollectionItem(
    id: 1,
    collectionId: null,
    status: ItemStatus.notStarted,
    mediaType: MediaType.movie,
    externalId: movie.tmdbId,
    addedAt: DateTime(2020),
    movie: movie,
  ),
  stats: const WatchStats(count: 1),
  rating: rating,
);

class _DelayedRatings implements DiaryRatingService {
  final Completer<(TitleRating, String?)> response =
      Completer<(TitleRating, String?)>();
  int calls = 0;
  bool? requestedDouban;
  bool? requestedImdb;

  @override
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
  }) {
    calls++;
    requestedDouban = fetchDouban;
    requestedImdb = fetchImdb;
    return response.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SearchApi extends TmdbApi {
  final Completer<List<Movie>> results = Completer<List<Movie>>();

  @override
  Future<List<Movie>> searchMovies(String query, {int page = 1, int? year}) =>
      results.future;

  @override
  Future<List<TvShow>> searchTvShows(
    String query, {
    int page = 1,
    int? firstAirDateYear,
  }) async => const <TvShow>[];
}

void main() {
  testWidgets(
    'settings omit rating toggles and detail shows both scores and one note',
    (WidgetTester tester) async {
      final _DiaryRepository repo = _DiaryRepository(film: _film(_movie));
      await tester.pumpApp(
        const DiarySettingsScreen(),
        overrides: <Override>[diaryRepositoryProvider.overrideWithValue(repo)],
      );
      expect(find.text('豆瓣评分'), findsNothing);
      expect(find.text('IMDb 评分'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpApp(
        const DiaryDetailScreen(itemId: 1),
        overrides: <Override>[
          diaryRepositoryProvider.overrideWithValue(repo),
          diaryRatingServiceProvider.overrideWithValue(_DelayedRatings()),
          diaryCreditsProvider.overrideWith(
            (Ref ref, DiaryCreditsKey key) async =>
                const TmdbCredits(directors: <String>['测试导演']),
          ),
        ],
      );
      final Finder note = find.text('只应出现一次的短评');
      expect(find.text('豆瓣 —'), findsOneWidget);
      expect(find.text('IMDb —'), findsOneWidget);
      expect(find.text('测试导演'), findsOneWidget);
      expect(find.textContaining('我的短评'), findsNothing);
      expect(note, findsOneWidget);
      expect(
        tester.getTopLeft(note).dy,
        greaterThan(tester.getTopLeft(find.text('影片资料')).dy),
      );
    },
  );

  testWidgets('future calendar days have no backfill action', (
    WidgetTester tester,
  ) async {
    final DateTime now = DateTime.now();
    final _DiaryRepository repo = _DiaryRepository();
    await tester.pumpApp(
      const DiaryCalendarScreen(),
      wrapInScaffold: true,
      overrides: <Override>[diaryRepositoryProvider.overrideWithValue(repo)],
    );
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();

    final Finder futureDay = find.text('1');
    await tester.tap(futureDay);
    await tester.pumpAndSettle();
    expect(find.text('补录这一天'), findsNothing);
    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
    await tester.longPress(futureDay);
    await tester.pumpAndSettle();
    expect(find.byType(DiarySearchScreen), findsNothing);
    expect(find.text('补录这一天'), findsNothing);
    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    final Finder today = find.text('${now.day}');
    await tester.ensureVisible(today);
    await tester.tap(today);
    await tester.pumpAndSettle();
    expect(find.text('补录这一天'), findsOneWidget);
  });

  testWidgets('manual movie and series buttons have a vertical gap', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpApp(const DiarySearchScreen());
    await tester.tap(find.byTooltip('手动创建卡片'));
    await tester.pumpAndSettle();
    final List<Rect> buttons = tester
        .widgetList<FilledButton>(find.byType(FilledButton))
        .map((FilledButton button) => tester.getRect(find.byWidget(button)))
        .toList();
    expect(buttons, hasLength(2));
    expect(buttons.last.top - buttons.first.bottom, greaterThanOrEqualTo(8));
  });

  testWidgets('scores finish loading after the search route is disposed', (
    WidgetTester tester,
  ) async {
    final _DiaryRepository repo = _DiaryRepository();
    final _DelayedRatings ratings = _DelayedRatings();
    final _SearchApi api = _SearchApi();
    await tester.pumpApp(
      Scaffold(
        body: Builder(
          builder: (BuildContext context) => TextButton(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const DiarySearchScreen(),
              ),
            ),
            child: const Text('搜索'),
          ),
        ),
      ),
      overrides: <Override>[
        diaryRepositoryProvider.overrideWithValue(repo),
        diaryRatingServiceProvider.overrideWithValue(ratings),
        tmdbApiProvider.overrideWithValue(api),
      ],
    );
    await tester.tap(find.text('搜索'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), _movie.title);
    await tester.pump(const Duration(milliseconds: 500));
    api.results.complete(const <Movie>[_movie]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byTooltip('加入想看'));
    await tester.pumpAndSettle();
    expect(find.byType(DiarySearchScreen), findsNothing);
    expect(ratings.calls, 1);
    ratings.response.complete((
      TitleRating(
        itemId: 1,
        doubanRating: 9.7,
        imdbRating: 9.3,
        updatedAt: DateTime(2020),
      ),
      null,
    ));
    await tester.pumpAndSettle();
    expect(repo.film?.doubanRating, 9.7);
    expect(repo.film?.imdbRating, 9.3);
  });

  testWidgets('clearing the query drops a response already in flight', (
    WidgetTester tester,
  ) async {
    final _SearchApi api = _SearchApi();
    await tester.pumpApp(
      const DiarySearchScreen(),
      overrides: <Override>[
        diaryRepositoryProvider.overrideWithValue(_DiaryRepository()),
        tmdbApiProvider.overrideWithValue(api),
      ],
    );
    await tester.enterText(find.byType(TextField), _movie.title);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(TextField), '');
    api.results.complete(const <Movie>[_movie]);
    await tester.pumpAndSettle();
    expect(find.text('输入片名开始搜索'), findsOneWidget);
    expect(find.text(_movie.title), findsNothing);
  });

  test(
    'existing incomplete scores are retried and concurrent requests share the lookup',
    () async {
      final _DiaryRepository repo = _DiaryRepository(
        film: _film(
          _movie,
          rating: TitleRating(
            itemId: 1,
            doubanRating: 9.7,
            updatedAt: DateTime(2020),
          ),
        ),
      );
      final _DelayedRatings ratings = _DelayedRatings();
      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          diaryRepositoryProvider.overrideWithValue(repo),
          diaryRatingServiceProvider.overrideWithValue(ratings),
        ],
      );
      addTearDown(container.dispose);
      await container.read(diaryFilmsProvider.future);
      final DiaryFilmsNotifier diary = container.read(
        diaryFilmsProvider.notifier,
      );
      final Future<void> fill = diary.refreshRatings(1);
      final Future<void> refresh = diary.refreshRatings(1);
      ratings.response.complete((
        TitleRating(
          itemId: 1,
          doubanRating: 9.7,
          imdbRating: 9.3,
          updatedAt: DateTime(2020),
        ),
        null,
      ));
      await Future.wait(<Future<void>>[fill, refresh]);
      expect(ratings.calls, 1);
      expect(ratings.requestedDouban, isFalse);
      expect(ratings.requestedImdb, isTrue);
      expect(
        container.read(diaryFilmsProvider).requireValue.single.imdbRating,
        9.3,
      );
    },
  );

  test(
    'an empty rating response survives restart and manual refresh bypasses the wait',
    () async {
      final _DiaryRepository repo = _DiaryRepository(film: _film(_movie));
      final _DelayedRatings ratings = _DelayedRatings();
      Future<void> refresh({bool force = false}) async {
        final ProviderContainer container = ProviderContainer(
          overrides: <Override>[
            diaryRepositoryProvider.overrideWithValue(repo),
            diaryRatingServiceProvider.overrideWithValue(ratings),
          ],
        );
        try {
          await container.read(diaryFilmsProvider.future);
          await container
              .read(diaryFilmsProvider.notifier)
              .refreshRatings(1, force: force);
        } finally {
          container.dispose();
        }
      }

      ratings.response.complete((
        TitleRating(itemId: 1, updatedAt: DateTime(2020)),
        'offline',
      ));
      await refresh();
      expect(repo.film?.rating?.attemptedAt, isNotNull);
      await refresh();
      expect(ratings.calls, 1);
      await refresh(force: true);
      expect(ratings.calls, 2);
      expect(ratings.requestedDouban, isTrue);
      expect(ratings.requestedImdb, isTrue);
    },
  );
}
