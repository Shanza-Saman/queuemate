// Dashboard: today's statistics, current token, estimated wait, sync status.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:queuemate/core/constants/app_colors.dart';
import 'package:queuemate/core/constants/app_constants.dart';
import 'package:queuemate/core/services/sync_service.dart';
import 'package:queuemate/core/utils/date_utils.dart';
import 'package:queuemate/core/utils/snackbar.dart';
import 'package:queuemate/features/dashboard/presentation/widgets/stat_card.dart';
import 'package:queuemate/features/queue/presentation/providers/queue_provider.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onNavigate});
  final void Function(int tabIndex) onNavigate;

  @override
  Widget build(BuildContext context) {
    final q = context.watch<QueueProvider>();
    final sync = context.watch<SyncService>();
    if (q.isLoading) return const Center(child: CircularProgressIndicator());

    final cards = [
      StatCard(icon: Icons.groups_outlined, label: 'Registered today',
          value: '${q.totalToday}', color: AppColors.primary, background: AppColors.infoBg),
      StatCard(icon: Icons.hourglass_bottom, label: 'Waiting',
          value: '${q.waitingCount}', color: AppColors.warning, background: AppColors.warningBg),
      StatCard(icon: Icons.medical_services_outlined, label: 'In consultation',
          value: '${q.inConsultationCount}', color: AppColors.purple, background: AppColors.purpleBg),
      StatCard(icon: Icons.check_circle_outline, label: 'Completed',
          value: '${q.completedCount}', color: AppColors.success, background: AppColors.successBg),
    ];

    final current = q.currentEntry;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: RefreshIndicator(
          onRefresh: q.load,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text(AppDateUtils.date(DateTime.now()),
                style: const TextStyle(color: AppColors.textGrey)),
            const SizedBox(height: 4),
            const Text("Today's overview",
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textDark)),
            const SizedBox(height: 14),

            // Responsive 2-column grid.
            LayoutBuilder(builder: (context, c) {
              final w = (c.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: cards.map((card) => SizedBox(width: w, child: card)).toList(),
              );
            }),
            const SizedBox(height: 14),

            // Current token + estimated wait.
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark]),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('CURRENT TOKEN',
                        style: TextStyle(color: Colors.white70, letterSpacing: 1.2, fontSize: 12)),
                    Text(current?.tokenNumber ?? '—',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 40, fontWeight: FontWeight.w800)),
                    Text(current?.patientName ?? 'No patient being served',
                        style: const TextStyle(color: Colors.white)),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  const Text('New patient wait',
                      style: TextStyle(color: Colors.white70, fontSize: 12)),
                  Text(AppDateUtils.waitText(q.newPatientWaitMinutes),
                      style: const TextStyle(
                          color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                  Text('Avg ${q.avgMinutes} min / patient',
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ]),
            ),
            const SizedBox(height: 14),

            // Sync status card.
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(children: [
                Icon(
                  !sync.isOnline ? Icons.cloud_off : (sync.pendingCount > 0 ? Icons.cloud_upload_outlined : Icons.cloud_done_outlined),
                  color: !sync.isOnline || sync.pendingCount > 0 ? AppColors.warning : AppColors.success,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      sync.isSyncing
                          ? 'Synchronising…'
                          : !sync.isOnline
                              ? 'Offline mode'
                              : sync.pendingCount > 0
                                  ? 'Sync pending'
                                  : 'Everything is synced',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      !sync.isOnline
                          ? '${sync.pendingCount} change(s) saved on this phone and will upload when internet returns.'
                          : sync.lastError ??
                              (sync.lastSyncAt == null
                                  ? 'Waiting for first sync.'
                                  : 'Last sync ${AppDateUtils.time(sync.lastSyncAt!)}'),
                      style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
                    ),
                  ]),
                ),
                TextButton(
                  onPressed: sync.isSyncing
                      ? null
                      : () {
                          sync.syncNow();
                          AppSnack.info(context, 'Sync started');
                        },
                  child: const Text('Sync now'),
                ),
              ]),
            ),
            const SizedBox(height: 14),

            // Quick actions.
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => onNavigate(2),
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Add Patient'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => onNavigate(1),
                  icon: const Icon(Icons.list_alt),
                  label: const Text('View Queue'),
                ),
              ),
            ]),
            const SizedBox(height: 14),
            const Text(AppConstants.estimateNote,
                style: TextStyle(fontSize: 12, color: AppColors.textGrey)),
          ]),
        ),
      ),
    );
  }
}
