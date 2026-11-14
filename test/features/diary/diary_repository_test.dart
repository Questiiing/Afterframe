import 'package:core/database/database_opener.dart';
import 'package:core/models/movie.dart';
import 'package:core/models/title_rating.dart';
import 'package:core/models/watch_entry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:tonkatsu_box/core/database/database_service.dart';
import 'package:tonkatsu_box/features/diary/data/diary_repository.dart';

class _TestDatabase extends DatabaseService {
  _TestDatabase(this.db);

  final Database db;

  @override
  Future<Database> get database async => db;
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
}
