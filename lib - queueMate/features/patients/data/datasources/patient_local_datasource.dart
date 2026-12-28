// SQLite access for patients (+ the atomic "register patient with token").
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:queuemate/core/constants/sync_status.dart';
import 'package:queuemate/core/database/database_helper.dart';
import 'package:queuemate/core/database/sync_queue_dao.dart';
import 'package:queuemate/core/services/conflict_resolver.dart';
import 'package:queuemate/core/services/data_change_notifier.dart';
import 'package:queuemate/core/utils/date_utils.dart';
import 'package:queuemate/features/patients/data/models/patient_model.dart';
import 'package:queuemate/features/patients/domain/usecases/token_formatter.dart';
import 'package:queuemate/features/queue/data/models/queue_entry_model.dart';
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';

class PatientLocalDataSource {
  PatientLocalDataSource(this._helper, this._changes);
  final DatabaseHelper _helper;
  final DataChangeNotifier _changes;
  static const _uuid = Uuid();

  /// ONE SQLite transaction does all of this, so a crash can never leave a
  /// half-registered patient or a skipped/reused token number:
  ///   1. increase today's counter  2. insert patient  3. insert queue entry
  ///   4. add both to the sync outbox
  Future<QueueEntryModel> registerWithToken({
    required String name,
    required int age,
    required String gender,
    String? contact,
    String? reason,
    required String prefix,
  }) async {
    final db = await _helper.database;
    final now = DateTime.now();
    final nowUtc = now.toUtc();
    final dateKey = AppDateUtils.dateKey(now);

    String? clean(String? v) =>
        (v == null || v.trim().isEmpty) ? null : v.trim();

    final entry = await db.transaction<QueueEntryModel>((txn) async {
      final rows = await txn.query('token_counters',
          where: 'queueDate = ?', whereArgs: [dateKey]);
      final last = rows.isEmpty ? 0 : rows.first['lastNumber'] as int;
      final next = last + 1;
      await txn.insert('token_counters', {'queueDate': dateKey, 'lastNumber': next},
          conflictAlgorithm: ConflictAlgorithm.replace);

      final patient = PatientModel(
        id: _uuid.v4(),
        name: name,
        age: age,
        gender: gender,
        contact: clean(contact),
        reason: clean(reason),
        createdAt: nowUtc,
        updatedAt: nowUtc,
        syncStatus: SyncStatus.pending,
      );
      final entry = QueueEntryModel(
        id: _uuid.v4(),
        patientId: patient.id,
        patientName: patient.name,
        tokenNumber: TokenFormatter.format(prefix, next),
        queueDate: dateKey,
        status: QueueStatus.waiting,
        registeredAt: nowUtc,
        queuedAt: nowUtc,
        updatedAt: nowUtc,
        syncStatus: SyncStatus.pending,
      );

      await txn.insert('patients', patient.toMap());
      await txn.insert('queue_entries', entry.toMap());
      await SyncQueueDao.enqueue(txn, 'patient', patient.id);
      await SyncQueueDao.enqueue(txn, 'queue_entry', entry.id);
      return entry;
    });

    _changes.localWrite();
    return entry;
  }

  Future<PatientModel?> getById(String id) async {
    final db = await _helper.database;
    final rows =
        await db.query('patients', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : PatientModel.fromMap(rows.first);
  }

  /// Marks the record as uploaded - but only if it was not edited meanwhile.
  Future<void> markSynced(String id, DateTime updatedAt) async {
    final db = await _helper.database;
    await db.update('patients', {'syncStatus': SyncStatus.synced.name},
        where: 'id = ? AND updatedAt = ?',
        whereArgs: [id, updatedAt.toUtc().toIso8601String()]);
  }

  Future<void> markFailed(String id) async {
    final db = await _helper.database;
    await db.update('patients', {'syncStatus': SyncStatus.failed.name},
        where: "id = ? AND syncStatus = 'pending'", whereArgs: [id]);
  }

  /// Applies a server copy during PULL. Never overwrites un-uploaded local
  /// changes. Returns true if the local table changed.
  Future<bool> mergeRemote(PatientModel remote) async {
    final db = await _helper.database;
    final local = await getById(remote.id);
    if (local == null) {
      await db.insert('patients', remote.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore);
      return true;
    }
    if (local.syncStatus != SyncStatus.synced) return false;
    if (!ConflictResolver.remoteWins(
        localUpdatedAt: local.updatedAt, remoteUpdatedAt: remote.updatedAt)) {
      return false;
    }
    await db.update('patients', remote.toMap(),
        where: 'id = ?', whereArgs: [remote.id]);
    return true;
  }

  /// Applies a server copy that already won a conflict during PUSH.
  Future<void> overwrite(PatientModel remote) async {
    final db = await _helper.database;
    await db.insert('patients', remote.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
