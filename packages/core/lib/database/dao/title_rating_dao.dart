import 'package:sqflite_common/sqlite_api.dart';

import '../../models/title_rating.dart';
import '../sparse_upsert.dart';

/// DAO for `title_ratings` — the 豆瓣 / IMDb cache behind the card badges.
class TitleRatingDao {
  const TitleRatingDao(this._getDatabase);

  final Future<Database> Function() _getDatabase;

  static const String _table = 'title_ratings';

  Future<TitleRating?> get(int itemId) async {
    final Database db = await _getDatabase();
    final List<Map<String, dynamic>> rows = await db.query(
      _table,
      where: 'item_id = ?',
      whereArgs: <Object?>[itemId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return TitleRating.fromDb(rows.first);
  }

  /// Every cached row, keyed by item — the card grid reads this in one go.
  Future<Map<int, TitleRating>> all() async {
    final Database db = await _getDatabase();
    final List<Map<String, dynamic>> rows = await db.query(_table);
    return <int, TitleRating>{
      for (final Map<String, dynamic> row in rows)
        row['item_id'] as int: TitleRating.fromDb(row),
    };
  }

  Future<void> upsert(TitleRating rating) async {
    final Database db = await _getDatabase();
    await db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> items = await txn.query(
        'collection_items',
        columns: <String>['id'],
        where: 'id = ?',
        whereArgs: <Object?>[rating.itemId],
      );
      if (items.isEmpty) return;
      final ({String sql, List<Object?> args}) upsert = buildPreservingUpsert(
        table: _table,
        row: rating.toDb(),
        conflictKey: <String>['item_id'],
        preserveWhenNull: <String>{
          'douban_id',
          'douban_rating',
          'imdb_id',
          'imdb_rating',
          'attempted_at',
        },
      );
      await txn.rawInsert(upsert.sql, upsert.args);
    });
  }

  Future<void> deleteForItem(int itemId) async {
    final Database db = await _getDatabase();
    await db.delete(_table, where: 'item_id = ?', whereArgs: <Object?>[itemId]);
  }
}
