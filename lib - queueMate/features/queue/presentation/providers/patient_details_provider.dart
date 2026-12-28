// UI state for the Patient Details screen (one queue entry + its patient).
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:queuemate/core/services/data_change_notifier.dart';
import 'package:queuemate/features/patients/domain/entities/patient.dart';
import 'package:queuemate/features/patients/domain/usecases/get_patient.dart';
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';
import 'package:queuemate/features/queue/domain/usecases/queue_usecases.dart';
import 'package:queuemate/features/queue/domain/usecases/wait_time_calculator.dart';
import 'package:queuemate/features/settings/domain/usecases/settings_usecases.dart';

class PatientDetailsProvider extends ChangeNotifier {
  PatientDetailsProvider({
    required this.entryId,
    required this.getEntry,
    required this.getPatient,
    required this.getQueue,
    required this.getAverage,
    required DataChangeNotifier changes,
  }) {
    _sub = changes.stream.listen((_) => load());
    load();
  }

  final String entryId;
  final GetQueueEntry getEntry;
  final GetPatient getPatient;
  final GetQueueForDate getQueue;
  final GetAverageDuration getAverage;

  StreamSubscription<bool>? _sub;
  bool _disposed = false;

  QueueEntry? entry;
  Patient? patient;
  int? position;
  int? waitMinutes;
  bool isLoading = true;

  Future<void> load() async {
    try {
      entry = await getEntry(entryId);
      if (entry != null) {
        patient = await getPatient(entry!.patientId);
        final all = await getQueue(entry!.queueDate);
        final avg = await getAverage();
        position = WaitTimeCalculator.position(entry!, all);
        waitMinutes = WaitTimeCalculator.estimateMinutes(entry!, all, avg);
      }
    } catch (_) {
      // keep the last known data
    } finally {
      isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}
