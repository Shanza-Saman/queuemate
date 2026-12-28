// Root widget: theme + decides between Login and Home using the saved session.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:queuemate/core/constants/app_constants.dart';
import 'package:queuemate/core/di/injection.dart';
import 'package:queuemate/core/theme/app_theme.dart';
import 'package:queuemate/features/authentication/presentation/providers/auth_provider.dart';
import 'package:queuemate/features/authentication/presentation/screens/login_screen.dart';
import 'package:queuemate/features/dashboard/presentation/screens/home_shell.dart';

class QueueMateApp extends StatelessWidget {
  const QueueMateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: buildProviders(),
      child: MaterialApp(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: Consumer<AuthProvider>(
          builder: (_, auth, __) =>
              auth.isLoggedIn ? const HomeShell() : const LoginScreen(),
        ),
      ),
    );
  }
}
