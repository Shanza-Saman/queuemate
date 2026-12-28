// One row in the queue list.
import 'package:flutter/material.dart';
import 'package:queuemate/core/constants/app_colors.dart';
import 'package:queuemate/core/utils/date_utils.dart';
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';
import 'package:queuemate/features/queue/presentation/widgets/status_chip.dart';

class QueueTile extends StatelessWidget {
  const QueueTile({
    super.key,
    required this.entry,
    required this.position,
    required this.waitMinutes,
    required this.onTap,
  });

  final QueueEntry entry;
  final int? position; // null when not in the active queue
  final int? waitMinutes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = StatusStyle.color(entry.status);
    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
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
                color: StatusStyle.background(entry.status),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(children: [
                Text('TOKEN',
                    style: TextStyle(
                        fontSize: 9, letterSpacing: 1, color: color)),
                const SizedBox(height: 2),
                Text(entry.tokenNumber,
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800, color: color)),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.patientName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark)),
                  const SizedBox(height: 3),
                  Text('Registered ${AppDateUtils.time(entry.registeredAt)}',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textGrey)),
                  if (position != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Position #$position · ${AppDateUtils.waitText(waitMinutes ?? 0)}',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryDark),
                    ),
                  ],
                ],
              ),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              StatusChip(entry.status),
              const SizedBox(height: 8),
              Icon(
                entry.syncStatus.name == 'synced'
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_upload_outlined,
                size: 16,
                color: entry.syncStatus.name == 'synced'
                    ? AppColors.success
                    : AppColors.warning,
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
