// SQLite access for queue entries.
import 'package:sqflite/sqflite.dart';
import 'package:queuemate/core/constants/sync_status.dart';
import 'package:queuemate/core/database/database_helper.dart';
import 'package:queuemate/core/database/sync_queue_dao.dart';
import 'package:queuemate/core/services/conflict_resolver.dart';
import 'package:queuemate/core/services/data_change_notifier.dart';
import 'package:queuemate/features/queue/data/models/queue_entry_model.dart';
import 'package:queuemate/features/queue/domain/usecases/wait_time_calculator.dart';

class QueueLocalDataSource {
  QueueLocalDataSource(this._helper, this._changes);
  final DatabaseHelper _helper;
  final DataChangeNotifier _changes;

  /// One clinic day, sorted in queue order (sorted in Dart, not SQL, because
  /// ISO strings with/without fractions do not always sort correctly).
  Future<List<QueueEntryModel>> entriesForDate(String dateKey) async {
    final db = await _helper.database;
    final rows = await db
        .query('queue_entries', where: 'queueDate = ?', whereArgs: [dateKey]);
    return rows.map(QueueEntryModel.fromMap).toList()
      ..sort(WaitTimeCalculator.compare);
  }

  Future<List<QueueEntryModel>> history({String? dateKey}) async {
    final db = await _helper.database;
    final rows = dateKey == null
        ? await db.query('queue_entries')
        : await db.query('queue_entries',
            where: 'queueDate = ?', whereArgs: [dateKey]);
    return rows.map(QueueEntryModel.fromMap).toList()
      ..sort((a, b) => b.registeredAt.compareTo(a.registeredAt));
  }

  Future<QueueEntryModel?> getById(String id) async {
    final db = await _helper.database;
    final rows = await db.query('queue_entries',
        where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : QueueEntryModel.fromMap(rows.first);
  }

  /// Saves a user change and adds it to the outbox in ONE transaction.
  Future<void> saveUpdated(QueueEntryModel entry) async {
    final db = await _helper.database;
    await db.transaction((txn) async {
      await txn.update('queue_entries', entry.toMap(),
          where: 'id = ?', whereArgs: [entry.id]);
      await SyncQueueDao.enqueue(txn, 'queue_entry', entry.id);
    });
    _changes.localWrite();
  }

  Future<void> markSynced(String id, DateTime updatedAt) async {
    final db = await _helper.database;
    await db.update('queue_entries', {'syncStatus': SyncStatus.synced.name},
        where: 'id = ? AND updatedAt = ?',
        whereArgs: [id, updatedAt.toUtc().toIso8601String()]);
  }

  Future<void> markFailed(String id) async {
    final db = await _helper.database;
    await db.update('queue_entries', {'syncStatus': SyncStatus.failed.name},
        where: "id = ? AND syncStatus = 'pending'", whereArgs: [id]);
  }

  /// PULL merge: never overwrites un-uploaded local changes; otherwise the
  /// ConflictResolver decides. Returns true if the local table changed.
  Future<bool> mergeRemote(QueueEntryModel remote) async {
    final db = await _helper.database;
    final local = await getById(remote.id);
    if (local == null) {
      await db.insert('queue_entries', remote.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore);
      return true;
    }
    if (local.syncStatus != SyncStatus.synced) return false;
    final wins = ConflictResolver.remoteWins(
      localUpdatedAt: local.updatedAt,
      remoteUpdatedAt: remote.updatedAt,
      localStatus: local.status.name,
      remoteStatus: remote.status.name,
    );
    if (!wins) return false;
    await db.update('queue_entries', remote.toMap(),
        where: 'id = ?', whereArgs: [remote.id]);
    return true;
  }

  /// Applies a server copy that already won a conflict during PUSH.
  Future<void> overwrite(QueueEntryModel remote) async {
    final db = await _helper.database;
    await db.insert('queue_entries', remote.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
