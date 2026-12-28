// =====================================================================
// PRESENTATION LAYER: UI STATE (one provider for login, queue, history)
// Screens call these methods; this class applies the domain rules and
// saves through LocalDb. It reloads automatically whenever data changes
// (user actions OR sync merges), so every screen stays up to date.
// =====================================================================
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart'
    show FirebaseAuth, FirebaseAuthException, User;
import 'package:flutter/foundation.dart';
import 'package:queuemate/data/local_db.dart';
import 'package:queuemate/data/sync_service.dart';
import 'package:queuemate/domain/domain.dart';

enum QueueFilter { all, waiting, inConsultation, completed, skipped }

class AppState extends ChangeNotifier {
  AppState(this.db, this.sync) {
    _auth = FirebaseAuth.instance;
    _user = _auth.currentUser; // saved session: works offline
    _authSub = _auth.authStateChanges().listen((u) {
      _user = u;
      notifyListeners();
    });
    _changeSub = db.changes.listen((_) {
      loadQueue();
      loadHistory();
    });
    loadQueue();
    loadHistory();
  }

  final LocalDb db;
  final SyncService sync;
  late final FirebaseAuth _auth;
  StreamSubscription? _authSub, _changeSub;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ------------------------------- auth ---------------------------------
  User? _user;
  User? get user => _user;
  bool get isLoggedIn => _user != null;
  bool authLoading = false;
  String? authError;

  Future<void> signIn(String email, String password) async {
    authLoading = true;
    authError = null;
    _notify();
    try {
      await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
    } on FirebaseAuthException catch (e) {
      authError = _authMessage(e.code);
    } catch (_) {
      authError = 'Login failed. Please try again.';
    } finally {
      authLoading = false;
      _notify();
    }
  }

  Future<void> signOut() => _auth.signOut();

  String _authMessage(String code) {
    switch (code) {
      case 'invalid-email':
        return 'That email address is not valid.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait and try again.';
      case 'network-request-failed':
        return 'No internet. Logging in needs internet the first time.';
      default:
        return 'Login failed ($code).';
    }
  }

  // ------------------------------- queue --------------------------------
  List<QueueEntry> entries = []; // today, in queue order
  int avgMinutes = kDefaultAvg;
  bool loading = true;
  QueueFilter filter = QueueFilter.all;

  Future<void> loadQueue() async {
    try {
      entries = await db.entriesForDate(Fmt.todayKey());
      avgMinutes = await db.avgMinutes();
    } catch (_) {}
    loading = false;
    _notify();
  }

  void setFilter(QueueFilter f) {
    filter = f;
    _notify();
  }

  List<QueueEntry> get filtered {
    switch (filter) {
      case QueueFilter.all:
        return entries;
      case QueueFilter.waiting:
        return entries.where(Rules.isActive).toList();
      case QueueFilter.inConsultation:
        return entries.where((e) => e.status == QueueStatus.inConsultation).toList();
      case QueueFilter.completed:
        return entries.where((e) => e.status == QueueStatus.completed).toList();
      case QueueFilter.skipped:
        return entries.where((e) => e.status == QueueStatus.skipped).toList();
    }
  }

  int _count(QueueStatus s) => entries.where((e) => e.status == s).length;
  int get totalToday => entries.length;
  int get waitingCount => entries.where(Rules.isActive).length;
  int get inConsultationCount => _count(QueueStatus.inConsultation);
  int get completedCount => _count(QueueStatus.completed);

  QueueEntry? get currentEntry {
    for (final e in entries) {
      if (e.status == QueueStatus.inConsultation) return e;
    }
    for (final e in entries) {
      if (e.status == QueueStatus.called) return e;
    }
    return null;
  }

  int? positionOf(QueueEntry e) => Rules.position(e, entries);
  int? waitOf(QueueEntry e) => Rules.estimate(e, entries, avgMinutes);
  int get newPatientWait => Rules.estimateForNew(entries, avgMinutes);

  /// Finds an entry in today's list or in history.
  QueueEntry? findEntry(String id) {
    for (final e in entries) {
      if (e.id == id) return e;
    }
    for (final e in historyEntries) {
      if (e.id == id) return e;
    }
    return null;
  }

  // ---- actions: return null on success, otherwise an error message ------
  Future<String?> _run(Future<void> Function() action) async {
    try {
      await action();
      return null;
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return 'Something went wrong. Please try again.';
    }
  }

  Future<String?> callNext() => _run(() async {
        final day = await db.entriesForDate(Fmt.todayKey());
        final next = Rules.nextToCall(day);
        Rules.checkChange(next, QueueStatus.called, day);
        await db.saveEntry(next.withStatus(QueueStatus.called, DateTime.now().toUtc()));
      });

  /// Start / Complete / Skip / Return to queue.
  Future<String?> changeStatus(String id, QueueStatus to) => _run(() async {
        final e = await db.entry(id);
        if (e == null) throw const AppException('Queue entry not found.');
        Rules.checkChange(e, to, await db.entriesForDate(e.queueDate));
        await db.saveEntry(e.withStatus(to, DateTime.now().toUtc()));
      });

  // ---------------------------- registration ----------------------------
  bool saving = false;
  String? registerError;

  Future<QueueEntry?> register({
    required String name,
    required int age,
    required String gender,
    String? contact,
    String? reason,
  }) async {
    saving = true;
    registerError = null;
    _notify();
    try {
      if (name.trim().length < 2) throw const AppException('Please enter the patient name.');
      if (age < 0 || age > 120) throw const AppException('Age must be between 0 and 120.');
      if (!kGenders.contains(gender)) throw const AppException('Please select a gender.');
      final prefix = await sync.requirePrefix();
      final entry = await db.registerPatient(
        name: name.trim(),
        age: age,
        gender: gender,
        contact: contact,
        reason: reason,
        prefix: prefix,
      );
      await loadQueue();
      return entry;
    } on AppException catch (e) {
      registerError = e.message;
      return null;
    } catch (_) {
      registerError = 'Could not save the patient. Please try again.';
      return null;
    } finally {
      saving = false;
      _notify();
    }
  }

  // ------------------------------ settings ------------------------------
  Future<String?> saveAverage(int minutes) => _run(() async {
        if (minutes < kMinAvg || minutes > kMaxAvg) {
          throw const AppException('Duration must be between $kMinAvg and $kMaxAvg minutes.');
        }
        await db.saveAvgMinutes(minutes);
      });

  // ------------------------------ history -------------------------------
  List<QueueEntry> historyEntries = [];
  DateTime? historyDate;

  Future<void> loadHistory() async {
    try {
      historyEntries = await db.history(
          dateKey: historyDate == null ? null : Fmt.dateKey(historyDate!));
    } catch (_) {}
    _notify();
  }

  void setHistoryDate(DateTime? d) {
    historyDate = d;
    loadHistory();
  }

  @override
  void dispose() {
    _disposed = true;
    _authSub?.cancel();
    _changeSub?.cancel();
    super.dispose();
  }
}
