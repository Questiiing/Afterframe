import 'dart:io';

import 'package:core/database/database_opener.dart';
import 'package:core/database/migrations/migration.dart';
import 'package:core/database/migrations/migration_registry.dart';
import 'package:core/database/migrations/migration_runner.dart';
import 'package:core/models/movie.dart';
import 'package:core/models/title_rating.dart';
import 'package:core/models/watch_entry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:tonkatsu_box/core/api/tmdb_api.dart';
import 'package:tonkatsu_box/core/database/database_service.dart';
import 'package:tonkatsu_box/features/diary/data/diary_repository.dart';
import 'package:tonkatsu_box/features/diary/models/diary_genres.dart';
import 'package:tonkatsu_box/features/diary/providers/diary_providers.dart';

class _TestDatabase extends DatabaseService {
  _TestDatabase(this.db);

  final Database db;

  @override
  Future<Database> get database async => db;
}

class _CreditsApi extends TmdbApi {
  int calls = 0;

  @override
  Future<TmdbCredits?> getCredits(int tmdbId, {required bool isTv}) async {
    calls++;
    return calls == 1
        ? null
        : const TmdbCredits(cast: <String>['演员'], directors: <String>['导演']);
  }
}

void main() {
  late Database db;
  late DiaryRepository repo;
  const Movie movie = Movie(tmdbId: 11, title: '测试电影');

  setUp(() async {
    sqfliteFfiInit();
    db = await openAppDatabase(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    repo = DiaryRepository(_TestDatabase(db));
  });

  tearDown(() => db.close());

  test(
    'rejects future dates before creating or changing diary entries',
    () async {
      final DateTime now = DateTime.now();
      final DateTime tomorrow = DateTime(now.year, now.month, now.day + 1);
      await expectLater(
        repo.addMovie(movie, watchedOn: tomorrow),
        throwsArgumentError,
      );
      expect(await repo.loadFilms(), isEmpty);

      final int id = await repo.addMovie(movie, watchedOn: now, note: '原短评');
      final WatchEntry entry = (await repo.viewings(id)).single;
      expect(
        () => repo.updateViewing(entry.copyWith(watchedOn: tomorrow)),
        throwsArgumentError,
      );
      expect(
        (await repo.viewings(id)).single.watchedOn,
        WatchEntry.dayOnly(now),
      );

      await repo.updateViewing(entry.copyWith(clearNote: true));
      expect((await repo.viewings(id)).single.note, isNull);
    },
  );

  test('keeps both ratings and drops responses for a deleted title', () async {
    final int id = await repo.addMovie(movie);
    final DateTime now = DateTime.now();
    final TitleRating douban = TitleRating(
      itemId: id,
      doubanId: '123',
      doubanRating: 9.5,
      updatedAt: now,
    );
    final TitleRating imdb = TitleRating(
      itemId: id,
      imdbId: 'tt1234567',
      imdbRating: 8.8,
      updatedAt: now,
    );
    await Future.wait(<Future<void>>[
      repo.saveRating(douban),
      repo.saveRating(imdb),
    ]);
    final TitleRating merged = (await repo.ratingFor(id))!;
    expect(merged.doubanRating, 9.5);
    expect(merged.imdbRating, 8.8);

    await repo.deleteFilm(id);
    await repo.saveRating(imdb);
    expect(await repo.ratingFor(id), isNull);
  });

  test(
    'credits are cached across sessions after a successful response',
    () async {
      final _CreditsApi api = _CreditsApi()..setApiKey('test');
      const DiaryCreditsKey key = (tmdbId: 11, isTv: true);
      Future<TmdbCredits> openDetail() async {
        final ProviderContainer container = ProviderContainer(
          overrides: <Override>[
            diaryRepositoryProvider.overrideWithValue(repo),
            tmdbApiProvider.overrideWithValue(api),
          ],
        );
        try {
          return await container.read(diaryCreditsProvider(key).future);
        } finally {
          container.dispose();
        }
      }

      expect((await openDetail()).cast, isEmpty);
      expect(await repo.loadCredits(11, true, 'zh-CN'), isNull);
      expect((await openDetail()).cast, <String>['演员']);
      api.clearApiKey();
      expect((await openDetail()).directors, <String>['导演']);
      expect(api.calls, 2);
      expect(await repo.loadCredits(11, false, 'zh-CN'), isNull);
    },
  );

  test('upgrades a 0.1.3 database with existing viewings and scores', () async {
    final Directory scratch = Directory.systemTemp.createTempSync(
      'afterframe-',
    );
    addTearDown(() => scratch.deleteSync(recursive: true));
    final String path = '${scratch.path}/diary.db';
    final Database old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 70,
        onCreate: (Database db, int version) => MigrationRunner.run(
          db,
          MigrationRegistry.all.where(
            (Migration migration) => migration.version <= version,
          ),
          fromVersion: 0,
          toVersion: version,
        ),
      ),
    );
    final DiaryRepository oldRepo = DiaryRepository(_TestDatabase(old));
    final int id = await oldRepo.addMovie(
      movie,
      watchedOn: DateTime(2025, 6, 15),
      note: '旧记录',
    );
    await old.insert('title_ratings', <String, Object?>{
      'item_id': id,
      'douban_rating': 9.5,
      'updated_at': 123,
    });
    await old.close();

    final Database upgraded = await openAppDatabase(
      factory: databaseFactoryFfi,
      path: path,
    );
    addTearDown(upgraded.close);
    final DiaryRepository newRepo = DiaryRepository(_TestDatabase(upgraded));
    expect(await upgraded.getVersion(), 72);
    expect((await newRepo.viewings(id)).single.note, '旧记录');
    final TitleRating rating = (await newRepo.ratingFor(id))!;
    expect(rating.doubanRating, 9.5);
    expect(rating.attemptedAt, isNull);
  });

  test(
    'classification overrides persist independently of TMDB metadata',
    () async {
      const Movie comedy = Movie(
        tmdbId: 12,
        title: '逃学威龙',
        genres: <String>['动作', 'Comedy'],
      );
      final int id = await repo.addMovie(comedy, watchedOn: DateTime(2025));
      final DiaryGenres suggested = (await repo.loadFilms()).single.genres;
      expect(suggested.primary, <DiaryGenre>{DiaryGenre.comedy});
      expect(suggested.secondary, <DiaryGenre>{DiaryGenre.action});

      await repo.saveGenres(
        id,
        const DiaryGenres(
          primary: <DiaryGenre>{DiaryGenre.action, DiaryGenre.crime},
          secondary: <DiaryGenre>{DiaryGenre.action, DiaryGenre.comedy},
        ),
      );
      await repo.saveMovie(comedy.copyWith(genres: <String>['剧情']));
      final DiaryGenres saved = (await repo.loadFilm(id))!.genres;
      expect(saved.primary, <DiaryGenre>{DiaryGenre.action, DiaryGenre.crime});
      expect(saved.secondary, <DiaryGenre>{DiaryGenre.comedy});

      await repo.saveGenres(id, const DiaryGenres());
      expect((await repo.loadFilms()).single.genres.primary, isEmpty);
      expect((await repo.viewings(id)).single.watchedOn, DateTime(2025));
      await repo.deleteFilm(id);
      expect(await db.query('diary_genre_overrides'), isEmpty);
    },
  );
}
