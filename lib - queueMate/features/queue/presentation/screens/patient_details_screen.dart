// Patient Details: info + queue info + the actions allowed for the status.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:queuemate/core/constants/app_colors.dart';
import 'package:queuemate/core/constants/app_constants.dart';
import 'package:queuemate/core/services/data_change_notifier.dart';
import 'package:queuemate/core/utils/date_utils.dart';
import 'package:queuemate/core/utils/snackbar.dart';
import 'package:queuemate/features/patients/domain/usecases/get_patient.dart';
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';
import 'package:queuemate/features/queue/domain/usecases/queue_usecases.dart';
import 'package:queuemate/features/queue/presentation/providers/patient_details_provider.dart';
import 'package:queuemate/features/queue/presentation/providers/queue_provider.dart';
import 'package:queuemate/features/queue/presentation/widgets/status_chip.dart';
import 'package:queuemate/features/settings/domain/usecases/settings_usecases.dart';

class PatientDetailsScreen extends StatelessWidget {
  const PatientDetailsScreen({super.key, required this.entryId});
  final String entryId;

  @override
  Widget build(BuildContext context) {
    // The provider lives only as long as this screen.
    return ChangeNotifierProvider(
      create: (ctx) => PatientDetailsProvider(
        entryId: entryId,
        getEntry: ctx.read<GetQueueEntry>(),
        getPatient: ctx.read<GetPatient>(),
        getQueue: ctx.read<GetQueueForDate>(),
        getAverage: ctx.read<GetAverageDuration>(),
        changes: ctx.read<DataChangeNotifier>(),
      ),
      child: const _DetailsView(),
    );
  }
}

class _DetailsView extends StatelessWidget {
  const _DetailsView();

  @override
  Widget build(BuildContext context) {
    final d = context.watch<PatientDetailsProvider>();
    final entry = d.entry;
    final patient = d.patient;

    return Scaffold(
      appBar: AppBar(title: const Text('Patient Details')),
      body: d.isLoading
          ? const Center(child: CircularProgressIndicator())
          : entry == null
              ? const Center(child: Text('This record no longer exists.'))
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: ListView(padding: const EdgeInsets.all(16), children: [
                      _header(entry),
                      const SizedBox(height: 14),
                      _card('Patient information', [
                        _row('Name', entry.patientName),
                        _row('Age', patient == null ? '-' : '${patient.age} years'),
                        _row('Gender', patient?.gender ?? '-'),
                        _row('Contact', _orDash(patient?.contact)),
                        _row('Reason for visit', _orDash(patient?.reason)),
                      ]),
                      const SizedBox(height: 14),
                      _card('Queue information', [
                        _row('Registered', AppDateUtils.dateTime(entry.registeredAt)),
                        _row('Queue position',
                            d.position == null ? 'Not in queue' : '#${d.position}'),
                        _row('Estimated wait',
                            d.waitMinutes == null ? '-' : AppDateUtils.waitText(d.waitMinutes!)),
                        if (entry.calledAt != null)
                          _row('Called at', AppDateUtils.time(entry.calledAt!)),
                        if (entry.startedAt != null)
                          _row('Consultation started', AppDateUtils.time(entry.startedAt!)),
                        if (entry.completedAt != null)
                          _row('Completed at', AppDateUtils.time(entry.completedAt!)),
                        _row('Sync', entry.syncStatus.name == 'synced'
                            ? 'Uploaded'
                            : 'Waiting to sync'),
                      ]),
                      const SizedBox(height: 8),
                      const Text(AppConstants.estimateNote,
                          style: TextStyle(fontSize: 12, color: AppColors.textGrey)),
                      const SizedBox(height: 18),
                      ..._actions(context, entry),
                    ]),
                  ),
                ),
    );
  }

  String _orDash(String? v) => (v == null || v.isEmpty) ? '-' : v;

  Widget _header(QueueEntry e) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [AppColors.primary, AppColors.primaryDark]),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('TOKEN NUMBER',
                  style: TextStyle(color: Colors.white70, letterSpacing: 1.2, fontSize: 12)),
              const SizedBox(height: 4),
              Text(e.tokenNumber,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 38, fontWeight: FontWeight.w800)),
              Text(e.patientName,
                  style: const TextStyle(color: Colors.white, fontSize: 16)),
            ]),
          ),
          StatusChip(e.status),
        ]),
      );

  Widget _card(String title, List<Widget> rows) => Card(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.primaryDark)),
            const SizedBox(height: 8),
            ...rows,
          ]),
        ),
      );

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 130,
              child: Text(k, style: const TextStyle(color: AppColors.textGrey))),
          Expanded(
              child: Text(v,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, color: AppColors.textDark))),
        ]),
      );

  /// Only the actions that are valid for the current status are shown.
  List<Widget> _actions(BuildContext context, QueueEntry e) {
    final q = context.read<QueueProvider>();

    Future<void> run(Future<String?> Function() action, String okMessage) async {
      final error = await action();
      if (!context.mounted) return;
      error == null ? AppSnack.success(context, okMessage) : AppSnack.error(context, error);
    }

    switch (e.status) {
      case QueueStatus.waiting:
        return [
          const Text('Use "Call Next Patient" on the queue screen to call patients in order.',
              style: TextStyle(color: AppColors.textGrey)),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => run(() => q.skip(e.id), 'Patient skipped.'),
            icon: const Icon(Icons.skip_next),
            label: const Text('Skip Patient'),
          ),
        ];
      case QueueStatus.called:
        return [
          FilledButton.icon(
            onPressed: () => run(() => q.start(e.id), 'Consultation started.'),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Start Consultation'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => run(() => q.skip(e.id), 'Patient skipped.'),
            icon: const Icon(Icons.skip_next),
            label: const Text('Skip Patient'),
          ),
        ];
      case QueueStatus.inConsultation:
        return [
          FilledButton.icon(
            onPressed: () => run(() => q.complete(e.id), 'Consultation completed.'),
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Complete Consultation'),
          ),
        ];
      case QueueStatus.skipped:
        return [
          FilledButton.icon(
            onPressed: () =>
                run(() => q.returnToQueue(e.id), 'Patient returned to the back of the queue.'),
            icon: const Icon(Icons.undo),
            label: const Text('Return to Waiting Queue'),
          ),
        ];
      case QueueStatus.completed:
        return [
          const Text('This consultation is complete. No further actions available.',
              style: TextStyle(color: AppColors.textGrey)),
        ];
    }
  }
}
