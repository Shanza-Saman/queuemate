// Gives every phone a unique letter (A, B, ... Z, AA ...) used in token
// numbers such as "A-001". The letter is claimed ONCE with a Firestore
// transaction, so two phones can never get the same one. After that it is
// stored locally and token generation works fully offline.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:queuemate/core/constants/app_constants.dart';
import 'package:queuemate/core/database/app_settings_dao.dart';
import 'package:queuemate/core/errors/failures.dart';

class DevicePrefixService {
  DevicePrefixService({required this.settingsDao, FirebaseFirestore? firestore})
      : _fs = firestore ?? FirebaseFirestore.instance;

  final AppSettingsDao settingsDao;
  final FirebaseFirestore _fs;
  Future<String>? _inFlight; // prevents two claims at the same time

  Future<String?> getLocalPrefix() => settingsDao.get(AppSettingsDao.keyDevicePrefix);

  /// Used when registering a patient: returns the stored prefix or tries to
  /// claim one. Fails with a friendly message if this is the very first use
  /// and there is no internet.
  Future<String> requirePrefix() async {
    final local = await getLocalPrefix();
    if (local != null) return local;
    try {
      return await ensurePrefix();
    } catch (_) {
      throw const AppException(
          'First-time setup needs internet once, so this phone can get its '
          'token letter. Please connect and try again.');
    }
  }

  Future<String> ensurePrefix() {
    return _inFlight ??= _claim().whenComplete(() => _inFlight = null);
  }

  Future<String> _claim() async {
    final local = await getLocalPrefix();
    if (local != null) return local;

    final ref = _fs.collection('clinic').doc('main');
    final index = await _fs.runTransaction<int>((tx) async {
      final snap = await tx.get(ref);
      final current = (snap.data()?['nextPrefixIndex'] as num?)?.toInt() ?? 0;
      tx.set(ref, {'nextPrefixIndex': current + 1}, SetOptions(merge: true));
      return current;
    }).timeout(AppConstants.networkTimeout);

    final prefix = indexToPrefix(index);
    await settingsDao.set(AppSettingsDao.keyDevicePrefix, prefix);
    return prefix;
  }

  /// 0->A, 1->B, 25->Z, 26->AA, 27->AB ...
  static String indexToPrefix(int index) {
    var n = index;
    var s = '';
    do {
      s = String.fromCharCode(65 + n % 26) + s;
      n = n ~/ 26 - 1;
    } while (n >= 0);
    return s;
  }
}
