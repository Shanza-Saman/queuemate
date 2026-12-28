// Date / time formatting helpers.
import 'package:intl/intl.dart';

class AppDateUtils {
  /// "2026-12-19" - the clinic day a token belongs to (device local date).
  static String dateKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d.toLocal());
  static String todayKey() => dateKey(DateTime.now());

  static String time(DateTime d) => DateFormat('hh:mm a').format(d.toLocal());
  static String date(DateTime d) => DateFormat('dd MMM yyyy').format(d.toLocal());
  static String dateTime(DateTime d) =>
      DateFormat('dd MMM yyyy, hh:mm a').format(d.toLocal());

  /// Turns "2026-12-19" into "19 Dec 2026".
  static String prettyKey(String key) =>
      DateFormat('dd MMM yyyy').format(DateTime.parse(key));

  /// 0 -> "Next in line", 25 -> "~25 min", 95 -> "~1 h 35 min".
  static String waitText(int minutes) {
    if (minutes <= 0) return 'Next in line';
    if (minutes < 60) return '~$minutes min';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '~$h h' : '~$h h $m min';
  }
}
