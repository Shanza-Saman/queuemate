// Implements the domain's QueueRepository using SQLite.
import 'package:queuemate/features/queue/data/datasources/queue_local_datasource.dart';
import 'package:queuemate/features/queue/data/models/queue_entry_model.dart';
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';
import 'package:queuemate/features/queue/domain/repositories/queue_repository.dart';

class QueueRepositoryImpl implements QueueRepository {
  QueueRepositoryImpl(this._local);
  final QueueLocalDataSource _local;

  @override
  Future<List<QueueEntry>> getEntriesForDate(String dateKey) =>
      _local.entriesForDate(dateKey);

  @override
  Future<List<QueueEntry>> getHistory({String? dateKey}) =>
      _local.history(dateKey: dateKey);

  @override
  Future<QueueEntry?> getEntry(String id) => _local.getById(id);

  @override
  Future<void> updateEntry(QueueEntry entry) =>
      _local.saveUpdated(QueueEntryModel.fromEntity(entry));
}
