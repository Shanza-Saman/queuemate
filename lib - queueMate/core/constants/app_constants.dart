// App-wide constants used by several layers.
class AppConstants {
  static const appName = 'QueueMate';
  static const defaultAvgMinutes = 10;
  static const minAvgMinutes = 1;
  static const maxAvgMinutes = 60;
  static const genders = ['Male', 'Female', 'Other'];

  // Every network call to Firebase is wrapped in this timeout so a dead
  // connection can never freeze the sync engine.
  static const networkTimeout = Duration(seconds: 12);

  static const estimateNote =
      'Waiting times are estimates based on the average consultation '
      'duration. They are not guaranteed consultation times.';
}
