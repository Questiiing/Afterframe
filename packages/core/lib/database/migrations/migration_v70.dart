import 'package:sqflite_common/sqlite_api.dart';

import '../schema.dart';
import 'migration.dart';

/// Adds `watch_entries`: the per-viewing log that replaces the single
/// "completed" date — one row each time a title is watched.
class MigrationV70 extends Migration {
  @override
  int get version => 70;

  @override
  String get description =>
      'Diary: watch_entries + title_ratings tables';

  @override
  Future<void> migrate(Database db) async {
    await DatabaseSchema.createWatchEntriesTable(db);
    await DatabaseSchema.createTitleRatingsTable(db);
  }
}
