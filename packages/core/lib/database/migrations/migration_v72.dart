import 'package:sqflite_common/sqlite_api.dart';

import 'migration.dart';

class MigrationV72 extends Migration {
  @override
  int get version => 72;

  @override
  String get description => 'Store editable primary and secondary diary genres';

  @override
  Future<void> migrate(Database db) => db.execute('''
    CREATE TABLE diary_genre_overrides (
      item_id INTEGER PRIMARY KEY REFERENCES collection_items(id) ON DELETE CASCADE,
      primary_genres TEXT NOT NULL,
      secondary_genres TEXT NOT NULL
    )
  ''');
}
