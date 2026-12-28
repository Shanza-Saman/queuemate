// Domain entity: one visit in the queue.
// NOTE: there is NO queue-position field. Position is calculated from the
// list (see WaitTimeCalculator) so it can never become stale or duplicated.
import 'package:queuemate/core/constants/sync_status.dart';

enum QueueStatus {
  waiting,
  called,
  inConsultation,
  completed,
  skipped;

  static QueueStatus fromName(String? name) => QueueStatus.values.firstWhere(
        (e) => e.name == name,
        orElse: () => QueueStatus.waiting,
      );
}

class QueueEntry {
  final String id; // UUID, real identity
  final String patientId;
  final String patientName; // copied here so lists need no join
  final String tokenNumber; // display label e.g. A-003
  final String queueDate; // yyyy-MM-dd
  final QueueStatus status;
  final DateTime registeredAt;
  final DateTime queuedAt; // queue ordering time (changes when returned to queue)
  final DateTime? calledAt;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final DateTime updatedAt;
  final SyncStatus syncStatus;

  const QueueEntry({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.tokenNumber,
    required this.queueDate,
    required this.status,
    required this.registeredAt,
    required this.queuedAt,
    this.calledAt,
    this.startedAt,
    this.completedAt,
    required this.updatedAt,
    required this.syncStatus,
  });

  /// Returns a copy with the new status and the right timestamps.
  /// The copy is marked `pending` so it will be uploaded.
  QueueEntry withStatus(QueueStatus newStatus, DateTime now) => QueueEntry(
        id: id,
        patientId: patientId,
        patientName: patientName,
        tokenNumber: tokenNumber,
        queueDate: queueDate,
        status: newStatus,
        registeredAt: registeredAt,
        // A skipped patient who returns goes to the BACK of the queue.
        queuedAt: newStatus == QueueStatus.waiting ? now : queuedAt,
        calledAt: newStatus == QueueStatus.called ? now : calledAt,
        startedAt: newStatus == QueueStatus.inConsultation ? now : startedAt,
        completedAt: newStatus == QueueStatus.completed ? now : completedAt,
        updatedAt: now,
        syncStatus: SyncStatus.pending,
      );
}
