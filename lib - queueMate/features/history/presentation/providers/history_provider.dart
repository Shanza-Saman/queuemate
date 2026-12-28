// UI state for the Queue History screen (with optional date filter).
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:queuemate/core/services/data_change_notifier.dart';
import 'package:queuemate/core/utils/date_utils.dart';
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';
import 'package:queuemate/features/queue/domain/usecases/queue_usecases.dart';

class HistoryProvider extends ChangeNotifier {
  HistoryProvider({required this.getHistory, required DataChangeNotifier changes}) {
    _sub = changes.stream.listen((_) => load());
    load();
  }

  final GetHistory getHistory;
  StreamSubscription<bool>? _sub;
  bool _disposed = false;

  List<QueueEntry> entries = [];
  DateTime? selectedDate;
  bool isLoading = true;

  Future<void> load() async {
    try {
      entries = await getHistory(
          dateKey: selectedDate == null ? null : AppDateUtils.dateKey(selectedDate!));
    } catch (_) {
      entries = [];
    } finally {
      isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  void setDate(DateTime? date) {
    selectedDate = date;
    load();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}
