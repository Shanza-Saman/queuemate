// The "outbox": a list of local records that still have to be uploaded.
import 'package:sqflite/sqflite.dart';
import 'package:queuemate/core/database/database_helper.dart';

class SyncItem {
  final int id;
  final String entityType; // 'patient' | 'queue_entry' | 'clinic_config'
  final String entityId;
  final int retryCount;
  const SyncItem(this.id, this.entityType, this.entityId, this.retryCount);
}

class SyncQueueDao {
  SyncQueueDao(this._helper);
  final DatabaseHelper _helper;

  /// Static so it can run INSIDE another transaction (same `txn`), which keeps
  /// "save record" and "add to outbox" atomic.
  /// REPLACE gives the row a new id, so if a record changes while an upload is
  /// in flight, the old upload cannot delete the newer outbox row.
  static Future<void> enqueue(
      DatabaseExecutor db, String entityType, String entityId) async {
    await db.insert(
      'sync_queue',
      {
        'entityType': entityType,
        'entityId': entityId,
        'operation': 'upsert',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'retryCount': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<SyncItem>> all() async {
    final db = await _helper.database;
    final rows = await db.query('sync_queue', orderBy: 'id ASC');
    return rows
        .map((r) => SyncItem(r['id'] as int, r['entityType'] as String,
            r['entityId'] as String, r['retryCount'] as int))
        .toList();
  }

  Future<int> remove(int id) async {
    final db = await _helper.database;
    return db.delete('sync_queue', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> markFailed(int id, String error) async {
    final db = await _helper.database;
    await db.rawUpdate(
        'UPDATE sync_queue SET retryCount = retryCount + 1, lastError = ? WHERE id = ?',
        [error, id]);
  }

  Future<int> count() async {
    final db = await _helper.database;
    return Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM sync_queue')) ??
        0;
  }
}
