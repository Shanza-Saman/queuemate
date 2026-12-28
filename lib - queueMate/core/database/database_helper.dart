// Creates and opens the local SQLite database (queuemate.db).
// Every feature's local data source gets its Database from here.
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  // Caching the Future (not the Database) prevents opening twice if two
  // callers ask at the same moment.
  Future<Database>? _opening;
  Future<Database> get database => _opening ??= _open();

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'queuemate.db');
    return openDatabase(path, version: 1, onCreate: _onCreate);
  }

  Future<void> _onCreate(Database db, int version) async {
    // Patients: personal details only (no medical records).
    await db.execute('''
      CREATE TABLE patients (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        age INTEGER NOT NULL,
        gender TEXT NOT NULL,
        contact TEXT,
        reason TEXT,
        createdAt TEXT NOT NULL,
        updatedAt TEXT NOT NULL,
        syncStatus TEXT NOT NULL DEFAULT 'pending'
      )
    ''');

    // Queue entries: one per patient visit. tokenNumber is only a label,
    // `id` (UUID) is the real identity. queuePosition is NOT stored.
    await db.execute('''
      CREATE TABLE queue_entries (
        id TEXT PRIMARY KEY,
        patientId TEXT NOT NULL,
        patientName TEXT NOT NULL,
        tokenNumber TEXT NOT NULL,
        queueDate TEXT NOT NULL,
        status TEXT NOT NULL,
        registeredAt TEXT NOT NULL,
        queuedAt TEXT NOT NULL,
        calledAt TEXT,
        startedAt TEXT,
        completedAt TEXT,
        updatedAt TEXT NOT NULL,
        syncStatus TEXT NOT NULL DEFAULT 'pending'
      )
    ''');
    // Duplicate-token protection.
    await db.execute(
        'CREATE UNIQUE INDEX idx_entries_token ON queue_entries(queueDate, tokenNumber)');
    await db.execute(
        'CREATE INDEX idx_entries_date_status ON queue_entries(queueDate, status)');

    // Outbox of changes waiting to be uploaded. One row per entity
    // (unique index) - re-queuing the same entity replaces the old row.
    await db.execute('''
      CREATE TABLE sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entityType TEXT NOT NULL,
        entityId TEXT NOT NULL,
        operation TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        retryCount INTEGER NOT NULL DEFAULT 0,
        lastError TEXT
      )
    ''');
    await db.execute(
        'CREATE UNIQUE INDEX idx_sync_entity ON sync_queue(entityType, entityId)');

    // Last token number issued on this device for each day.
    await db.execute('''
      CREATE TABLE token_counters (
        queueDate TEXT PRIMARY KEY,
        lastNumber INTEGER NOT NULL
      )
    ''');

    // Small key/value store: device prefix, average minutes, last pull times.
    await db.execute('''
      CREATE TABLE app_settings (
        name TEXT PRIMARY KEY,
        value TEXT
      )
    ''');
  }
}
