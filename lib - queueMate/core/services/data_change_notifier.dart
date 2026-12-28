// A tiny event bus. Data sources fire it after writing to SQLite; providers
// listen and reload their lists, so the UI always updates automatically.
//   true  = the user changed something locally (sync should be scheduled)
//   false = the sync engine merged server data (do NOT trigger another sync)
import 'dart:async';

class DataChangeNotifier {
  final _controller = StreamController<bool>.broadcast();
  Stream<bool> get stream => _controller.stream;

  void localWrite() => _controller.add(true);
  void remoteMerge() => _controller.add(false);
}
