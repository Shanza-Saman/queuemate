// Contract for reading and updating queue entries.
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';

abstract class QueueRepository {
  /// Entries of one clinic day, already in queue order.
  Future<List<QueueEntry>> getEntriesForDate(String dateKey);

  /// All entries (newest first), optionally limited to one day.
  Future<List<QueueEntry>> getHistory({String? dateKey});

  Future<QueueEntry?> getEntry(String id);

  /// Saves an updated entry locally and queues it for upload.
  Future<void> updateEntry(QueueEntry entry);
}
