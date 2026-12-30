import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import 'app_scope.dart';
import 'client_form.dart';
import 'clients_tab.dart';
import 'dashboard_tab.dart';
import 'document_form.dart';
import 'invoices_tab.dart';
import 'more_tab.dart';
import 'project_form.dart';
import 'search_screen.dart';
import 'task_form.dart';
import 'tasks_tab.dart';

/// Signed-in shell: dashboard + the core registers in a bottom nav.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  int _epoch = 0;

  static const _titles = ['Dashboard', 'Clients', 'Invoices', 'Tasks', 'More'];

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final tabs = [
      DashboardTab(onOpenTab: (i) => setState(() => _tab = i)),
      ClientsTab(refreshToken: _epoch),
      InvoicesTab(refreshToken: _epoch),
      TasksTab(refreshToken: _epoch),
      const MoreTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_tab], style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.3)),
        actions: [
          IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: FilledButton.icon(
              onPressed: () => _showCreateMenu(context, state),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: GestureDetector(
              onTap: () => _showAccount(context, state),
              child: CircleAvatar(
                radius: 17,
                backgroundColor: Theme.of(context).colorScheme.primary,
                child: Text(state.user?.initials ?? '?', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(index: _tab, children: tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'Clients'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Invoices'),
          NavigationDestination(icon: Icon(Icons.task_alt_outlined), selectedIcon: Icon(Icons.task_alt), label: 'Tasks'),
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view), label: 'More'),
        ],
      ),
    );
  }

  /// Universal create menu, mirroring the web dashboard's "New" dropdown
  /// (minus meetings, which has no mobile API yet). Items the user has no
  /// full permission for are hidden, like the web's canCreate gates.
  Future<void> _showCreateMenu(BuildContext context, AppState state) async {
    final user = state.user;
    bool can(String module) => user?.canFull(module) ?? false;

    final entries = <(String, IconData, String, int)>[
      if (can('sales')) ('client', Icons.people_outline, 'New client', 1),
      if (can('sales')) ('proposal', Icons.description_outlined, 'New proposal', 4),
      if (can('work')) ('project', Icons.folder_outlined, 'New project', 4),
      if (can('work')) ('task', Icons.task_alt_outlined, 'New task', 3),
      if (can('billing')) ('invoice', Icons.receipt_long_outlined, 'New invoice', 2),
      if (can('billing')) ('payment', Icons.payments_outlined, 'Record payment', 2),
    ];

    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.fromLTRB(8, 0, 8, 8), child: Text('Create', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            if (entries.isEmpty)
              const Padding(padding: EdgeInsets.all(12), child: Text('Nothing here you have permission to create.'))
            else
              for (final e in entries)
                ListTile(
                  leading: Icon(e.$2),
                  title: Text(e.$3),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () => Navigator.of(sheetContext).pop(e.$1),
                ),
          ]),
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;

    if (picked == 'payment') {
      final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const InvoicePickerScreen()));
      if (saved == true && mounted) {
        setState(() {
          _epoch++;
          _tab = 2;
        });
      }
      return;
    }

    final (form, tab) = switch (picked) {
      'client' => (const ClientFormScreen(), 1),
      'proposal' => (const DocumentFormScreen(kind: DocKind.proposal), 4),
      'project' => (const ProjectFormScreen(), 4),
      'task' => (const TaskFormScreen(), 3),
      'invoice' => (const DocumentFormScreen(kind: DocKind.invoice), 2),
      _ => (const SizedBox.shrink(), 0),
    };
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => form));
    if (saved == true && mounted) {
      setState(() {
        _epoch++;
        _tab = tab;
      });
    }
  }

  void _showAccount(BuildContext context, AppState state) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => ListenableBuilder(
        listenable: state,
        builder: (context, _) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: Theme.of(context).colorScheme.primary,
                child: Text(state.user?.initials ?? '?', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(state.user?.name ?? '', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  Text('${state.user?.email ?? ''} · ${state.user?.role ?? ''}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
                ]),
              ),
            ]),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            Row(children: [
              Icon(Icons.dns_outlined, size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(child: Text(state.serverUrl ?? '', style: const TextStyle(fontSize: 13))),
            ]),
            if (state.server != null) ...[
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 26),
                child: Text('${state.server!.name} · v${state.server!.version}', style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ),
            ],
            const SizedBox(height: 16),
            const Text('Appearance', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto_outlined, size: 16)),
                ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_outlined, size: 16)),
                ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_outlined, size: 16)),
              ],
              selected: {state.themeMode},
              onSelectionChanged: (selection) => state.setThemeMode(selection.first),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () async {
                Navigator.of(sheetContext).pop();
                await state.signOut();
              },
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Sign out'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            ),
          ])),
        ),
        ),
      ),
    );
  }
}
