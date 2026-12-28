// Colour + label for each queue status, and a small chip widget.
import 'package:flutter/material.dart';
import 'package:queuemate/core/constants/app_colors.dart';
import 'package:queuemate/features/queue/domain/entities/queue_entry.dart';

class StatusStyle {
  static String label(QueueStatus s) {
    switch (s) {
      case QueueStatus.waiting:
        return 'Waiting';
      case QueueStatus.called:
        return 'Called';
      case QueueStatus.inConsultation:
        return 'In Consultation';
      case QueueStatus.completed:
        return 'Completed';
      case QueueStatus.skipped:
        return 'Skipped';
    }
  }

  static Color color(QueueStatus s) {
    switch (s) {
      case QueueStatus.waiting:
        return AppColors.warning;
      case QueueStatus.called:
        return AppColors.purple;
      case QueueStatus.inConsultation:
        return AppColors.primary;
      case QueueStatus.completed:
        return AppColors.success;
      case QueueStatus.skipped:
        return AppColors.danger;
    }
  }

  static Color background(QueueStatus s) {
    switch (s) {
      case QueueStatus.waiting:
        return AppColors.warningBg;
      case QueueStatus.called:
        return AppColors.purpleBg;
      case QueueStatus.inConsultation:
        return AppColors.infoBg;
      case QueueStatus.completed:
        return AppColors.successBg;
      case QueueStatus.skipped:
        return AppColors.dangerBg;
    }
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final QueueStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: StatusStyle.background(status),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        StatusStyle.label(status),
        style: TextStyle(
          color: StatusStyle.color(status),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
