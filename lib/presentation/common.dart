// =====================================================================
// PRESENTATION: shared colours, theme and small reusable widgets
// (snackbar, empty state, status chip, sync badge, card style).
// =====================================================================
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:queuemate/data/sync_service.dart';
import 'package:queuemate/domain/domain.dart';

class C {
  static const primary = Color(0xFF1E88E5);
  static const primaryDark = Color(0xFF1565C0);
  static const lightBlue = Color(0xFFE3F2FD);
  static const background = Color(0xFFF5FAFF);
  static const textDark = Color(0xFF1B2A41);
  static const textGrey = Color(0xFF6B7A90);
  static const border = Color(0xFFD6E6F5);
  static const success = Color(0xFF2E9E6B);
  static const successBg = Color(0xFFE3F6EC);
  static const warning = Color(0xFFE08A12);
  static const warningBg = Color(0xFFFFF1DB);
  static const danger = Color(0xFFD94B4B);
  static const dangerBg = Color(0xFFFDE8E8);
  static const infoBg = Color(0xFFE3F0FC);
  static const purple = Color(0xFF7E57C2);
  static const purpleBg = Color(0xFFEDE7F6);
}

ThemeData buildTheme() {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: C.border),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: C.primary),
    scaffoldBackgroundColor: C.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: C.textDark,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle:
          TextStyle(color: C.textDark, fontSize: 20, fontWeight: FontWeight.w700),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: border,
      enabledBorder: border,
      focusedBorder:
          border.copyWith(borderSide: const BorderSide(color: C.primary, width: 1.6)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: const BorderSide(color: C.primary),
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: C.lightBlue,
    ),
  );
}

/// White rounded card with a light-blue border.
BoxDecoration cardBox({double radius = 18}) => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: C.border),
    );

void showSnack(BuildContext c, String m, {bool error = false}) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(m),
      backgroundColor: error ? C.danger : C.success,
      behavior: SnackBarBehavior.floating,
    ));
}

class EmptyState extends StatelessWidget {
  const EmptyState(
      {super.key, required this.icon, required this.title, required this.message});
  final IconData icon;
  final String title, message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
                radius: 36,
                backgroundColor: C.lightBlue,
                child: Icon(icon, size: 36, color: C.primary)),
            const SizedBox(height: 16),
            Text(title,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700, color: C.textDark)),
            const SizedBox(height: 6),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: C.textGrey)),
          ]),
        ),
      );
}

Color statusColor(QueueStatus s) {
  switch (s) {
    case QueueStatus.waiting:
      return C.warning;
    case QueueStatus.called:
      return C.purple;
    case QueueStatus.inConsultation:
      return C.primary;
    case QueueStatus.completed:
      return C.success;
    case QueueStatus.skipped:
      return C.danger;
  }
}

Color statusBg(QueueStatus s) {
  switch (s) {
    case QueueStatus.waiting:
      return C.warningBg;
    case QueueStatus.called:
      return C.purpleBg;
    case QueueStatus.inConsultation:
      return C.infoBg;
    case QueueStatus.completed:
      return C.successBg;
    case QueueStatus.skipped:
      return C.dangerBg;
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final QueueStatus status;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            color: statusBg(status), borderRadius: BorderRadius.circular(20)),
        child: Text(status.label,
            style: TextStyle(
                color: statusColor(status), fontSize: 12, fontWeight: FontWeight.w700)),
      );
}

/// App-bar pill: Synced / Syncing / Offline / N pending. Tap = sync now.
class SyncBadge extends StatelessWidget {
  const SyncBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SyncService>(builder: (context, s, _) {
      late String text;
      late Color fg, bg;
      late IconData icon;
      if (s.isSyncing) {
        text = 'Syncing…';
        fg = C.primaryDark;
        bg = C.infoBg;
        icon = Icons.sync;
      } else if (!s.isOnline) {
        text = s.pendingCount > 0 ? 'Offline · ${s.pendingCount} pending' : 'Offline';
        fg = C.warning;
        bg = C.warningBg;
        icon = Icons.cloud_off;
      } else if (s.pendingCount > 0) {
        text = '${s.pendingCount} pending';
        fg = C.warning;
        bg = C.warningBg;
        icon = Icons.cloud_upload_outlined;
      } else {
        text = 'Synced';
        fg = C.success;
        bg = C.successBg;
        icon = Icons.cloud_done_outlined;
      }
      return InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: s.syncNow,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 5),
            Text(text,
                style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
    });
  }
}
