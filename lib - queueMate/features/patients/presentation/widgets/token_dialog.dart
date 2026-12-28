// Dialog shown after registration: displays the generated token.
import 'package:flutter/material.dart';
import 'package:queuemate/core/constants/app_colors.dart';
import 'package:queuemate/core/constants/app_constants.dart';
import 'package:queuemate/core/utils/date_utils.dart';

Future<void> showTokenDialog(
  BuildContext context, {
  required String token,
  required String name,
  required int? position,
  required int? waitMinutes,
}) {
  return showDialog(
    context: context,
    builder: (_) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Row(children: [
        Icon(Icons.check_circle, color: AppColors.success),
        SizedBox(width: 8),
        Text('Patient Registered'),
      ]),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
              color: AppColors.lightBlue, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            const Text('TOKEN NUMBER',
                style: TextStyle(letterSpacing: 1.2, color: AppColors.textGrey, fontSize: 12)),
            Text(token,
                style: const TextStyle(
                    fontSize: 44, fontWeight: FontWeight.w800, color: AppColors.primaryDark)),
            Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ),
        const SizedBox(height: 14),
        if (position != null) Text('Queue position: #$position'),
        if (waitMinutes != null)
          Text('Estimated wait: ${AppDateUtils.waitText(waitMinutes)}',
              style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        const Text(AppConstants.estimateNote,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: AppColors.textGrey)),
      ]),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(100, 44)),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}
