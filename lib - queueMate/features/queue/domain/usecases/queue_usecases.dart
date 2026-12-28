// All queue-related use cases. They hold the business rules; the UI only
// calls them, and the repository only stores the result.
import 'package:queuemate/core/errors/failures.dart';
import 'package:queuemate/core/utils/date_utils.dart';
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';
import 'package:queuemate/features/queue/domain/repositories/queue_repository.dart';
import 'package:queuemate/features/queue/domain/rules/status_rules.dart';

class GetQueueForDate {
  GetQueueForDate(this._repo);
  final QueueRepository _repo;
  Future<List<QueueEntry>> call(String dateKey) => _repo.getEntriesForDate(dateKey);
}

class GetHistory {
  GetHistory(this._repo);
  final QueueRepository _repo;
  Future<List<QueueEntry>> call({String? dateKey}) =>
      _repo.getHistory(dateKey: dateKey);
}

class GetQueueEntry {
  GetQueueEntry(this._repo);
  final QueueRepository _repo;
  Future<QueueEntry?> call(String id) => _repo.getEntry(id);
}

/// Call Next Patient: picks the first waiting patient in queue order.
class CallNextPatient {
  CallNextPatient(this._repo);
  final QueueRepository _repo;

  Future<QueueEntry> call() async {
    final entries = await _repo.getEntriesForDate(AppDateUtils.todayKey());
    if (entries.any((e) => e.status == QueueStatus.called)) {
      throw const AppException(
          'A patient has already been called. Start or skip that patient first.');
    }
    final waiting =
        entries.where((e) => e.status == QueueStatus.waiting).toList();
    if (waiting.isEmpty) {
      throw const AppException('No patients are waiting.');
    }
    // `entries` is already in queue order, so the first one is next.
    final next = waiting.first;
    StatusRules.validate(next.status, QueueStatus.called);
    final updated = next.withStatus(QueueStatus.called, DateTime.now().toUtc());
    await _repo.updateEntry(updated);
    return updated;
  }
}

/// Base class for the simple "move entry X to status Y" actions.
abstract class StatusChangeUseCase {
  StatusChangeUseCase(this.repository);
  final QueueRepository repository;

  QueueStatus get target;

  /// Extra business rules (optional).
  Future<void> checkBusinessRules(QueueEntry entry) async {}

  Future<QueueEntry> call(String entryId) async {
    final entry = await repository.getEntry(entryId);
    if (entry == null) throw const AppException('Queue entry not found.');
    StatusRules.validate(entry.status, target); // blocks invalid transitions
    await checkBusinessRules(entry);
    final updated = entry.withStatus(target, DateTime.now().toUtc());
    await repository.updateEntry(updated);
    return updated;
  }
}

class StartConsultation extends StatusChangeUseCase {
  StartConsultation(super.repository);
  @override
  QueueStatus get target => QueueStatus.inConsultation;

  @override
  Future<void> checkBusinessRules(QueueEntry entry) async {
    // Single doctor: only one consultation at a time.
    final entries = await repository.getEntriesForDate(entry.queueDate);
    final busy = entries.any(
        (e) => e.status == QueueStatus.inConsultation && e.id != entry.id);
    if (busy) {
      throw const AppException(
          'Another consultation is in progress. Complete it first.');
    }
  }
}

class CompleteConsultation extends StatusChangeUseCase {
  CompleteConsultation(super.repository);
  @override
  QueueStatus get target => QueueStatus.completed;
}

class SkipPatient extends StatusChangeUseCase {
  SkipPatient(super.repository);
  @override
  QueueStatus get target => QueueStatus.skipped;
}

class ReturnToQueue extends StatusChangeUseCase {
  ReturnToQueue(super.repository);
  @override
  QueueStatus get target => QueueStatus.waiting;
}
