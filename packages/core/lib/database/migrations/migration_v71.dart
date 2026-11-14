import 'package:sqflite_common/sqlite_api.dart';

import 'migration.dart';

class MigrationV71 extends Migration {
  @override
  int get version => 71;

  @override
  String get description => 'Cache diary credits and rating attempts';

  @override
  Future<void> migrate(Database db) async {
    await db.execute('''
      CREATE TABLE diary_tmdb_credits (
        tmdb_id INTEGER NOT NULL,
        is_tv INTEGER NOT NULL,
        language TEXT NOT NULL,
        cast_names TEXT,
        director_names TEXT,
        PRIMARY KEY (tmdb_id, is_tv, language)
      )
    ''');
    await db.execute(
      'ALTER TABLE title_ratings ADD COLUMN attempted_at INTEGER',
    );
  }
}
