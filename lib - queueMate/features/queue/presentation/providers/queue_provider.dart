// UI state for today's queue: list, filter, counts, estimates and actions.
// It reloads automatically whenever the DataChangeNotifier fires.
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:queuemate/core/constants/app_constants.dart';
import 'package:queuemate/core/errors/failures.dart';
import 'package:queuemate/core/services/data_change_notifier.dart';
import 'package:queuemate/core/utils/date_utils.dart';
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';
import 'package:queuemate/features/queue/domain/usecases/queue_usecases.dart';
import 'package:queuemate/features/queue/domain/usecases/wait_time_calculator.dart';
import 'package:queuemate/features/settings/domain/usecases/settings_usecases.dart';

enum QueueFilter { all, waiting, inConsultation, completed, skipped }

class QueueProvider extends ChangeNotifier {
  QueueProvider({
    required this.getQueue,
    required this.getAverage,
    required this.callNextUseCase,
    required this.startUseCase,
    required this.completeUseCase,
    required this.skipUseCase,
    required this.returnUseCase,
    required DataChangeNotifier changes,
  }) {
    _sub = changes.stream.listen((_) => load());
    load();
  }

  final GetQueueForDate getQueue;
  final GetAverageDuration getAverage;
  final CallNextPatient callNextUseCase;
  final StartConsultation startUseCase;
  final CompleteConsultation completeUseCase;
  final SkipPatient skipUseCase;
  final ReturnToQueue returnUseCase;

  StreamSubscription<bool>? _sub;
  bool _disposed = false;

  List<QueueEntry> entries = [];
  int avgMinutes = AppConstants.defaultAvgMinutes;
  bool isLoading = true;
  String? loadError;
  QueueFilter filter = QueueFilter.all;

  Future<void> load() async {
    try {
      entries = await getQueue(AppDateUtils.todayKey());
      avgMinutes = await getAverage();
      loadError = null;
    } catch (_) {
      loadError = 'Could not load the queue.';
    } finally {
      isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  void setFilter(QueueFilter f) {
    filter = f;
    notifyListeners();
  }

  // ---- derived data -------------------------------------------------
  bool _active(QueueEntry e) =>
      e.status == QueueStatus.waiting || e.status == QueueStatus.called;

  List<QueueEntry> get filtered {
    switch (filter) {
      case QueueFilter.all:
        return entries;
      case QueueFilter.waiting:
        return entries.where(_active).toList();
      case QueueFilter.inConsultation:
        return entries.where((e) => e.status == QueueStatus.inConsultation).toList();
      case QueueFilter.completed:
        return entries.where((e) => e.status == QueueStatus.completed).toList();
      case QueueFilter.skipped:
        return entries.where((e) => e.status == QueueStatus.skipped).toList();
    }
  }

  int get totalToday => entries.length;
  int get waitingCount => entries.where(_active).length;
  int get inConsultationCount =>
      entries.where((e) => e.status == QueueStatus.inConsultation).length;
  int get completedCount =>
      entries.where((e) => e.status == QueueStatus.completed).length;
  int get skippedCount =>
      entries.where((e) => e.status == QueueStatus.skipped).length;

  /// The token being served: in consultation first, otherwise the called one.
  QueueEntry? get currentEntry {
    for (final e in entries) {
      if (e.status == QueueStatus.inConsultation) return e;
    }
    for (final e in entries) {
      if (e.status == QueueStatus.called) return e;
    }
    return null;
  }

  int? positionOf(QueueEntry e) => WaitTimeCalculator.position(e, entries);
  int? waitMinutesOf(QueueEntry e) =>
      WaitTimeCalculator.estimateMinutes(e, entries, avgMinutes);
  int get newPatientWaitMinutes =>
      WaitTimeCalculator.estimateForNewPatient(entries, avgMinutes);

  // ---- actions (return null on success, or an error message) ----------
  Future<String?> callNext() => _run(() => callNextUseCase());
  Future<String?> start(String id) => _run(() => startUseCase(id));
  Future<String?> complete(String id) => _run(() => completeUseCase(id));
  Future<String?> skip(String id) => _run(() => skipUseCase(id));
  Future<String?> returnToQueue(String id) => _run(() => returnUseCase(id));

  Future<String?> _run(Future<dynamic> Function() action) async {
    try {
      await action();
      return null;
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return 'Something went wrong. Please try again.';
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}
