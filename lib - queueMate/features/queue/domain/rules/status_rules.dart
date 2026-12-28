// Allowed status transitions:
//   waiting -> called -> inConsultation -> completed
//   waiting/called -> skipped -> waiting
// Anything else (e.g. waiting -> completed) is rejected.
import 'package:queuemate/core/errors/failures.dart';
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';

class StatusRules {
  static const Map<QueueStatus, Set<QueueStatus>> _allowed = {
    QueueStatus.waiting: {QueueStatus.called, QueueStatus.skipped},
    QueueStatus.called: {QueueStatus.inConsultation, QueueStatus.skipped},
    QueueStatus.inConsultation: {QueueStatus.completed},
    QueueStatus.skipped: {QueueStatus.waiting},
    QueueStatus.completed: {},
  };

  static bool canTransition(QueueStatus from, QueueStatus to) =>
      _allowed[from]!.contains(to);

  static void validate(QueueStatus from, QueueStatus to) {
    if (!canTransition(from, to)) {
      throw InvalidTransitionException(
          'A patient who is "${from.name}" cannot be changed to "${to.name}".');
    }
  }
}
