// Firestore access for the `patients` collection.
import 'package:queuemate/core/database/remote_store.dart';
import 'package:queuemate/core/services/conflict_resolver.dart';
import 'package:queuemate/features/patients/data/models/patient_model.dart';

class PatientRemoteDataSource {
  PatientRemoteDataSource(this._store);
  final RemoteStore _store;
  static const collection = 'patients';

  /// Returns null when uploaded, or the server copy if it is newer.
  Future<PatientModel?> pushIfNewer(PatientModel local) async {
    final winner = await _store.pushIfNewer(
      collection: collection,
      id: local.id,
      data: local.toFirestore(),
      remoteWins: (r) => ConflictResolver.remoteWins(
        localUpdatedAt: local.updatedAt,
        remoteUpdatedAt: DateTime.parse(r['updatedAt'] as String),
      ),
    );
    return winner == null ? null : PatientModel.fromFirestore(winner);
  }

  Future<PullResult<PatientModel>> pullSince(DateTime? since) =>
      _store.pullSince(collection, since, PatientModel.fromFirestore);
}
