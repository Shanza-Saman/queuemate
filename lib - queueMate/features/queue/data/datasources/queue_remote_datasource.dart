// Firestore access for the `queue_entries` collection.
import 'package:queuemate/core/database/remote_store.dart';
import 'package:queuemate/core/services/conflict_resolver.dart';
import 'package:queuemate/features/queue/data/models/queue_entry_model.dart';

class QueueRemoteDataSource {
  QueueRemoteDataSource(this._store);
  final RemoteStore _store;
  static const collection = 'queue_entries';

  /// Returns null when uploaded, or the server copy if it wins the conflict.
  Future<QueueEntryModel?> pushIfNewer(QueueEntryModel local) async {
    final winner = await _store.pushIfNewer(
      collection: collection,
      id: local.id,
      data: local.toFirestore(),
      remoteWins: (r) => ConflictResolver.remoteWins(
        localUpdatedAt: local.updatedAt,
        remoteUpdatedAt: DateTime.parse(r['updatedAt'] as String),
        localStatus: local.status.name,
        remoteStatus: r['status'] as String?,
      ),
    );
    return winner == null ? null : QueueEntryModel.fromFirestore(winner);
  }

  Future<PullResult<QueueEntryModel>> pullSince(DateTime? since) =>
      _store.pullSince(collection, since, QueueEntryModel.fromFirestore);
}
