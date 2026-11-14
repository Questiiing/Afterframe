import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../../../core/database/database_service.dart';

/// Outcome of one backup, mirroring what the settings row needs to show.
class DiaryBackupResult {
  const DiaryBackupResult.success(this.filePath, {required this.entryCount})
      : error = null;

  const DiaryBackupResult.failure(this.error)
      : filePath = null,
        entryCount = 0;

  final String? filePath;

  final String? error;

  final int entryCount;

  bool get success => filePath != null;
}

/// The whole diary lives in one SQLite file, so a backup is a file copy —
/// no import/export pipeline, no format to keep in sync.
class DiaryBackupService {
  DiaryBackupService(this._db);

  final DatabaseService _db;

  Future<DiaryBackupResult> createBackup() async {
    try {
      final Database db = await _db.database;
      final Directory documents = await getApplicationDocumentsDirectory();
      final Directory target = Directory(p.join(documents.path, '余帧备份'));
      await target.create(recursive: true);

      final DateTime now = DateTime.now();
      final String stamp = '${now.year}'
          '${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}-'
          '${now.hour.toString().padLeft(2, '0')}'
          '${now.minute.toString().padLeft(2, '0')}';
      final File copy = await File(db.path)
          .copy(p.join(target.path, 'afterframe-$stamp.db'));

      final int entries = (await _db.watchEntryDao.all()).length;
      return DiaryBackupResult.success(copy.path, entryCount: entries);
    } catch (error) {
      return DiaryBackupResult.failure('备份失败：$error');
    }
  }
}

final Provider<DiaryBackupService> diaryBackupServiceProvider =
    Provider<DiaryBackupService>((Ref ref) {
  return DiaryBackupService(ref.watch(databaseServiceProvider));
});
