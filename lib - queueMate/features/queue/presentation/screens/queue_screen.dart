// Patient Queue screen: filter chips + live list + "Call Next Patient".
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:queuemate/core/utils/snackbar.dart';
import 'package:queuemate/core/widgets/empty_state.dart';
import 'package:queuemate/features/queue/presentation/providers/queue_provider.dart';
import 'package:queuemate/features/queue/presentation/screens/patient_details_screen.dart';
import 'package:queuemate/features/queue/presentation/widgets/queue_tile.dart';

class QueueScreen extends StatelessWidget {
  const QueueScreen({super.key});

  static const _labels = {
    QueueFilter.all: 'All',
    QueueFilter.waiting: 'Waiting',
    QueueFilter.inConsultation: 'In Consultation',
    QueueFilter.completed: 'Completed',
    QueueFilter.skipped: 'Skipped',
  };

  @override
  Widget build(BuildContext context) {
    final q = context.watch<QueueProvider>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final error = await context.read<QueueProvider>().callNext();
          if (!context.mounted) return;
          if (error != null) {
            AppSnack.error(context, error);
          } else {
            AppSnack.success(context, 'Next patient called.');
          }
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
            children: QueueFilter.values.map((f) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(_labels[f]!),
                  selected: q.filter == f,
                  onSelected: (_) => q.setFilter(f),
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(child: _body(context, q)),
      ]),
    );
  }

  Widget _body(BuildContext context, QueueProvider q) {
    if (q.isLoading) return const Center(child: CircularProgressIndicator());
    if (q.loadError != null) {
      return EmptyState(
          icon: Icons.error_outline, title: 'Something went wrong', message: q.loadError!);
    }
    final list = q.filtered;
    if (list.isEmpty) {
      return const EmptyState(
        icon: Icons.groups_outlined,
        title: 'No patients here',
        message: 'Registered patients will appear in this list.',
      );
    }
    return RefreshIndicator(
      onRefresh: q.load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
        itemCount: list.length,
        itemBuilder: (context, i) {
          final e = list[i];
          return QueueTile(
            entry: e,
            position: q.positionOf(e),
            waitMinutes: q.waitMinutesOf(e),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PatientDetailsScreen(entryId: e.id))),
          );
        },
      ),
    );
  }
}
