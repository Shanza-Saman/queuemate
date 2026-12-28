// Implements SettingsRepository with SQLite.
import 'package:queuemate/features/settings/data/datasources/settings_local_datasource.dart';
import 'package:queuemate/features/settings/domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  SettingsRepositoryImpl(this._local);
  final SettingsLocalDataSource _local;

  @override
  Future<int> getAverageMinutes() => _local.getAverageMinutes();

  @override
  Future<void> setAverageMinutes(int minutes) => _local.setAverageMinutes(minutes);
}
