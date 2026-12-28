// Firestore access for the single document clinic/main.
// (The same document also holds nextPrefixIndex used by DevicePrefixService.)
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:queuemate/core/constants/app_constants.dart';

class ClinicRemoteDataSource {
  ClinicRemoteDataSource(this._fs);
  final FirebaseFirestore _fs;

  DocumentReference<Map<String, dynamic>> get _ref =>
      _fs.collection('clinic').doc('main');

  /// Uploads the setting unless the server value is newer.
  /// Returns null when uploaded, or the server data if it wins.
  Future<Map<String, dynamic>?> pushAverage(int minutes, DateTime updatedAt) {
    return _fs.runTransaction<Map<String, dynamic>?>((tx) async {
      final snap = await tx.get(_ref);
      final remote = snap.data();
      final remoteAt = remote?['avgUpdatedAt'] as String?;
      if (remoteAt != null && DateTime.parse(remoteAt).isAfter(updatedAt)) {
        return remote;
      }
      tx.set(
        _ref,
        {
          'avgConsultationMinutes': minutes,
          'avgUpdatedAt': updatedAt.toUtc().toIso8601String(),
        },
        SetOptions(merge: true),
      );
      return null;
    }).timeout(AppConstants.networkTimeout);
  }

  Future<Map<String, dynamic>?> fetchConfig() async {
    final snap = await _ref.get().timeout(AppConstants.networkTimeout);
    return snap.data();
  }
}
