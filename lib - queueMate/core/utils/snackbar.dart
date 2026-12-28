// One place for success / error notifications.
import 'package:flutter/material.dart';
import 'package:queuemate/core/constants/app_colors.dart';

class AppSnack {
  static void success(BuildContext c, String m) => _show(c, m, AppColors.success);
  static void error(BuildContext c, String m) => _show(c, m, AppColors.danger);
  static void info(BuildContext c, String m) => _show(c, m, AppColors.primaryDark);

  static void _show(BuildContext c, String m, Color color) {
    ScaffoldMessenger.of(c)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(m),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
  }
}
