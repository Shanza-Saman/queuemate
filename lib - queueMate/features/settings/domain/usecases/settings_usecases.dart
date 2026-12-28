// Use cases for the configurable average consultation duration.
import 'package:queuemate/core/constants/app_constants.dart';
import 'package:queuemate/core/errors/failures.dart';
import 'package:queuemate/features/settings/domain/repositories/settings_repository.dart';

class GetAverageDuration {
  GetAverageDuration(this._repo);
  final SettingsRepository _repo;
  Future<int> call() => _repo.getAverageMinutes();
}

class SetAverageDuration {
  SetAverageDuration(this._repo);
  final SettingsRepository _repo;

  Future<void> call(int minutes) {
    if (minutes < AppConstants.minAvgMinutes ||
        minutes > AppConstants.maxAvgMinutes) {
      throw ValidationException(
          'Duration must be between ${AppConstants.minAvgMinutes} and '
          '${AppConstants.maxAvgMinutes} minutes.');
    }
    return _repo.setAverageMinutes(minutes);
  }
}
