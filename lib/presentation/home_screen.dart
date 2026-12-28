// =====================================================================
// PRESENTATION: Home shell (app bar + bottom navigation) with the
// Dashboard tab and the Settings tab. Starts the sync engine after login.
// Other tabs live in queue_screens.dart and add_patient_screen.dart.
// =====================================================================
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:queuemate/data/sync_service.dart';
import 'package:queuemate/domain/domain.dart';
import 'package:queuemate/presentation/add_patient_screen.dart';
import 'package:queuemate/presentation/app_state.dart';
import 'package:queuemate/presentation/common.dart';
import 'package:queuemate/presentation/queue_screens.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  static const _titles = ['Dashboard', 'Patient Queue', 'Add Patient', 'History', 'Settings'];

  @override
  void initState() {
    super.initState();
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
              child: const Text('Log out')),
        ],
      ),
    );
    if (ok == true && mounted) await context.read<AppState>().signOut();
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
        _DashboardTab(onNavigate: (i) => setState(() => _index = i)),
        const QueueTab(),
        const AddPatientScreen(),
        const HistoryTab(),
        const _SettingsTab(),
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

// ----------------------------- DASHBOARD -----------------------------
class _StatCard extends StatelessWidget {
  const _StatCard(this.icon, this.label, this.value, this.color, this.bg);
  final IconData icon;
  final String label, value;
  final Color color, bg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: cardBox(radius: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 12),
          Text(value,
              style: const TextStyle(
                  fontSize: 28, fontWeight: FontWeight.w800, color: C.textDark)),
          Text(label, style: const TextStyle(color: C.textGrey, fontSize: 13)),
        ]),
      );
}

class _DashboardTab extends StatelessWidget {
  const _DashboardTab({required this.onNavigate});
  final void Function(int) onNavigate;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final sync = context.watch<SyncService>();
    if (app.loading) return const Center(child: CircularProgressIndicator());

    final cards = [
      _StatCard(Icons.groups_outlined, 'Registered today', '${app.totalToday}', C.primary, C.infoBg),
      _StatCard(Icons.hourglass_bottom, 'Waiting', '${app.waitingCount}', C.warning, C.warningBg),
      _StatCard(Icons.medical_services_outlined, 'In consultation', '${app.inConsultationCount}', C.purple, C.purpleBg),
      _StatCard(Icons.check_circle_outline, 'Completed', '${app.completedCount}', C.success, C.successBg),
    ];
    final current = app.currentEntry;
    final needsAttention = !sync.isOnline || sync.pendingCount > 0;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: RefreshIndicator(
          onRefresh: app.loadQueue,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text(Fmt.date(DateTime.now()), style: const TextStyle(color: C.textGrey)),
            const Text("Today's overview",
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: C.textDark)),
            const SizedBox(height: 14),
            LayoutBuilder(builder: (context, c) {
              final w = (c.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: cards.map((x) => SizedBox(width: w, child: x)).toList(),
              );
            }),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [C.primary, C.primaryDark]),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('CURRENT TOKEN',
                        style: TextStyle(color: Colors.white70, letterSpacing: 1.2, fontSize: 12)),
                    Text(current?.tokenNumber ?? '—',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 40, fontWeight: FontWeight.w800)),
                    Text(current?.patientName ?? 'No patient being served',
                        style: const TextStyle(color: Colors.white)),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  const Text('New patient wait',
                      style: TextStyle(color: Colors.white70, fontSize: 12)),
                  Text(Fmt.waitText(app.newPatientWait),
                      style: const TextStyle(
                          color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                  Text('Avg ${app.avgMinutes} min / patient',
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ]),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: cardBox(radius: 20),
              child: Row(children: [
                Icon(
                  !sync.isOnline
                      ? Icons.cloud_off
                      : (sync.pendingCount > 0
                          ? Icons.cloud_upload_outlined
                          : Icons.cloud_done_outlined),
                  color: needsAttention ? C.warning : C.success,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      sync.isSyncing
                          ? 'Synchronising…'
                          : !sync.isOnline
                              ? 'Offline mode'
                              : sync.pendingCount > 0
                                  ? 'Sync pending'
                                  : 'Everything is synced',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      !sync.isOnline
                          ? '${sync.pendingCount} change(s) saved on this phone; they upload when internet returns.'
                          : sync.lastError ??
                              (sync.lastSyncAt == null
                                  ? 'Waiting for first sync.'
                                  : 'Last sync ${Fmt.time(sync.lastSyncAt!)}'),
                      style: const TextStyle(fontSize: 12, color: C.textGrey),
                    ),
                  ]),
                ),
                TextButton(
                  onPressed: sync.isSyncing ? null : sync.syncNow,
                  child: const Text('Sync now'),
                ),
              ]),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                  child: FilledButton.icon(
                      onPressed: () => onNavigate(2),
                      icon: const Icon(Icons.person_add_alt_1),
                      label: const Text('Add Patient'))),
              const SizedBox(width: 12),
              Expanded(
                  child: OutlinedButton.icon(
                      onPressed: () => onNavigate(1),
                      icon: const Icon(Icons.list_alt),
                      label: const Text('View Queue'))),
            ]),
            const SizedBox(height: 14),
            const Text(kEstimateNote, style: TextStyle(fontSize: 12, color: C.textGrey)),
          ]),
        ),
      ),
    );
  }
}

// ------------------------------ SETTINGS -----------------------------
class _SettingsTab extends StatefulWidget {
  const _SettingsTab();
  @override
  State<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<_SettingsTab> {
  double? _value; // slider value being edited

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final sync = context.watch<SyncService>();
    final value = _value ?? app.avgMinutes.toDouble();

    Widget card(String title, List<Widget> children) => Container(
          padding: const EdgeInsets.all(16),
          decoration: cardBox(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 10),
            ...children,
          ]),
        );
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 130, child: Text(k, style: const TextStyle(color: C.textGrey))),
            Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600))),
          ]),
        );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: ListView(padding: const EdgeInsets.all(16), children: [
          card('Average consultation duration', [
            Text('${value.round()} minutes per patient',
                style: const TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800, color: C.primaryDark)),
            Slider(
              value: value,
              min: kMinAvg.toDouble(),
              max: kMaxAvg.toDouble(),
              divisions: kMaxAvg - kMinAvg,
              label: '${value.round()} min',
              onChanged: (v) => setState(() => _value = v),
            ),
            const Text('Estimated wait = patients ahead × this duration.\n$kEstimateNote',
                style: TextStyle(fontSize: 12, color: C.textGrey)),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                final error = await context.read<AppState>().saveAverage(value.round());
                if (!context.mounted) return;
                if (error == null) {
                  setState(() => _value = null);
                  showSnack(context, 'Average duration saved.');
                } else {
                  showSnack(context, error, error: true);
                }
              },
              child: const Text('Save'),
            ),
          ]),
          const SizedBox(height: 14),
          card('Synchronisation', [
            row('Connection', sync.isOnline ? 'Online' : 'Offline'),
            row('Pending changes', '${sync.pendingCount}'),
            row('Last sync',
                sync.lastSyncAt == null ? 'Not yet' : Fmt.dateTime(sync.lastSyncAt!)),
            if (sync.lastError != null) row('Last problem', sync.lastError!),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: sync.isSyncing ? null : sync.syncNow,
              icon: const Icon(Icons.sync),
              label: Text(sync.isSyncing ? 'Syncing…' : 'Sync now'),
            ),
          ]),
          const SizedBox(height: 14),
          card('Account', [
            row('Logged in as', app.user?.email ?? '-'),
            row('App', 'QueueMate · single clinic'),
          ]),
        ]),
      ),
    );
  }
}
