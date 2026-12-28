// Settings: configurable average consultation duration + sync information.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:queuemate/core/constants/app_colors.dart';
import 'package:queuemate/core/constants/app_constants.dart';
import 'package:queuemate/core/services/sync_service.dart';
import 'package:queuemate/core/utils/date_utils.dart';
import 'package:queuemate/core/utils/snackbar.dart';
import 'package:queuemate/features/authentication/presentation/providers/auth_provider.dart';
import 'package:queuemate/features/settings/presentation/providers/settings_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  double? _value; // slider value being edited

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SettingsProvider>();
    final sync = context.watch<SyncService>();
    final user = context.watch<AuthProvider>().user;
    if (s.isLoading) return const Center(child: CircularProgressIndicator());
    final value = _value ?? s.avgMinutes.toDouble();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: ListView(padding: const EdgeInsets.all(16), children: [
          _card('Average consultation duration', [
            Text('${value.round()} minutes per patient',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.primaryDark)),
            Slider(
              value: value,
              min: AppConstants.minAvgMinutes.toDouble(),
              max: AppConstants.maxAvgMinutes.toDouble(),
              divisions: AppConstants.maxAvgMinutes - AppConstants.minAvgMinutes,
              label: '${value.round()} min',
              onChanged: (v) => setState(() => _value = v),
            ),
            const Text(
              'Estimated wait = patients ahead × this duration.\n${AppConstants.estimateNote}',
              style: TextStyle(fontSize: 12, color: AppColors.textGrey),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                final error = await context.read<SettingsProvider>().save(value.round());
                if (!context.mounted) return;
                if (error == null) {
                  setState(() => _value = null);
                  AppSnack.success(context, 'Average duration saved.');
                } else {
                  AppSnack.error(context, error);
                }
              },
              child: const Text('Save'),
            ),
          ]),
          const SizedBox(height: 14),
          _card('Synchronisation', [
            _row('Connection', sync.isOnline ? 'Online' : 'Offline'),
            _row('Pending changes', '${sync.pendingCount}'),
            _row('Last sync', sync.lastSyncAt == null ? 'Not yet' : AppDateUtils.dateTime(sync.lastSyncAt!)),
            if (sync.lastError != null) _row('Last problem', sync.lastError!),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: sync.isSyncing ? null : sync.syncNow,
              icon: const Icon(Icons.sync),
              label: Text(sync.isSyncing ? 'Syncing…' : 'Sync now'),
            ),
          ]),
          const SizedBox(height: 14),
          _card('Account', [
            _row('Logged in as', user?.email ?? '-'),
            _row('App', '${AppConstants.appName} · single clinic'),
          ]),
        ]),
      ),
    );
  }

  Widget _card(String title, List<Widget> children) => Card(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 10),
            ...children,
          ]),
        ),
      );

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 130, child: Text(k, style: const TextStyle(color: AppColors.textGrey))),
          Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );
}
