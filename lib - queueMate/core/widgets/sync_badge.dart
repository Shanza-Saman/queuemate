// Small pill shown in the app bar: Synced / Syncing / Offline / N pending.
// Tap it to start a manual sync.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:queuemate/core/constants/app_colors.dart';
import 'package:queuemate/core/services/sync_service.dart';

class SyncBadge extends StatelessWidget {
  const SyncBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SyncService>(builder: (context, s, _) {
      late String text;
      late Color fg;
      late Color bg;
      late IconData icon;
      if (s.isSyncing) {
        text = 'Syncing…';
        fg = AppColors.primaryDark;
        bg = AppColors.infoBg;
        icon = Icons.sync;
      } else if (!s.isOnline) {
        text = s.pendingCount > 0 ? 'Offline · ${s.pendingCount} pending' : 'Offline';
        fg = AppColors.warning;
        bg = AppColors.warningBg;
        icon = Icons.cloud_off;
      } else if (s.pendingCount > 0) {
        text = '${s.pendingCount} pending';
        fg = AppColors.warning;
        bg = AppColors.warningBg;
        icon = Icons.cloud_upload_outlined;
      } else {
        text = 'Synced';
        fg = AppColors.success;
        bg = AppColors.successBg;
        icon = Icons.cloud_done_outlined;
      }
      return InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: s.syncNow,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration:
              BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 5),
            Text(text,
                style: TextStyle(
                    color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
    });
  }
}
