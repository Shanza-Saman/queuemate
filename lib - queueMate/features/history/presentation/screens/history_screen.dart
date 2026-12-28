// Queue History: all visits, newest first, with an optional date filter.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:queuemate/core/constants/app_colors.dart';
import 'package:queuemate/core/utils/date_utils.dart';
import 'package:queuemate/core/widgets/empty_state.dart';
import 'package:queuemate/features/history/presentation/providers/history_provider.dart';
import 'package:queuemate/features/queue/presentation/screens/patient_details_screen.dart';
import 'package:queuemate/features/queue/presentation/widgets/status_chip.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final h = context.watch<HistoryProvider>();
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
                  initialDate: h.selectedDate ?? DateTime.now(),
                  firstDate: DateTime(2024),
                  lastDate: DateTime.now(),
                );
                if (picked != null) h.setDate(picked);
              },
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(h.selectedDate == null
                  ? 'Filter by date'
                  : AppDateUtils.date(h.selectedDate!)),
            ),
          ),
          if (h.selectedDate != null)
            IconButton(
              tooltip: 'Clear filter',
              onPressed: () => h.setDate(null),
              icon: const Icon(Icons.close),
            ),
        ]),
      ),
      Expanded(child: _list(context, h)),
    ]);
  }

  Widget _list(BuildContext context, HistoryProvider h) {
    if (h.isLoading) return const Center(child: CircularProgressIndicator());
    if (h.entries.isEmpty) {
      return const EmptyState(
        icon: Icons.history,
        title: 'No history found',
        message: 'Registered patients will be listed here.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: h.entries.length,
      itemBuilder: (context, i) {
        final e = h.entries[i];
        return Card(
          elevation: 0,
          color: Colors.white,
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.border),
          ),
          child: ListTile(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PatientDetailsScreen(entryId: e.id))),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            leading: CircleAvatar(
              backgroundColor: StatusStyle.background(e.status),
              child: Text(e.tokenNumber.split('-').first,
                  style: TextStyle(
                      fontWeight: FontWeight.w800, color: StatusStyle.color(e.status))),
            ),
            title: Text('${e.tokenNumber}  ·  ${e.patientName}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Registered ${AppDateUtils.dateTime(e.registeredAt)}'
                '${e.completedAt != null ? '\nCompleted ${AppDateUtils.dateTime(e.completedAt!)}' : ''}',
                style: const TextStyle(fontSize: 12),
              ),
            ),
            trailing: StatusChip(e.status),
          ),
        );
      },
    );
  }
}
