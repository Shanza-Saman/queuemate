// Stores the average consultation duration in SQLite and queues it for upload.
import 'package:queuemate/core/constants/app_constants.dart';
import 'package:queuemate/core/database/app_settings_dao.dart';
import 'package:queuemate/core/database/database_helper.dart';
import 'package:queuemate/core/database/sync_queue_dao.dart';
import 'package:queuemate/core/services/data_change_notifier.dart';

class SettingsLocalDataSource {
  SettingsLocalDataSource(this._helper, this._dao, this._changes);
  final DatabaseHelper _helper;
  final AppSettingsDao _dao;
  final DataChangeNotifier _changes;

  Future<int> getAverageMinutes() async {
    final v = await _dao.get(AppSettingsDao.keyAvgMinutes);
    return int.tryParse(v ?? '') ?? AppConstants.defaultAvgMinutes;
  }

  Future<void> setAverageMinutes(int minutes) async {
    final db = await _helper.database;
    await db.transaction((txn) async {
      await _dao.set(AppSettingsDao.keyAvgMinutes, '$minutes', executor: txn);
      await _dao.set(AppSettingsDao.keyAvgUpdatedAt,
          DateTime.now().toUtc().toIso8601String(),
          executor: txn);
      await SyncQueueDao.enqueue(txn, 'clinic_config', 'main');
    });
    _changes.localWrite();
  }
}
