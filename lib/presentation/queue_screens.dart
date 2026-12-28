// =====================================================================
// PRESENTATION: Queue tab, Patient Details screen and History tab.
// Queue: filters + live list + "Call Next Patient".
// Details: patient info, queue info and ONLY the actions that are valid.
// History: all visits, newest first, optional date filter.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:queuemate/domain/domain.dart';
import 'package:queuemate/presentation/app_state.dart';
import 'package:queuemate/presentation/common.dart';

// ------------------------------- QUEUE TAB ---------------------------
class QueueTab extends StatelessWidget {
  const QueueTab({super.key});

  static const _labels = {
    QueueFilter.all: 'All',
    QueueFilter.waiting: 'Waiting',
    QueueFilter.inConsultation: 'In Consultation',
    QueueFilter.completed: 'Completed',
    QueueFilter.skipped: 'Skipped',
  };

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final error = await context.read<AppState>().callNext();
          if (!context.mounted) return;
          error == null
              ? showSnack(context, 'Next patient called.')
              : showSnack(context, error, error: true);
        },
        icon: const Icon(Icons.campaign_outlined),
        label: const Text('Call Next Patient'),
      ),
      body: Column(children: [
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            children: QueueFilter.values
                .map((f) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(_labels[f]!),
                        selected: app.filter == f,
                        onSelected: (_) => app.setFilter(f),
                      ),
                    ))
                .toList(),
          ),
        ),
        Expanded(child: _list(context, app)),
      ]),
    );
  }

  Widget _list(BuildContext context, AppState app) {
    if (app.loading) return const Center(child: CircularProgressIndicator());
    final list = app.filtered;
    if (list.isEmpty) {
      return const EmptyState(
        icon: Icons.groups_outlined,
        title: 'No patients here',
        message: 'Registered patients will appear in this list.',
      );
    }
    return RefreshIndicator(
      onRefresh: app.loadQueue,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
        itemCount: list.length,
        itemBuilder: (context, i) {
          final e = list[i];
          return _QueueTile(
            entry: e,
            position: app.positionOf(e),
            wait: app.waitOf(e),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PatientDetailsScreen(entryId: e.id))),
          );
        },
      ),
    );
  }
}

class _QueueTile extends StatelessWidget {
  const _QueueTile(
      {required this.entry, required this.position, required this.wait, required this.onTap});
  final QueueEntry entry;
  final int? position, wait;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(entry.status);
    final synced = entry.syncStatus == kSynced;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: cardBox(radius: 16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 62,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                  color: statusBg(entry.status), borderRadius: BorderRadius.circular(14)),
              child: Column(children: [
                Text('TOKEN', style: TextStyle(fontSize: 9, letterSpacing: 1, color: color)),
                Text(entry.tokenNumber,
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800, color: color)),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(entry.patientName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700, color: C.textDark)),
                const SizedBox(height: 3),
                Text('Registered ${Fmt.time(entry.registeredAt)}',
                    style: const TextStyle(fontSize: 12, color: C.textGrey)),
                if (position != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text('Position #$position · ${Fmt.waitText(wait ?? 0)}',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: C.primaryDark)),
                  ),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              StatusChip(entry.status),
              const SizedBox(height: 8),
              Icon(synced ? Icons.cloud_done_outlined : Icons.cloud_upload_outlined,
                  size: 16, color: synced ? C.success : C.warning),
            ]),
          ]),
        ),
      ),
    );
  }
}

// --------------------------- DETAILS SCREEN --------------------------
class PatientDetailsScreen extends StatefulWidget {
  const PatientDetailsScreen({super.key, required this.entryId});
  final String entryId;
  @override
  State<PatientDetailsScreen> createState() => _PatientDetailsScreenState();
}

class _PatientDetailsScreenState extends State<PatientDetailsScreen> {
  Patient? _patient;

  @override
  void initState() {
    super.initState();
    _loadPatient();
  }

  Future<void> _loadPatient() async {
    final app = context.read<AppState>();
    final e = app.findEntry(widget.entryId);
    if (e == null) return;
    final p = await app.db.patient(e.patientId);
    if (mounted) setState(() => _patient = p);
  }

  @override
  Widget build(BuildContext context) {
    // watch => the screen refreshes itself when the status changes
    final app = context.watch<AppState>();
    final e = app.findEntry(widget.entryId);
    final p = _patient;

    return Scaffold(
      appBar: AppBar(title: const Text('Patient Details')),
      body: e == null
          ? const Center(child: Text('This record no longer exists.'))
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  _header(e),
                  const SizedBox(height: 14),
                  _card('Patient information', [
                    _row('Name', e.patientName),
                    _row('Age', p == null ? '-' : '${p.age} years'),
                    _row('Gender', p?.gender ?? '-'),
                    _row('Contact', _dash(p?.contact)),
                    _row('Reason for visit', _dash(p?.reason)),
                  ]),
                  const SizedBox(height: 14),
                  _card('Queue information', [
                    _row('Registered', Fmt.dateTime(e.registeredAt)),
                    _row('Queue position',
                        app.positionOf(e) == null ? 'Not in queue' : '#${app.positionOf(e)}'),
                    _row('Estimated wait',
                        app.waitOf(e) == null ? '-' : Fmt.waitText(app.waitOf(e)!)),
                    if (e.calledAt != null) _row('Called at', Fmt.time(e.calledAt!)),
                    if (e.startedAt != null)
                      _row('Consultation started', Fmt.time(e.startedAt!)),
                    if (e.completedAt != null)
                      _row('Completed at', Fmt.time(e.completedAt!)),
                    _row('Sync', e.syncStatus == kSynced ? 'Uploaded' : 'Waiting to sync'),
                  ]),
                  const SizedBox(height: 8),
                  const Text(kEstimateNote,
                      style: TextStyle(fontSize: 12, color: C.textGrey)),
                  const SizedBox(height: 18),
                  ..._actions(context, e),
                ]),
              ),
            ),
    );
  }

  String _dash(String? v) => (v == null || v.isEmpty) ? '-' : v;

  Widget _header(QueueEntry e) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [C.primary, C.primaryDark]),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('TOKEN NUMBER',
                  style: TextStyle(color: Colors.white70, letterSpacing: 1.2, fontSize: 12)),
              Text(e.tokenNumber,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 38, fontWeight: FontWeight.w800)),
              Text(e.patientName, style: const TextStyle(color: Colors.white, fontSize: 16)),
            ]),
          ),
          StatusChip(e.status),
        ]),
      );

  Widget _card(String title, List<Widget> rows) => Container(
        padding: const EdgeInsets.all(16),
        decoration: cardBox(radius: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 15, color: C.primaryDark)),
          const SizedBox(height: 8),
          ...rows,
        ]),
      );

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 130, child: Text(k, style: const TextStyle(color: C.textGrey))),
          Expanded(
              child: Text(v,
                  style: const TextStyle(fontWeight: FontWeight.w600, color: C.textDark))),
        ]),
      );

  List<Widget> _actions(BuildContext context, QueueEntry e) {
    final app = context.read<AppState>();

    Future<void> run(QueueStatus to, String ok) async {
      final error = await app.changeStatus(e.id, to);
      if (!context.mounted) return;
      error == null ? showSnack(context, ok) : showSnack(context, error, error: true);
    }

    switch (e.status) {
      case QueueStatus.waiting:
        return [
          const Text('Use "Call Next Patient" on the queue screen to call patients in order.',
              style: TextStyle(color: C.textGrey)),
          const SizedBox(height: 12),
          OutlinedButton.icon(
              onPressed: () => run(QueueStatus.skipped, 'Patient skipped.'),
              icon: const Icon(Icons.skip_next),
              label: const Text('Skip Patient')),
        ];
      case QueueStatus.called:
        return [
          FilledButton.icon(
              onPressed: () => run(QueueStatus.inConsultation, 'Consultation started.'),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start Consultation')),
          const SizedBox(height: 10),
          OutlinedButton.icon(
              onPressed: () => run(QueueStatus.skipped, 'Patient skipped.'),
              icon: const Icon(Icons.skip_next),
              label: const Text('Skip Patient')),
        ];
      case QueueStatus.inConsultation:
        return [
          FilledButton.icon(
              onPressed: () => run(QueueStatus.completed, 'Consultation completed.'),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Complete Consultation')),
        ];
      case QueueStatus.skipped:
        return [
          FilledButton.icon(
              onPressed: () =>
                  run(QueueStatus.waiting, 'Patient returned to the back of the queue.'),
              icon: const Icon(Icons.undo),
              label: const Text('Return to Waiting Queue')),
        ];
      case QueueStatus.completed:
        return [
          const Text('This consultation is complete. No further actions available.',
              style: TextStyle(color: C.textGrey)),
        ];
    }
  }
}

// ------------------------------ HISTORY TAB --------------------------
class HistoryTab extends StatelessWidget {
  const HistoryTab({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: app.historyDate ?? DateTime.now(),
                  firstDate: DateTime(2024),
                  lastDate: DateTime.now(),
                );
                if (picked != null) app.setHistoryDate(picked);
              },
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(app.historyDate == null
                  ? 'Filter by date'
                  : Fmt.date(app.historyDate!)),
            ),
          ),
          if (app.historyDate != null)
            IconButton(
                tooltip: 'Clear filter',
                onPressed: () => app.setHistoryDate(null),
                icon: const Icon(Icons.close)),
        ]),
      ),
      Expanded(
        child: app.historyEntries.isEmpty
            ? const EmptyState(
                icon: Icons.history,
                title: 'No history found',
                message: 'Registered patients will be listed here.')
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: app.historyEntries.length,
                itemBuilder: (context, i) {
                  final e = app.historyEntries[i];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: cardBox(radius: 16),
                    child: ListTile(
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => PatientDetailsScreen(entryId: e.id))),
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      leading: CircleAvatar(
                        backgroundColor: statusBg(e.status),
                        child: Text(e.tokenNumber.split('-').first,
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: statusColor(e.status))),
                      ),
                      title: Text('${e.tokenNumber}  ·  ${e.patientName}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Registered ${Fmt.dateTime(e.registeredAt)}'
                          '${e.completedAt != null ? '\nCompleted ${Fmt.dateTime(e.completedAt!)}' : ''}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      trailing: StatusChip(e.status),
                    ),
                  );
                },
              ),
      ),
    ]);
  }
}
