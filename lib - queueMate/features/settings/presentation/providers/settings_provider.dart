// UI state for the Settings screen (average consultation duration).
import 'package:flutter/foundation.dart';
import 'package:queuemate/core/constants/app_constants.dart';
import 'package:queuemate/core/errors/failures.dart';
import 'package:queuemate/features/settings/domain/usecases/settings_usecases.dart';

class SettingsProvider extends ChangeNotifier {
  SettingsProvider({required this.getAverage, required this.setAverage}) {
    load();
  }
  final GetAverageDuration getAverage;
  final SetAverageDuration setAverage;

  int avgMinutes = AppConstants.defaultAvgMinutes;
  bool isLoading = true;

  Future<void> load() async {
    avgMinutes = await getAverage();
    isLoading = false;
    notifyListeners();
  }

  /// Returns null on success or an error message.
  Future<String?> save(int minutes) async {
    try {
      await setAverage(minutes);
      avgMinutes = minutes;
      notifyListeners();
      return null;
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return 'Could not save the setting.';
    }
  }
}
