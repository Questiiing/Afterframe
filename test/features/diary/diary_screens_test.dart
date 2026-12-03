import 'dart:async';

import 'package:core/models/collection_item.dart';
import 'package:core/models/item_status.dart';
import 'package:core/models/media_type.dart';
import 'package:core/models/movie.dart';
import 'package:core/models/title_rating.dart';
import 'package:core/models/tv_show.dart';
import 'package:core/models/watch_entry.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tonkatsu_box/core/api/tmdb_api.dart';
import 'package:tonkatsu_box/core/database/database_service.dart';
import 'package:tonkatsu_box/features/diary/data/diary_rating_service.dart';
import 'package:tonkatsu_box/features/diary/data/diary_repository.dart';
import 'package:tonkatsu_box/features/diary/models/diary_film.dart';
import 'package:tonkatsu_box/features/diary/models/diary_genres.dart';
import 'package:tonkatsu_box/features/diary/providers/diary_providers.dart';
import 'package:tonkatsu_box/features/diary/screens/diary_calendar_screen.dart';
import 'package:tonkatsu_box/features/diary/screens/diary_detail_screen.dart';
import 'package:tonkatsu_box/features/diary/screens/diary_home_screen.dart';
import 'package:tonkatsu_box/features/diary/screens/diary_search_screen.dart';
import 'package:tonkatsu_box/features/diary/screens/diary_settings_screen.dart';
import 'package:tonkatsu_box/features/diary/utils/diary_format.dart';
import 'package:tonkatsu_box/features/diary/widgets/diary_card.dart';
import 'package:tonkatsu_box/features/diary/widgets/diary_genre_sheet.dart';

import '../../helpers/pump_app.dart';

const Movie _movie = Movie(tmdbId: 11, title: '测试电影');

class _DiaryRepository extends DiaryRepository {
  _DiaryRepository({this.film, this.otherFilms = const <DiaryFilm>[]})
    : super(DatabaseService());

  DiaryFilm? film;
  final List<DiaryFilm> otherFilms;

  @override
  Future<List<DiaryFilm>> loadFilms() async => <DiaryFilm>[
    ?film,
    ...otherFilms,
  ];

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

  @override
  Future<void> saveGenres(int itemId, DiaryGenres genres) async {
    final DiaryFilm existing = film!;
    film = DiaryFilm(
      item: existing.item,
      stats: existing.stats,
      rating: existing.rating,
      genreOverride: genres,
    );
  }
}

DiaryFilm _film(Movie movie, {TitleRating? rating, int count = 1}) => DiaryFilm(
  item: CollectionItem(
    id: movie.tmdbId == 11 ? 1 : movie.tmdbId,
    collectionId: null,
    status: ItemStatus.notStarted,
    mediaType: MediaType.movie,
    externalId: movie.tmdbId,
    addedAt: DateTime(2020),
    movie: movie,
  ),
  stats: WatchStats(count: count),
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

const MultiSearchResult _movieHit = MultiSearchResult(
  mediaType: TmdbMediaType.movie,
  movie: _movie,
);

class _SearchApi extends TmdbApi {
  Completer<List<MultiSearchResult>> results =
      Completer<List<MultiSearchResult>>();
  final List<String> queries = <String>[];

  @override
  Future<List<MultiSearchResult>> multiSearch(String query, {int page = 1}) {
    queries.add(query);
    return results.future;
  }
}

void main() {
  testWidgets(
    'home combines bottom-sheet filters with search of the full diary',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final _DiaryRepository repo = _DiaryRepository(
        otherFilms: <DiaryFilm>[
          for (int id = 1; id <= 10; id++)
            _film(Movie(tmdbId: 100 + id, title: '其他电影 $id')),
          _film(
            const Movie(
              tmdbId: 21,
              title: '双标签',
              originalTitle: 'Double Genre',
              genres: <String>['喜剧', '动作'],
            ),
            count: 3,
          ),
          _film(const Movie(tmdbId: 22, title: '单标签', genres: <String>['动作'])),
          _film(
            const Movie(tmdbId: 23, title: '主演的电影', genres: <String>['动作']),
          ),
          _film(const Movie(tmdbId: 24, title: '未看的电影'), count: 0),
        ],
      );
      await tester.pumpApp(
        const DiaryHomeScreen(),
        wrapInScaffold: true,
        overrides: <Override>[
          diaryRepositoryProvider.overrideWithValue(repo),
          diaryCachedCreditsProvider.overrideWith(
            (Ref ref) async => const <DiaryCreditsKey, TmdbCredits>{
              (tmdbId: 21, isTv: false): TmdbCredits(
                directors: <String>['同名 导演'],
              ),
              (tmdbId: 22, isTv: false): TmdbCredits(
                directors: <String>['同名 导演'],
              ),
              (tmdbId: 23, isTv: false): TmdbCredits(cast: <String>['同名 导演']),
              (tmdbId: 24, isTv: false): TmdbCredits(
                directors: <String>['同名 导演'],
              ),
            },
          ),
        ],
      );
      await tester.tap(find.text('下一页'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      await tester.tap(find.text('筛选'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      await tester.tap(find.text('喜剧'));
      await tester.tap(find.text('动作'));
      await tester.tap(find.text('确认筛选'));
      await tester.pumpAndSettle();
      expect(find.text('筛选 2'), findsOneWidget);
      expect(find.byType(DiaryCard), findsNWidgets(3));
      await tester.enterText(find.byType(TextField), '同名');
      await tester.pumpAndSettle();
      final Finder director = find.text('同名 导演 · 导演 · 已看 2 部');
      expect(director, findsOneWidget);
      expect(find.text('同名 导演 · 主演 · 已看 1 部'), findsOneWidget);
      await tester.tap(director);
      await tester.pumpAndSettle();
      expect(find.byType(DiaryCard), findsNWidgets(2));
      await tester.tap(find.text('筛选 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('满足全部标签'));
      await tester.tap(find.text('确认筛选'));
      await tester.pumpAndSettle();
      expect(find.text('双标签'), findsOneWidget);
      expect(find.text('单标签'), findsNothing);
      expect(director, findsOneWidget);
      await tester.tap(find.text('筛选 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('重置'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('筛选 2'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'DOUBLE GENRE');
      await tester.pumpAndSettle();
      expect(find.text('双标签'), findsOneWidget);
      expect(find.byType(DiarySearchScreen), findsNothing);
    },
  );

  testWidgets('detail can move a tag from secondary to primary', (
    WidgetTester tester,
  ) async {
    final _DiaryRepository repo = _DiaryRepository(
      film: _film(
        const Movie(tmdbId: 11, title: '逃学威龙', genres: <String>['喜剧', '动作']),
      ),
    );
    await tester.pumpApp(
      const DiaryDetailScreen(itemId: 1),
      overrides: <Override>[
        diaryRepositoryProvider.overrideWithValue(repo),
        diaryRatingServiceProvider.overrideWithValue(_DelayedRatings()),
        diaryCreditsProvider.overrideWith(
          (Ref ref, DiaryCreditsKey key) async => const TmdbCredits(),
        ),
      ],
    );
    final Finder edit = find.text('编辑分类');
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    final Finder action = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text('动作'),
    );
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.text('主要类型 2'), findsOneWidget);
    expect(find.text('次要类型 0'), findsOneWidget);
    await tester.tap(find.text('保存分类'));
    await tester.pumpAndSettle();
    final List<DiaryGenreTag> tags = tester
        .widgetList<DiaryGenreTag>(find.byType(DiaryGenreTag))
        .toList();
    expect(tags.map((DiaryGenreTag tag) => tag.genre), <DiaryGenre>[
      DiaryGenre.comedy,
      DiaryGenre.action,
    ]);
    expect(tags.every((DiaryGenreTag tag) => tag.primary), isTrue);
  });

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

  testWidgets(
    'calendar swipes cross a year and the two wheels jump to a month',
    (WidgetTester tester) async {
      final _DiaryRepository repo = _DiaryRepository();
      await tester.pumpApp(
        const DiaryCalendarScreen(),
        wrapInScaffold: true,
        overrides: <Override>[diaryRepositoryProvider.overrideWithValue(repo)],
      );
      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(DiaryCalendarScreen)),
      );
      container.read(calendarMonthProvider.notifier).jumpTo(DateTime(2026, 12));
      await tester.pumpAndSettle();

      await tester.drag(find.text('15'), const Offset(-150, 0));
      await tester.pumpAndSettle();
      expect(find.text(formatMonthTitle(DateTime(2027))), findsOneWidget);
      await tester.drag(find.text('15'), const Offset(150, 0));
      await tester.pumpAndSettle();
      expect(find.text(formatMonthTitle(DateTime(2026, 12))), findsOneWidget);

      await tester.tap(find.text(formatMonthTitle(DateTime(2026, 12))));
      await tester.pumpAndSettle();
      final Finder years = find.byType(CupertinoPicker).first;
      final Finder months = find.byType(CupertinoPicker).last;
      expect(tester.getCenter(years).dx, lessThan(tester.getCenter(months).dx));
      final FixedExtentScrollController yearController = tester
          .widget<CupertinoPicker>(years)
          .scrollController!;
      final FixedExtentScrollController monthController = tester
          .widget<CupertinoPicker>(months)
          .scrollController!;
      expect(
        yearController.selectedItem + CalendarMonthNotifier.firstYear,
        2026,
      );
      expect(monthController.selectedItem + 1, 12);
      await tester.drag(years, const Offset(0, 44));
      await tester.drag(months, const Offset(0, 88));
      await tester.pumpAndSettle();
      expect(
        yearController.selectedItem + CalendarMonthNotifier.firstYear,
        2025,
      );
      expect(monthController.selectedItem + 1, 10);
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
      expect(find.text(formatMonthTitle(DateTime(2025, 10))), findsOneWidget);
    },
  );

  testWidgets(
    'narrow home cards show complete external scores and the viewing date',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 730));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final DiaryFilm base = _film(
        const Movie(tmdbId: 11, title: '蝙蝠侠：黑暗骑士崛起', releaseYear: 2012),
      );
      final _DiaryRepository repo = _DiaryRepository(
        film: DiaryFilm(
          item: base.item,
          stats: WatchStats(
            count: 1,
            lastRating: 9,
            lastWatchedOn: DateTime(2026, 11, 8),
          ),
          rating: TitleRating(
            itemId: 1,
            doubanRating: 8.9,
            imdbRating: 10,
            updatedAt: DateTime(2026),
          ),
        ),
      );
      await tester.pumpApp(
        const DiaryHomeScreen(),
        overrides: <Override>[diaryRepositoryProvider.overrideWithValue(repo)],
      );
      final Finder card = find.byType(DiaryCard);
      final Finder imdb = find.text('IMDb 10.0');
      final Finder douban = find.text('豆瓣 8.9');
      final Finder logged = find.text('11-08 看过');
      expect(imdb, findsOneWidget);
      expect(douban, findsOneWidget);
      expect(
        tester.getRect(card).contains(tester.getRect(imdb).bottomRight),
        isTrue,
      );
      expect(
        tester.getCenter(douban).dy,
        closeTo(tester.getCenter(imdb).dy, 2),
      );
      expect(
        tester.getCenter(logged).dy,
        greaterThan(tester.getCenter(imdb).dy),
      );
      expect(tester.takeException(), isNull);
    },
  );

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
    api.results.complete(const <MultiSearchResult>[_movieHit]);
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
    api.results.complete(const <MultiSearchResult>[_movieHit]);
    await tester.pumpAndSettle();
    expect(find.text('输入片名开始搜索'), findsOneWidget);
    expect(find.text(_movie.title), findsNothing);
  });

  testWidgets(
    'a new viewing draft follows the same film from search to detail',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final _SearchApi api = _SearchApi()
        ..results.complete(const <MultiSearchResult>[_movieHit]);
      final List<Override> overrides = <Override>[
        diaryRepositoryProvider.overrideWithValue(
          _DiaryRepository(film: _film(_movie)),
        ),
        tmdbApiProvider.overrideWithValue(api),
        diaryRatingServiceProvider.overrideWithValue(_DelayedRatings()),
        diaryCreditsProvider.overrideWith(
          (Ref ref, DiaryCreditsKey key) async => const TmdbCredits(),
        ),
      ];
      await tester.pumpApp(
        const DiarySearchScreen(),
        prefs: prefs,
        overrides: overrides,
      );
      await tester.enterText(find.byType(TextField), _movie.title);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_movie.title).last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '离开搜索后继续写');
      await tester.pumpWidget(const SizedBox.shrink());
      await prefs.reload();
      await tester.pumpApp(
        const DiaryDetailScreen(itemId: 1),
        prefs: prefs,
        overrides: overrides,
      );
      await tester.tap(find.text('再记一次'));
      await tester.pumpAndSettle();
      expect(find.text('已恢复草稿'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '离开搜索后继续写',
      );
    },
  );

  testWidgets('retry keeps the query and recovers both media types', (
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
    await tester.enterText(find.byType(TextField), '同名');
    await tester.pump(const Duration(milliseconds: 500));
    api.results.completeError(const TmdbApiException('Connection timeout'));
    await tester.pumpAndSettle();
    expect(find.textContaining('连接 TMDB 超时'), findsOneWidget);
    api.results = Completer<List<MultiSearchResult>>();
    await tester.tap(find.text('重新搜索'));
    await tester.pump();
    api.results.complete(const <MultiSearchResult>[
      _movieHit,
      MultiSearchResult(
        mediaType: TmdbMediaType.tv,
        tvShow: TvShow(tmdbId: 11, title: '测试剧集'),
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text(_movie.title), findsOneWidget);
    expect(find.text('测试剧集'), findsOneWidget);
    await tester.tap(find.byTooltip('刷新搜索'));
    await tester.pumpAndSettle();
    expect(api.queries, <String>['同名', '同名', '同名']);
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
