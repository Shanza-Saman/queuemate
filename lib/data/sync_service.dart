// =====================================================================
// DATA LAYER (2/2): FIREBASE + SYNCHRONISATION ENGINE
//   PUSH: outbox (SQLite) -> Firestore, idempotent (document id = UUID)
//   PULL: Firestore changes -> SQLite (conflict rules from domain.dart)
// Also: connectivity detection and the unique device letter for tokens.
// Triggers: app start, login, internet restored, after local changes,
//           every 30 s, manual "Sync now".
// =====================================================================
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:flutter/foundation.dart';
import 'package:queuemate/data/local_db.dart';
import 'package:queuemate/domain/domain.dart';

class SyncService extends ChangeNotifier {
  SyncService(this._db);
  final LocalDb _db;
  final FirebaseFirestore _fs = FirebaseFirestore.instance;
  final Connectivity _conn = Connectivity();

  bool isOnline = false;
  bool isSyncing = false;
  int pendingCount = 0;
  DateTime? lastSyncAt;
  String? lastError;

  bool _started = false;
  bool _disposed = false;
  Future<String>? _claiming;
  StreamSubscription? _connSub, _changeSub;
  Timer? _periodic, _debounce;

  bool get _signedIn => FirebaseAuth.instance.currentUser != null;

  // Works with old and new connectivity_plus APIs (single value or list).
  bool _hasNet(dynamic r) =>
      r is List ? r.any((x) => x != ConnectivityResult.none) : r != ConnectivityResult.none;
  Future<bool> _online() async => _hasNet(await _conn.checkConnectivity());

  /// Call after login. Safe to call many times.
  Future<void> start() async {
    if (_started) {
      syncNow();
      return;
    }
    _started = true;
    isOnline = await _online();
    await _refreshPending();
    _connSub = _conn.onConnectivityChanged.listen((r) {
      final was = isOnline;
      isOnline = _hasNet(r);
      _notify();
      if (isOnline && !was) syncNow(); // connectivity restored
    });
    _changeSub = _db.changes.listen((isLocalWrite) {
      _refreshPending();
      if (isLocalWrite) {
        _debounce?.cancel();
        _debounce = Timer(const Duration(seconds: 1), syncNow);
      }
    });
    _periodic = Timer.periodic(const Duration(seconds: 30), (_) => syncNow());
    syncNow();
  }

  Future<void> syncNow() async {
    if (isSyncing || !_signedIn) return;
    isOnline = await _online();
    if (!isOnline) {
      _notify();
      return;
    }
    isSyncing = true;
    lastError = null;
    _notify();
    try {
      try {
        await _claimPrefix(); // needs internet only once per phone
      } catch (_) {}
      final a = await _push();
      final b = await _pull();
      if (a || b) _db.notifyRemoteMerge();
      lastSyncAt = DateTime.now();
    } on TimeoutException {
      lastError = 'Connection is too slow. Will retry automatically.';
    } on FirebaseException catch (e) {
      lastError = e.code == 'unavailable'
          ? 'Server unreachable. Will retry automatically.'
          : 'Sync error: ${e.message ?? e.code}';
    } catch (e) {
      lastError = 'Sync error: $e';
    } finally {
      isSyncing = false;
      await _refreshPending();
      _notify();
    }
  }

  // ------------------------- unique device letter ----------------------
  /// Returns this phone's letter (A, B, ... Z, AA ...). Claimed ONCE with a
  /// Firestore transaction so two phones can never get the same letter.
  Future<String> requirePrefix() async {
    final local = await _db.getSetting(LocalDb.kPrefix);
    if (local != null) return local;
    try {
      return await _claimPrefix();
    } catch (_) {
      throw const AppException(
          'First-time setup needs internet once, so this phone can get its '
          'token letter. Please connect and try again.');
    }
  }

  Future<String> _claimPrefix() {
    return _claiming ??= _doClaim().whenComplete(() => _claiming = null);
  }

  Future<String> _doClaim() async {
    final local = await _db.getSetting(LocalDb.kPrefix);
    if (local != null) return local;
    final ref = _fs.collection('clinic').doc('main');
    final index = await _fs.runTransaction<int>((tx) async {
      final snap = await tx.get(ref);
      final cur = (snap.data()?['nextPrefixIndex'] as num?)?.toInt() ?? 0;
      tx.set(ref, {'nextPrefixIndex': cur + 1}, SetOptions(merge: true));
      return cur;
    }).timeout(kTimeout);
    // 0->A, 25->Z, 26->AA ...
    var n = index;
    var s = '';
    do {
      s = String.fromCharCode(65 + n % 26) + s;
      n = n ~/ 26 - 1;
    } while (n >= 0);
    await _db.setSetting(LocalDb.kPrefix, s);
    return s;
  }

  // -------------------------------- PUSH --------------------------------
  Future<bool> _push() async {
    var applied = false;
    for (final item in await _db.outbox()) {
      try {
        if (await _pushItem(item)) applied = true;
      } on TimeoutException {
        rethrow; // connection problem: stop, items stay in the outbox
      } on FirebaseException catch (e) {
        if (e.code == 'unavailable' || e.code == 'deadline-exceeded') rethrow;
        await _fail(item, e.message ?? e.code);
      } catch (e) {
        await _fail(item, e.toString());
      }
    }
    return applied;
  }

  Future<void> _fail(OutboxItem item, String err) async {
    await _db.failOutbox(item.id, err);
    if (item.type == 'patient') await _db.markFailed('patients', item.entityId);
    if (item.type == 'queue_entry') await _db.markFailed('queue_entries', item.entityId);
  }

  /// Uploads one doc in a transaction. If the server copy wins the conflict
  /// it is returned (and NOT overwritten); otherwise null.
  Future<Map<String, dynamic>?> _upload(String col, String id,
      Map<String, dynamic> data, bool Function(Map<String, dynamic>) remoteWins) {
    final ref = _fs.collection(col).doc(id);
    return _fs.runTransaction<Map<String, dynamic>?>((tx) async {
      final snap = await tx.get(ref);
      if (snap.exists && remoteWins(snap.data()!)) return snap.data();
      tx.set(ref, data);
      return null;
    }).timeout(kTimeout);
  }

  Future<bool> _pushItem(OutboxItem item) async {
    switch (item.type) {
      case 'patient':
        {
          final p = await _db.patient(item.entityId);
          if (p != null) {
            final w = await _upload(
              'patients',
              p.id,
              p.toMap()
                ..remove('syncStatus')
                ..['serverUpdatedAt'] = FieldValue.serverTimestamp(),
              (r) => Rules.remoteWins(
                  localUpdatedAt: p.updatedAt,
                  remoteUpdatedAt: DateTime.parse(r['updatedAt'] as String)),
            );
            if (w != null) {
              await _db.overwritePatient(Patient.fromMap(w, sync: kSynced));
            } else {
              await _db.markSynced('patients', p.id, p.updatedAt);
            }
            await _db.removeOutbox(item.id);
            return w != null;
          }
          await _db.removeOutbox(item.id);
          return false;
        }
      case 'queue_entry':
        {
          final e = await _db.entry(item.entityId);
          if (e != null) {
            final w = await _upload(
              'queue_entries',
              e.id,
              e.toMap()
                ..remove('syncStatus')
                ..['serverUpdatedAt'] = FieldValue.serverTimestamp(),
              (r) => Rules.remoteWins(
                  localUpdatedAt: e.updatedAt,
                  remoteUpdatedAt: DateTime.parse(r['updatedAt'] as String),
                  localStatus: e.status.name,
                  remoteStatus: r['status'] as String?),
            );
            if (w != null) {
              await _db.overwriteEntry(QueueEntry.fromMap(w, sync: kSynced));
            } else {
              await _db.markSynced('queue_entries', e.id, e.updatedAt);
            }
            await _db.removeOutbox(item.id);
            return w != null;
          }
          await _db.removeOutbox(item.id);
          return false;
        }
      case 'clinic_config':
        {
          final minutes = await _db.avgMinutes();
          final at = DateTime.tryParse(await _db.getSetting(LocalDb.kAvgAt) ?? '') ??
              DateTime.now().toUtc();
          final ref = _fs.collection('clinic').doc('main');
          final w = await _fs.runTransaction<Map<String, dynamic>?>((tx) async {
            final snap = await tx.get(ref);
            final remoteAt = snap.data()?['avgUpdatedAt'] as String?;
            if (remoteAt != null && DateTime.parse(remoteAt).isAfter(at)) {
              return snap.data();
            }
            tx.set(
                ref,
                {
                  'avgConsultationMinutes': minutes,
                  'avgUpdatedAt': at.toUtc().toIso8601String()
                },
                SetOptions(merge: true));
            return null;
          }).timeout(kTimeout);
          if (w != null) await _applyConfig(w);
          await _db.removeOutbox(item.id);
          return w != null;
        }
      default:
        await _db.removeOutbox(item.id);
        return false;
    }
  }

  // -------------------------------- PULL --------------------------------
  Future<bool> _pull() async {
    final a = await _pullCollection('patients', LocalDb.kPullPatients,
        (d) => _db.mergePatient(Patient.fromMap(d, sync: kSynced)));
    final b = await _pullCollection('queue_entries', LocalDb.kPullEntries,
        (d) => _db.mergeEntry(QueueEntry.fromMap(d, sync: kSynced)));
    final c = await _pullConfig();
    return a || b || c;
  }

  /// Downloads docs with serverUpdatedAt newer than the last pull time
  /// (minus a 2-minute overlap so late commits are not missed; merging the
  /// same doc twice is harmless).
  Future<bool> _pullCollection(String col, String key,
      Future<bool> Function(Map<String, dynamic>) merge) async {
    final saved = int.tryParse(await _db.getSetting(key) ?? '');
    final since = saved == null
        ? null
        : DateTime.fromMicrosecondsSinceEpoch(saved, isUtc: true)
            .subtract(const Duration(minutes: 2));
    Query<Map<String, dynamic>> q = _fs.collection(col).orderBy('serverUpdatedAt');
    if (since != null) {
      q = q.where('serverUpdatedAt', isGreaterThan: Timestamp.fromDate(since));
    }
    final snap = await q.get().timeout(kTimeout);
    var changed = false;
    DateTime? latest;
    for (final doc in snap.docs) {
      final data = doc.data();
      final ts = data['serverUpdatedAt'];
      if (ts is Timestamp) {
        final t = ts.toDate().toUtc();
        if (latest == null || t.isAfter(latest)) latest = t;
      }
      try {
        if (await merge(data)) changed = true;
      } catch (_) {} // one bad document must not break the pull
    }
    if (latest != null) await _db.setSetting(key, '${latest.microsecondsSinceEpoch}');
    return changed;
  }

  Future<bool> _pullConfig() async {
    final snap =
        await _fs.collection('clinic').doc('main').get().timeout(kTimeout);
    final data = snap.data();
    if (data == null || data['avgConsultationMinutes'] == null) return false;
    final remoteAt = DateTime.tryParse((data['avgUpdatedAt'] as String?) ?? '');
    if (remoteAt == null) return false;
    final localAt = DateTime.tryParse(await _db.getSetting(LocalDb.kAvgAt) ?? '');
    if (localAt != null && !remoteAt.isAfter(localAt)) return false;
    await _applyConfig(data);
    return true;
  }

  Future<void> _applyConfig(Map<String, dynamic> d) async {
    await _db.setSetting(
        LocalDb.kAvg, '${(d['avgConsultationMinutes'] as num).toInt()}');
    await _db.setSetting(LocalDb.kAvgAt, d['avgUpdatedAt'] as String);
  }

  // ------------------------------- helpers -------------------------------
  Future<void> _refreshPending() async {
    pendingCount = await _db.pendingCount();
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _connSub?.cancel();
    _changeSub?.cancel();
    _periodic?.cancel();
    _debounce?.cancel();
    super.dispose();
  }
}
