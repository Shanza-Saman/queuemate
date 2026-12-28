// Reads / writes the key-value `app_settings` table.
import 'package:sqflite/sqflite.dart';
import 'package:queuemate/core/database/database_helper.dart';

class AppSettingsDao {
  AppSettingsDao(this._helper);
  final DatabaseHelper _helper;

  static const keyDevicePrefix = 'device_prefix';
  static const keyAvgMinutes = 'avg_minutes';
  static const keyAvgUpdatedAt = 'avg_updated_at';
  static const keyLastPullPatients = 'last_pull_patients';
  static const keyLastPullEntries = 'last_pull_entries';

  Future<String?> get(String name, {DatabaseExecutor? executor}) async {
    final db = executor ?? await _helper.database;
    final rows = await db.query('app_settings',
        where: 'name = ?', whereArgs: [name], limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> set(String name, String value, {DatabaseExecutor? executor}) async {
    final db = executor ?? await _helper.database;
    await db.insert('app_settings', {'name': name, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
