// Main screen after login: app bar (sync badge + logout) and bottom navigation.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:queuemate/core/services/sync_service.dart';
import 'package:queuemate/core/widgets/sync_badge.dart';
import 'package:queuemate/features/authentication/presentation/providers/auth_provider.dart';
import 'package:queuemate/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:queuemate/features/history/presentation/screens/history_screen.dart';
import 'package:queuemate/features/patients/presentation/screens/add_patient_screen.dart';
import 'package:queuemate/features/queue/presentation/screens/queue_screen.dart';
import 'package:queuemate/features/settings/presentation/screens/settings_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  static const _titles = ['Dashboard', 'Patient Queue', 'Add Patient', 'History', 'Settings'];

  @override
  void initState() {
    super.initState();
    // Start the sync engine once the receptionist is logged in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<SyncService>().start();
    });
  }

  Future<void> _logout() async {
    final pending = context.read<SyncService>().pendingCount;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Log out?'),
        content: Text(pending > 0
            ? '$pending change(s) are still waiting to sync. They stay safely on this phone and upload after you log in again with internet.'
            : 'You will need to log in again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(90, 42)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await context.read<AuthProvider>().signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        actions: [
          const SyncBadge(),
          IconButton(tooltip: 'Log out', onPressed: _logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: IndexedStack(index: _index, children: [
        DashboardScreen(onNavigate: (i) => setState(() => _index = i)),
        const QueueScreen(),
        const AddPatientScreen(),
        const HistoryScreen(),
        const SettingsScreen(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.format_list_numbered), label: 'Queue'),
          NavigationDestination(icon: Icon(Icons.person_add_alt_1_outlined), selectedIcon: Icon(Icons.person_add_alt_1), label: 'Add'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}
