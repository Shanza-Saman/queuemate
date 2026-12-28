// The synchronisation engine (offline-first).
//
//   SQLite  <-- the UI reads/writes only this -->  UI
//      |
//      |  PUSH: outbox (sync_queue) -> Firestore  (idempotent set by UUID)
//      |  PULL: Firestore (serverUpdatedAt > last pull) -> SQLite merge
//
// Triggers: app start, login, connectivity restored, after any local change
// (debounced), every 30 s, and the manual "Sync now" button.
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:queuemate/core/database/app_settings_dao.dart';
import 'package:queuemate/core/database/sync_queue_dao.dart';
import 'package:queuemate/core/network/connectivity_service.dart';
import 'package:queuemate/core/services/data_change_notifier.dart';
import 'package:queuemate/core/services/device_prefix_service.dart';
import 'package:queuemate/features/patients/data/datasources/patient_local_datasource.dart';
import 'package:queuemate/features/patients/data/datasources/patient_remote_datasource.dart';
import 'package:queuemate/features/queue/data/datasources/queue_local_datasource.dart';
import 'package:queuemate/features/queue/data/datasources/queue_remote_datasource.dart';
import 'package:queuemate/features/settings/data/datasources/clinic_remote_datasource.dart';

class SyncService extends ChangeNotifier {
  SyncService({
    required this.connectivity,
    required this.syncQueueDao,
    required this.settingsDao,
    required this.patientLocal,
    required this.queueLocal,
    required this.patientRemote,
    required this.queueRemote,
    required this.clinicRemote,
    required this.prefixService,
    required this.changes,
    required this.isSignedIn,
  });

  final ConnectivityService connectivity;
  final SyncQueueDao syncQueueDao;
  final AppSettingsDao settingsDao;
  final PatientLocalDataSource patientLocal;
  final QueueLocalDataSource queueLocal;
  final PatientRemoteDataSource patientRemote;
  final QueueRemoteDataSource queueRemote;
  final ClinicRemoteDataSource clinicRemote;
  final DevicePrefixService prefixService;
  final DataChangeNotifier changes;
  final bool Function() isSignedIn;

  bool isOnline = false;
  bool isSyncing = false;
  int pendingCount = 0;
  DateTime? lastSyncAt;
  String? lastError;

  bool _started = false;
  bool _disposed = false;
  StreamSubscription<bool>? _connSub;
  StreamSubscription<bool>? _changeSub;
  Timer? _periodic;
  Timer? _debounce;

  /// Call after login. Safe to call many times.
  Future<void> start() async {
    if (_started) {
      syncNow();
      return;
    }
    _started = true;
    isOnline = await connectivity.isOnline();
    await _refreshPending();

    _connSub = connectivity.onChanged.listen((online) {
      final wasOnline = isOnline;
      isOnline = online;
      _notify();
      if (online && !wasOnline) syncNow(); // connectivity restored
    });
    _changeSub = changes.stream.listen((isLocalWrite) {
      _refreshPending();
      if (isLocalWrite) _scheduleSync();
    });
    _periodic = Timer.periodic(const Duration(seconds: 30), (_) => syncNow());
    syncNow();
  }

  void _scheduleSync() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 1), syncNow);
  }

  Future<void> syncNow() async {
    if (isSyncing || !isSignedIn()) return;
    isOnline = await connectivity.isOnline();
    if (!isOnline) {
      _notify();
      return;
    }

    isSyncing = true;
    lastError = null;
    _notify();
    try {
      // Make sure this phone owns a token letter (needs internet only once).
      try {
        await prefixService.ensurePrefix();
      } catch (_) {}
      final pushedRemoteWin = await _push();
      final pulledChange = await _pull();
      if (pushedRemoteWin || pulledChange) changes.remoteMerge();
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

  // ------------------------------------------------------------------ PUSH
  /// Uploads every outbox item, oldest first. Returns true if a server copy
  /// won a conflict and was applied locally.
  Future<bool> _push() async {
    var appliedRemote = false;
    final items = await syncQueueDao.all();
    for (final item in items) {
      try {
        if (await _pushItem(item)) appliedRemote = true;
      } on TimeoutException {
        rethrow; // connection problem: stop, items stay in the outbox
      } on FirebaseException catch (e) {
        if (e.code == 'unavailable' || e.code == 'deadline-exceeded') rethrow;
        await _fail(item, e.message ?? e.code);
      } catch (e) {
        await _fail(item, e.toString());
      }
    }
    return appliedRemote;
  }

  Future<void> _fail(SyncItem item, String error) async {
    await syncQueueDao.markFailed(item.id, error);
    if (item.entityType == 'patient') await patientLocal.markFailed(item.entityId);
    if (item.entityType == 'queue_entry') await queueLocal.markFailed(item.entityId);
  }

  Future<bool> _pushItem(SyncItem item) async {
    switch (item.entityType) {
      case 'patient':
        {
        final local = await patientLocal.getById(item.entityId);
        if (local == null) {
          await syncQueueDao.remove(item.id);
          return false;
        }
        final winner = await patientRemote.pushIfNewer(local);
        if (winner != null) {
          await patientLocal.overwrite(winner);
        } else {
          await patientLocal.markSynced(local.id, local.updatedAt);
        }
        await syncQueueDao.remove(item.id);
        return winner != null;
        }

      case 'queue_entry':
        {
        final local = await queueLocal.getById(item.entityId);
        if (local == null) {
          await syncQueueDao.remove(item.id);
          return false;
        }
        final winner = await queueRemote.pushIfNewer(local);
        if (winner != null) {
          await queueLocal.overwrite(winner);
        } else {
          await queueLocal.markSynced(local.id, local.updatedAt);
        }
        await syncQueueDao.remove(item.id);
        return winner != null;
        }

      case 'clinic_config':
        {
        final minutes = int.tryParse(
                await settingsDao.get(AppSettingsDao.keyAvgMinutes) ?? '') ??
            10;
        final at = DateTime.tryParse(
                await settingsDao.get(AppSettingsDao.keyAvgUpdatedAt) ?? '') ??
            DateTime.now().toUtc();
        final winner = await clinicRemote.pushAverage(minutes, at);
        if (winner != null) await _applyRemoteConfig(winner);
        await syncQueueDao.remove(item.id);
        return winner != null;
        }

      default:
        await syncQueueDao.remove(item.id);
        return false;
    }
  }

  // ------------------------------------------------------------------ PULL
  Future<bool> _pull() async {
    final a = await _pullPatients();
    final b = await _pullEntries();
    final c = await _pullConfig();
    return a || b || c;
  }

  /// Reads the saved "last pull" time and goes back 2 minutes so documents
  /// committed slightly late are not missed (re-merging is harmless).
  Future<DateTime?> _lastPull(String key) async {
    final v = int.tryParse(await settingsDao.get(key) ?? '');
    if (v == null) return null;
    return DateTime.fromMicrosecondsSinceEpoch(v, isUtc: true)
        .subtract(const Duration(minutes: 2));
  }

  Future<bool> _pullPatients() async {
    final result = await patientRemote
        .pullSince(await _lastPull(AppSettingsDao.keyLastPullPatients));
    var changed = false;
    for (final p in result.items) {
      try {
        if (await patientLocal.mergeRemote(p)) changed = true;
      } catch (_) {}
    }
    if (result.latest != null) {
      await settingsDao.set(AppSettingsDao.keyLastPullPatients,
          '${result.latest!.microsecondsSinceEpoch}');
    }
    return changed;
  }

  Future<bool> _pullEntries() async {
    final result = await queueRemote
        .pullSince(await _lastPull(AppSettingsDao.keyLastPullEntries));
    var changed = false;
    for (final e in result.items) {
      try {
        if (await queueLocal.mergeRemote(e)) changed = true;
      } catch (_) {}
    }
    if (result.latest != null) {
      await settingsDao.set(AppSettingsDao.keyLastPullEntries,
          '${result.latest!.microsecondsSinceEpoch}');
    }
    return changed;
  }

  Future<bool> _pullConfig() async {
    final data = await clinicRemote.fetchConfig();
    if (data == null) return false;
    final remoteAt = DateTime.tryParse((data['avgUpdatedAt'] as String?) ?? '');
    if (remoteAt == null || data['avgConsultationMinutes'] == null) return false;
    final localAt = DateTime.tryParse(
        await settingsDao.get(AppSettingsDao.keyAvgUpdatedAt) ?? '');
    if (localAt != null && !remoteAt.isAfter(localAt)) return false;
    await _applyRemoteConfig(data);
    return true;
  }

  Future<void> _applyRemoteConfig(Map<String, dynamic> data) async {
    await settingsDao.set(AppSettingsDao.keyAvgMinutes,
        '${(data['avgConsultationMinutes'] as num).toInt()}');
    await settingsDao.set(
        AppSettingsDao.keyAvgUpdatedAt, data['avgUpdatedAt'] as String);
  }

  // --------------------------------------------------------------- helpers
  Future<void> _refreshPending() async {
    pendingCount = await syncQueueDao.count();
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
