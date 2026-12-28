// Queue position + waiting-time estimation (pure functions).
//   Estimated wait = patients ahead x average consultation minutes
// "Ahead" = active patients (waiting/called) queued earlier, plus one if
// somebody is currently in consultation.
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';

class WaitTimeCalculator {
  static int compare(QueueEntry a, QueueEntry b) {
    final c = a.queuedAt.compareTo(b.queuedAt);
    return c != 0 ? c : a.id.compareTo(b.id); // id = tie-breaker
  }

  static bool _isActive(QueueEntry e) =>
      e.status == QueueStatus.waiting || e.status == QueueStatus.called;

  static List<QueueEntry> activeQueue(List<QueueEntry> entries) =>
      entries.where(_isActive).toList()..sort(compare);

  static bool _someoneInConsultation(List<QueueEntry> entries) =>
      entries.any((e) => e.status == QueueStatus.inConsultation);

  /// 1-based position among active patients, or null if not in the queue.
  static int? position(QueueEntry entry, List<QueueEntry> entries) {
    final index = activeQueue(entries).indexWhere((e) => e.id == entry.id);
    return index < 0 ? null : index + 1;
  }

  static int? estimateMinutes(
      QueueEntry entry, List<QueueEntry> entries, int avgMinutes) {
    final pos = position(entry, entries);
    if (pos == null) return null;
    final ahead = (pos - 1) + (_someoneInConsultation(entries) ? 1 : 0);
    return ahead * avgMinutes;
  }

  /// Estimate for a patient who would register right now.
  static int estimateForNewPatient(List<QueueEntry> entries, int avgMinutes) {
    final ahead = activeQueue(entries).length +
        (_someoneInConsultation(entries) ? 1 : 0);
    return ahead * avgMinutes;
  }
}
