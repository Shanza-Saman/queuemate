// Thin helper around Firestore used by the feature remote data sources.
// Offline persistence is switched OFF in main.dart, so our own SQLite sync
// engine is the only offline mechanism. Every call has a timeout.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:queuemate/core/constants/app_constants.dart';

class PullResult<T> {
  final List<T> items;
  final DateTime? latest; // newest serverUpdatedAt seen
  const PullResult(this.items, this.latest);
}

class RemoteStore {
  RemoteStore(this._fs);
  final FirebaseFirestore _fs;

  /// Idempotent upload. Document id = record UUID, so retrying can never
  /// create a duplicate. Inside a transaction we look at the server copy:
  /// if it wins the conflict we do NOT overwrite it and return it instead.
  Future<Map<String, dynamic>?> pushIfNewer({
    required String collection,
    required String id,
    required Map<String, dynamic> data,
    required bool Function(Map<String, dynamic> remote) remoteWins,
  }) {
    final ref = _fs.collection(collection).doc(id);
    return _fs.runTransaction<Map<String, dynamic>?>((tx) async {
      final snap = await tx.get(ref);
      if (snap.exists) {
        final remote = snap.data()!;
        if (remoteWins(remote)) return remote;
      }
      tx.set(ref, data);
      return null;
    }).timeout(AppConstants.networkTimeout);
  }

  /// Downloads documents whose serverUpdatedAt is newer than [since].
  Future<PullResult<T>> pullSince<T>(
    String collection,
    DateTime? since,
    T Function(Map<String, dynamic> data) parse,
  ) async {
    Query<Map<String, dynamic>> q =
        _fs.collection(collection).orderBy('serverUpdatedAt');
    if (since != null) {
      q = q.where('serverUpdatedAt', isGreaterThan: Timestamp.fromDate(since));
    }
    final snap = await q.get().timeout(AppConstants.networkTimeout);
    DateTime? latest;
    final items = <T>[];
    for (final doc in snap.docs) {
      final data = doc.data();
      final ts = data['serverUpdatedAt'];
      if (ts is Timestamp) {
        final d = ts.toDate().toUtc();
        if (latest == null || d.isAfter(latest)) latest = d;
      }
      try {
        items.add(parse(data));
      } catch (_) {
        // A malformed document must not break the whole pull.
      }
    }
    return PullResult(items, latest);
  }
}
