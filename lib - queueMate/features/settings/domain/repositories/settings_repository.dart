// Contract for clinic settings (average consultation duration).
abstract class SettingsRepository {
  Future<int> getAverageMinutes();
  Future<void> setAverageMinutes(int minutes);
}
