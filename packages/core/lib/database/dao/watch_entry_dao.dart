import 'package:sqflite_common/sqlite_api.dart';

import '../../models/watch_entry.dart';

/// DAO for `watch_entries` — one row per viewing.
class WatchEntryDao {
  const WatchEntryDao(this._getDatabase);

  final Future<Database> Function() _getDatabase;

  static const String _table = 'watch_entries';

  /// Viewings of one title, newest first (same day sorts by insertion).
  Future<List<WatchEntry>> forItem(int itemId) async {
    final Database db = await _getDatabase();
    final List<Map<String, dynamic>> rows = await db.query(
      _table,
      where: 'item_id = ?',
      whereArgs: <Object?>[itemId],
      orderBy: 'watched_on DESC, id DESC',
    );
    return rows.map(WatchEntry.fromDb).toList();
  }

  /// Every viewing, newest first.
  Future<List<WatchEntry>> all() async {
    final Database db = await _getDatabase();
    final List<Map<String, dynamic>> rows = await db.query(
      _table,
      orderBy: 'watched_on DESC, id DESC',
    );
    return rows.map(WatchEntry.fromDb).toList();
  }

  /// Viewings inside `[from, to]` inclusive, oldest first — the calendar feed.
  Future<List<WatchEntry>> between(DateTime from, DateTime to) async {
    final Database db = await _getDatabase();
    final List<Map<String, dynamic>> rows = await db.query(
      _table,
      where: 'watched_on BETWEEN ? AND ?',
      whereArgs: <Object?>[
        WatchEntry.dateKey(from),
        WatchEntry.dateKey(to),
      ],
      orderBy: 'watched_on ASC, id ASC',
    );
    return rows.map(WatchEntry.fromDb).toList();
  }

  /// Per-title aggregates for the cards, in one pass.
  Future<Map<int, WatchStats>> statsAll() async {
    final Database db = await _getDatabase();
    final List<Map<String, dynamic>> counts = await db.rawQuery(
      'SELECT item_id, COUNT(*) AS cnt, MAX(watched_on) AS last_on '
      'FROM $_table GROUP BY item_id',
    );
    if (counts.isEmpty) return const <int, WatchStats>{};

    // Latest rating per title: the entry on the newest day, then newest id.
    final List<Map<String, dynamic>> latest = await db.rawQuery(
      'SELECT w.item_id, w.rating FROM $_table w '
      'JOIN (SELECT item_id, MAX(watched_on) AS last_on FROM $_table '
      'GROUP BY item_id) m ON m.item_id = w.item_id AND m.last_on = w.watched_on '
      'WHERE w.id = (SELECT MAX(x.id) FROM $_table x '
      'WHERE x.item_id = w.item_id AND x.watched_on = w.watched_on)',
    );
    final Map<int, double?> latestRating = <int, double?>{
      for (final Map<String, dynamic> row in latest)
        row['item_id'] as int: (row['rating'] as num?)?.toDouble(),
    };

    return <int, WatchStats>{
      for (final Map<String, dynamic> row in counts)
        row['item_id'] as int: WatchStats(
          count: (row['cnt'] as num).toInt(),
          lastWatchedOn: DateTime.parse(row['last_on'] as String),
          lastRating: latestRating[row['item_id'] as int],
        ),
    };
  }

  Future<int> insert(WatchEntry entry) async {
    final Database db = await _getDatabase();
    return db.insert(_table, entry.toDb());
  }

  Future<void> update(WatchEntry entry) async {
    final Database db = await _getDatabase();
    await db.update(
      _table,
      entry.toDb(),
      where: 'id = ?',
      whereArgs: <Object?>[entry.id],
    );
  }

  Future<void> delete(int id) async {
    final Database db = await _getDatabase();
    await db.delete(_table, where: 'id = ?', whereArgs: <Object?>[id]);
  }

  /// Removing a title takes its viewings with it.
  Future<void> deleteForItem(int itemId) async {
    final Database db = await _getDatabase();
    await db.delete(_table, where: 'item_id = ?', whereArgs: <Object?>[itemId]);
  }
}
