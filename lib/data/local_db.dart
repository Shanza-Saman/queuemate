// =====================================================================
// DATA LAYER (1/2): LOCAL SQLITE DATABASE
// The whole app reads and writes ONLY this database. It also keeps the
// "outbox" (sync_queue) of changes that still have to be uploaded.
// Used by: AppState (UI logic) and SyncService (uploads/downloads).
// =====================================================================
import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:queuemate/domain/domain.dart';

class OutboxItem {
  final int id;
  final String type; // 'patient' | 'queue_entry' | 'clinic_config'
  final String entityId;
  const OutboxItem(this.id, this.type, this.entityId);
}

class LocalDb {
  LocalDb._();
  static final LocalDb instance = LocalDb._();

  static const kPrefix = 'device_prefix';
  static const kAvg = 'avg_minutes';
  static const kAvgAt = 'avg_updated_at';
  static const kPullPatients = 'last_pull_patients';
  static const kPullEntries = 'last_pull_entries';
  static const _uuid = Uuid();

  // Event bus: true = user changed data, false = sync merged server data.
  // AppState listens and reloads, so the UI updates automatically.
  final _changes = StreamController<bool>.broadcast();
  Stream<bool> get changes => _changes.stream;
  void notifyRemoteMerge() => _changes.add(false);

  Future<Database>? _opening;
  Future<Database> get db => _opening ??= _open();

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'queuemate.db');
    return openDatabase(path, version: 1, onCreate: (db, v) async {
      await db.execute('''CREATE TABLE patients (
        id TEXT PRIMARY KEY, name TEXT NOT NULL, age INTEGER NOT NULL,
        gender TEXT NOT NULL, contact TEXT, reason TEXT,
        createdAt TEXT NOT NULL, updatedAt TEXT NOT NULL,
        syncStatus TEXT NOT NULL DEFAULT 'pending')''');
      await db.execute('''CREATE TABLE queue_entries (
        id TEXT PRIMARY KEY, patientId TEXT NOT NULL, patientName TEXT NOT NULL,
        tokenNumber TEXT NOT NULL, queueDate TEXT NOT NULL, status TEXT NOT NULL,
        registeredAt TEXT NOT NULL, queuedAt TEXT NOT NULL,
        calledAt TEXT, startedAt TEXT, completedAt TEXT,
        updatedAt TEXT NOT NULL, syncStatus TEXT NOT NULL DEFAULT 'pending')''');
      // duplicate-token protection
      await db.execute(
          'CREATE UNIQUE INDEX idx_token ON queue_entries(queueDate, tokenNumber)');
      await db.execute('''CREATE TABLE sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT, entityType TEXT NOT NULL,
        entityId TEXT NOT NULL, operation TEXT NOT NULL, createdAt TEXT NOT NULL,
        retryCount INTEGER NOT NULL DEFAULT 0, lastError TEXT)''');
      await db.execute(
          'CREATE UNIQUE INDEX idx_outbox ON sync_queue(entityType, entityId)');
      await db.execute('''CREATE TABLE token_counters (
        queueDate TEXT PRIMARY KEY, lastNumber INTEGER NOT NULL)''');
      await db.execute(
          'CREATE TABLE app_settings (name TEXT PRIMARY KEY, value TEXT)');
    });
  }

  // ------------------------------ settings ------------------------------
  Future<String?> getSetting(String name, {DatabaseExecutor? ex}) async {
    final d = ex ?? await db;
    final rows = await d.query('app_settings',
        where: 'name = ?', whereArgs: [name], limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> setSetting(String name, String value, {DatabaseExecutor? ex}) async {
    final d = ex ?? await db;
    await d.insert('app_settings', {'name': name, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> avgMinutes() async =>
      int.tryParse(await getSetting(kAvg) ?? '') ?? kDefaultAvg;

  Future<void> saveAvgMinutes(int minutes) async {
    final d = await db;
    await d.transaction((txn) async {
      await setSetting(kAvg, '$minutes', ex: txn);
      await setSetting(kAvgAt, DateTime.now().toUtc().toIso8601String(), ex: txn);
      await _enqueue(txn, 'clinic_config', 'main');
    });
    _changes.add(true);
  }

  // ------------------------------- outbox -------------------------------
  /// REPLACE gives a new row id, so an upload that is already in flight can
  /// never delete the row of a newer change.
  static Future<void> _enqueue(DatabaseExecutor ex, String type, String id) =>
      ex.insert(
        'sync_queue',
        {
          'entityType': type,
          'entityId': id,
          'operation': 'upsert',
          'createdAt': DateTime.now().toUtc().toIso8601String(),
          'retryCount': 0,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<List<OutboxItem>> outbox() async {
    final d = await db;
    final rows = await d.query('sync_queue', orderBy: 'id ASC');
    return rows
        .map((r) => OutboxItem(
            r['id'] as int, r['entityType'] as String, r['entityId'] as String))
        .toList();
  }

  Future<void> removeOutbox(int id) async {
    final d = await db;
    await d.delete('sync_queue', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> failOutbox(int id, String error) async {
    final d = await db;
    await d.rawUpdate(
        'UPDATE sync_queue SET retryCount = retryCount + 1, lastError = ? WHERE id = ?',
        [error, id]);
  }

  Future<int> pendingCount() async {
    final d = await db;
    return Sqflite.firstIntValue(
            await d.rawQuery('SELECT COUNT(*) FROM sync_queue')) ??
        0;
  }

  // ---------------------------- registration ----------------------------
  /// ONE transaction: bump today's counter, insert patient, insert queue
  /// entry, add both to the outbox. A crash can never skip/reuse a token.
  Future<QueueEntry> registerPatient({
    required String name,
    required int age,
    required String gender,
    String? contact,
    String? reason,
    required String prefix,
  }) async {
    final d = await db;
    final now = DateTime.now();
    final nowUtc = now.toUtc();
    final dateKey = Fmt.dateKey(now);
    String? clean(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();

    final entry = await d.transaction<QueueEntry>((txn) async {
      final rows = await txn
          .query('token_counters', where: 'queueDate = ?', whereArgs: [dateKey]);
      final next = (rows.isEmpty ? 0 : rows.first['lastNumber'] as int) + 1;
      await txn.insert('token_counters', {'queueDate': dateKey, 'lastNumber': next},
          conflictAlgorithm: ConflictAlgorithm.replace);

      final patient = Patient(
        id: _uuid.v4(),
        name: name,
        age: age,
        gender: gender,
        contact: clean(contact),
        reason: clean(reason),
        createdAt: nowUtc,
        updatedAt: nowUtc,
        syncStatus: kPending,
      );
      final entry = QueueEntry(
        id: _uuid.v4(),
        patientId: patient.id,
        patientName: patient.name,
        tokenNumber: Rules.token(prefix, next),
        queueDate: dateKey,
        status: QueueStatus.waiting,
        registeredAt: nowUtc,
        queuedAt: nowUtc,
        updatedAt: nowUtc,
        syncStatus: kPending,
      );
      await txn.insert('patients', patient.toMap());
      await txn.insert('queue_entries', entry.toMap());
      await _enqueue(txn, 'patient', patient.id);
      await _enqueue(txn, 'queue_entry', entry.id);
      return entry;
    });
    _changes.add(true);
    return entry;
  }

  // ------------------------------- queries ------------------------------
  /// Sorted in Dart (not SQL) so ISO strings with/without fractions are safe.
  Future<List<QueueEntry>> entriesForDate(String dateKey) async {
    final d = await db;
    final rows = await d
        .query('queue_entries', where: 'queueDate = ?', whereArgs: [dateKey]);
    return rows.map((r) => QueueEntry.fromMap(r)).toList()..sort(Rules.compare);
  }

  Future<List<QueueEntry>> history({String? dateKey}) async {
    final d = await db;
    final rows = dateKey == null
        ? await d.query('queue_entries')
        : await d.query('queue_entries', where: 'queueDate = ?', whereArgs: [dateKey]);
    return rows.map((r) => QueueEntry.fromMap(r)).toList()
      ..sort((a, b) => b.registeredAt.compareTo(a.registeredAt));
  }

  Future<QueueEntry?> entry(String id) async {
    final d = await db;
    final rows =
        await d.query('queue_entries', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : QueueEntry.fromMap(rows.first);
  }

  Future<Patient?> patient(String id) async {
    final d = await db;
    final rows =
        await d.query('patients', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Patient.fromMap(rows.first);
  }

  /// Saves a status change + outbox row in one transaction.
  Future<void> saveEntry(QueueEntry e) async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.update('queue_entries', e.toMap(), where: 'id = ?', whereArgs: [e.id]);
      await _enqueue(txn, 'queue_entry', e.id);
    });
    _changes.add(true);
  }

  // --------------------------- sync helpers -----------------------------
  /// Marks uploaded - only if the record was not edited during the upload.
  Future<void> markSynced(String table, String id, DateTime updatedAt) async {
    final d = await db;
    await d.update(table, {'syncStatus': kSynced},
        where: 'id = ? AND updatedAt = ?',
        whereArgs: [id, updatedAt.toUtc().toIso8601String()]);
  }

  Future<void> markFailed(String table, String id) async {
    final d = await db;
    await d.update(table, {'syncStatus': kFailed},
        where: "id = ? AND syncStatus = 'pending'", whereArgs: [id]);
  }

  /// PULL merge. Never overwrites un-uploaded local changes. True = changed.
  Future<bool> mergePatient(Patient remote) async {
    final d = await db;
    final local = await patient(remote.id);
    if (local == null) {
      await d.insert('patients', remote.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore);
      return true;
    }
    if (local.syncStatus != kSynced) return false;
    if (!Rules.remoteWins(
        localUpdatedAt: local.updatedAt, remoteUpdatedAt: remote.updatedAt)) {
      return false;
    }
    await d.update('patients', remote.toMap(), where: 'id = ?', whereArgs: [remote.id]);
    return true;
  }

  Future<bool> mergeEntry(QueueEntry remote) async {
    final d = await db;
    final local = await entry(remote.id);
    if (local == null) {
      await d.insert('queue_entries', remote.toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore);
      return true;
    }
    if (local.syncStatus != kSynced) return false;
    final wins = Rules.remoteWins(
      localUpdatedAt: local.updatedAt,
      remoteUpdatedAt: remote.updatedAt,
      localStatus: local.status.name,
      remoteStatus: remote.status.name,
    );
    if (!wins) return false;
    await d.update('queue_entries', remote.toMap(),
        where: 'id = ?', whereArgs: [remote.id]);
    return true;
  }

  /// Applies a server copy that already won a conflict during PUSH.
  Future<void> overwritePatient(Patient p) async => (await db)
      .insert('patients', p.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> overwriteEntry(QueueEntry e) async => (await db).insert(
      'queue_entries', e.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace);
}
