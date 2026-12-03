import 'package:core/models/collection_item.dart';
import 'package:core/models/data_source.dart';
import 'package:core/models/media_type.dart';
import 'package:core/models/movie.dart';
import 'package:core/models/title_rating.dart';
import 'package:core/models/tv_show.dart';
import 'package:core/models/watch_entry.dart';
import 'package:core/utils/json_list.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/api/tmdb_api.dart';
import '../../../core/database/database_service.dart';
import '../models/diary_film.dart';
import '../models/diary_genres.dart';
import '../utils/diary_format.dart';

/// Everything the diary screens read and write. Titles live in
/// `collection_items` (reusing the existing cache tables for poster and
/// title), viewings in `watch_entries`, scores in `title_ratings`.
class DiaryRepository {
  const DiaryRepository(this._db);

  final DatabaseService _db;

  /// Films and shows, each with its viewing stats — unsorted; the grid sorts.
  Future<List<DiaryFilm>> loadFilms() async {
    final List<CollectionItem> movies = await _db.collectionDao
        .getAllCollectionItemsWithData(mediaType: MediaType.movie);
    final List<CollectionItem> shows = await _db.collectionDao
        .getAllCollectionItemsWithData(mediaType: MediaType.tvShow);
    final List<CollectionItem> items = <CollectionItem>[...movies, ...shows];
    if (items.isEmpty) return const <DiaryFilm>[];

    final Map<int, WatchStats> stats = await _db.watchEntryDao.statsAll();
    final Map<int, TitleRating> ratings = await _db.titleRatingDao.all();
    final Map<int, DiaryGenres> genres = await _loadGenreOverrides();

    return <DiaryFilm>[
      for (final CollectionItem item in items)
        DiaryFilm(
          item: item,
          stats: stats[item.id] ?? WatchStats.empty,
          rating: ratings[item.id],
          genreOverride: genres[item.id],
        ),
    ];
  }

  Future<DiaryFilm?> loadFilm(int itemId) async {
    final CollectionItem? item =
        await _db.collectionDao.getCollectionItemById(itemId);
    if (item == null) return null;
    final List<CollectionItem> hydrated =
        await _db.collectionDao.getItemsWithDataByRowIds(<int>[itemId]);
    final CollectionItem resolved =
        hydrated.isEmpty ? item : hydrated.first;
    final Map<int, WatchStats> stats = await _db.watchEntryDao.statsAll();
    return DiaryFilm(
      item: resolved,
      stats: stats[itemId] ?? WatchStats.empty,
      rating: await _db.titleRatingDao.get(itemId),
      genreOverride: (await _loadGenreOverrides(itemId: itemId))[itemId],
    );
  }

  Future<List<WatchEntry>> viewings(int itemId) =>
      _db.watchEntryDao.forItem(itemId);

  /// Every viewing in [from]..[to] inclusive — the calendar feed.
  Future<List<WatchEntry>> viewingsBetween(DateTime from, DateTime to) =>
      _db.watchEntryDao.between(from, to);

  Future<int> logViewing({
    required int itemId,
    required DateTime watchedOn,
    double? rating,
    String? note,
  }) {
    _validateViewingDate(watchedOn);
    final String? trimmed =
        (note == null || note.trim().isEmpty) ? null : note.trim();
    return _db.watchEntryDao.insert(
      WatchEntry(
        itemId: itemId,
        watchedOn: WatchEntry.dayOnly(watchedOn),
        rating: rating,
        note: trimmed,
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> updateViewing(WatchEntry entry) {
    _validateViewingDate(entry.watchedOn);
    final String? trimmed = (entry.note == null || entry.note!.trim().isEmpty)
        ? null
        : entry.note!.trim();
    return _db.watchEntryDao.update(
      entry.copyWith(note: trimmed, clearNote: trimmed == null),
    );
  }

  Future<void> deleteViewing(int id) => _db.watchEntryDao.delete(id);

  /// Adds a film to the diary (uncategorised — 余帧 has no collections).
  /// Returns the item id, existing or new.
  Future<int> addMovie(
    Movie movie, {
    DateTime? watchedOn,
    double? rating,
    String? note,
  }) async {
    _validateViewingDate(watchedOn);
    await _db.movieDao.upsertMovie(movie);
    final int itemId = await _ensureItem(
      mediaType: MediaType.movie,
      externalId: movie.tmdbId,
      source: movie.source,
    );
    await _logIfDated(itemId, watchedOn, rating, note);
    return itemId;
  }

  Future<int> addTvShow(
    TvShow show, {
    DateTime? watchedOn,
    double? rating,
    String? note,
  }) async {
    _validateViewingDate(watchedOn);
    await _db.tvShowDao.upsertTvShow(show);
    final int itemId = await _ensureItem(
      mediaType: MediaType.tvShow,
      externalId: show.tmdbId,
      source: show.source,
    );
    await _logIfDated(itemId, watchedOn, rating, note);
    return itemId;
  }

  /// Manual entry: no upstream id, so the title is stored as an override on a
  /// placeholder row of its own.
  Future<int> addManualFilm({
    required String title,
    required MediaType mediaType,
    required DateTime watchedOn,
    double? rating,
    String? note,
  }) async {
    _validateViewingDate(watchedOn);
    final int externalId = -DateTime.now().millisecondsSinceEpoch;
    final int? itemId = await _db.addItemToCollection(
      collectionId: null,
      mediaType: mediaType,
      externalId: externalId,
      source: DataSource.local,
    );
    final int resolvedId = itemId ?? externalId;
    await _db.collectionDao.setItemOverrideName(resolvedId, title.trim());
    await _logIfDated(resolvedId, watchedOn, rating, note);
    return resolvedId;
  }

  /// 旧版本按 ru-RU 抓过片名；重取后写回缓存，卡片才会变中文。
  Future<void> saveMovie(Movie movie) => _db.movieDao.upsertMovie(movie);

  Future<void> saveTvShow(TvShow show) => _db.tvShowDao.upsertTvShow(show);

  Future<void> _logIfDated(
    int itemId,
    DateTime? watchedOn,
    double? rating,
    String? note,
  ) async {
    if (watchedOn == null) return;
    await logViewing(
      itemId: itemId,
      watchedOn: watchedOn,
      rating: rating,
      note: note,
    );
  }

  Future<int> _ensureItem({
    required MediaType mediaType,
    required int externalId,
    required DataSource source,
  }) async {
    final CollectionItem? existing = await _db.collectionDao.findCollectionItem(
      collectionId: null,
      mediaType: mediaType,
      externalId: externalId,
      source: source,
    );
    if (existing != null) return existing.id;
    final int? id = await _db.addItemToCollection(
      collectionId: null,
      mediaType: mediaType,
      externalId: externalId,
      source: source,
    );
    return id ?? externalId;
  }

  Future<void> setCover(int itemId, String? url) =>
      _db.collectionDao.setItemOverrideCoverUrl(itemId, url);

  Future<void> rename(int itemId, String? name) =>
      _db.collectionDao.setItemOverrideName(itemId, name);

  /// Removes the title and everything hanging off it.
  Future<void> deleteFilm(int itemId) async {
    await _db.collectionDao.removeItemFromCollection(itemId);
    await _db.watchEntryDao.deleteForItem(itemId);
    await _db.titleRatingDao.deleteForItem(itemId);
  }

  void _validateViewingDate(DateTime? date) {
    if (date != null && isFutureDiaryDate(date)) {
      throw ArgumentError.value(date, 'watchedOn', '观看日期不能晚于今天');
    }
  }

  /// Merges instead of replacing: 豆瓣 和 IMDb 是两条独立的抓取链路，一边失败
  /// 不能把之前存下来的另一边分数一起抹掉。
  Future<void> saveRating(TitleRating rating) =>
      _db.titleRatingDao.upsert(rating);

  Future<TitleRating?> ratingFor(int itemId) => _db.titleRatingDao.get(itemId);

  Future<Map<int, DiaryGenres>> _loadGenreOverrides({int? itemId}) async {
    final Database db = await _db.database;
    final List<Map<String, Object?>> rows = await db.query(
      'diary_genre_overrides',
      where: itemId == null ? null : 'item_id = ?',
      whereArgs: itemId == null ? null : <int>[itemId],
    );
    Set<DiaryGenre> decode(Object? json) =>
        decodeJsonStringList(json).expand(DiaryGenre.fromMetadata).toSet();
    return <int, DiaryGenres>{
      for (final Map<String, Object?> row in rows)
        row['item_id']! as int: DiaryGenres(
          primary: decode(row['primary_genres']),
          secondary: decode(row['secondary_genres']),
        ),
    };
  }

  Future<void> saveGenres(int itemId, DiaryGenres genres) async {
    final Database db = await _db.database;
    String? encode(Iterable<DiaryGenre> values) => encodeJsonStringList(
      values.map((DiaryGenre g) => '${g.tmdbId}').toList(),
    );
    await db.insert('diary_genre_overrides', <String, Object?>{
      'item_id': itemId,
      'primary_genres': encode(genres.primary) ?? '[]',
      'secondary_genres':
          encode(genres.secondary.difference(genres.primary)) ?? '[]',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Map<({int tmdbId, bool isTv}), TmdbCredits>> loadAllCredits(
    String language,
  ) async {
    final Database db = await _db.database;
    final List<Map<String, Object?>> rows = await db.query(
      'diary_tmdb_credits',
      where: 'language = ?',
      whereArgs: <String>[language],
    );
    return <({int tmdbId, bool isTv}), TmdbCredits>{
      for (final Map<String, Object?> row in rows)
        (tmdbId: row['tmdb_id']! as int, isTv: row['is_tv'] == 1):
            _decodeCredits(row),
    };
  }

  Future<TmdbCredits?> loadCredits(
    int tmdbId,
    bool isTv,
    String language,
  ) async {
    final Database db = await _db.database;
    final List<Map<String, Object?>> rows = await db.query(
      'diary_tmdb_credits',
      where: 'tmdb_id = ? AND is_tv = ? AND language = ?',
      whereArgs: <Object?>[tmdbId, isTv ? 1 : 0, language],
    );
    if (rows.isEmpty) return null;
    return _decodeCredits(rows.single);
  }

  TmdbCredits _decodeCredits(Map<String, Object?> row) => TmdbCredits(
    cast: decodeJsonStringList(row['cast_names']),
    directors: decodeJsonStringList(row['director_names']),
  );

  Future<void> saveCredits(
    int tmdbId,
    bool isTv,
    String language,
    TmdbCredits credits,
  ) async {
    final Database db = await _db.database;
    await db.insert(
      'diary_tmdb_credits',
      <String, Object?>{
        'tmdb_id': tmdbId,
        'is_tv': isTv ? 1 : 0,
        'language': language,
        'cast_names': encodeJsonStringList(credits.cast),
        'director_names': encodeJsonStringList(credits.directors),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
