import 'package:flutter/material.dart';

import '../core/models.dart';
import 'app_scope.dart';
import 'widgets.dart';

/// Overview: who you are, your server, and the size of the core registers
/// (counts come from the list endpoints' pagination meta).
class DashboardTab extends StatefulWidget {
  const DashboardTab({super.key});

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  bool _loaded = false;
  bool _loading = true;
  String? _error;
  int? _clients;
  int? _invoices;
  int? _tasks;
  List<Invoice> _recentInvoices = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = AppScope.read(context);
    final results = await Future.wait([
      state.get('api/v1/clients?per_page=1'),
      state.get('api/v1/invoices?per_page=5'),
      state.get('api/v1/tasks?per_page=1'),
    ]);
    if (!mounted) return;
    final failed = results.where((r) => !r.ok).toList();
    setState(() {
      _loading = false;
      if (failed.isNotEmpty) {
        _error = coreErrorMessage(failed.first.error);
        return;
      }
      int totalOf(dynamic data) => (((data as Map<String, dynamic>?)?['meta'] as Map<String, dynamic>?)?['total'] as num?)?.toInt() ?? 0;
      _clients = totalOf(results[0].data);
      _invoices = totalOf(results[1].data);
      _tasks = totalOf(results[2].data);
      final invoices = ((results[1].data as Map<String, dynamic>)['data'] as List? ?? const []);
      _recentInvoices = invoices.map((e) => Invoice.fromJson(e as Map<String, dynamic>)).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final user = state.user;
    final server = state.server;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: [
        SurfaceCard(
          child: Row(children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: Theme.of(context).colorScheme.primary,
              child: Text(user?.initials ?? '?', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Welcome back, ${user?.name.split(' ').first ?? ''}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  server == null ? 'Connected to your server' : '${server.name} · v${server.version}',
                  style: const TextStyle(color: Colors.black54, fontSize: 13),
                ),
                Text(state.serverUrl ?? '', style: const TextStyle(color: Colors.black38, fontSize: 12)),
              ]),
            ),
          ]),
        ),
        if (_error != null)
          ErrorBanner(message: _error!, onRetry: _load)
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(children: [
              Expanded(child: _Metric(label: 'Clients', value: _loading ? null : '$_clients', icon: Icons.people_outline)),
              const SizedBox(width: 10),
              Expanded(child: _Metric(label: 'Invoices', value: _loading ? null : '$_invoices', icon: Icons.receipt_long_outlined)),
              const SizedBox(width: 10),
              Expanded(child: _Metric(label: 'Tasks', value: _loading ? null : '$_tasks', icon: Icons.task_alt_outlined)),
            ]),
          ),
        if (_recentInvoices.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 6),
            child: Text('Recent invoices', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          ),
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final inv in _recentInvoices)
                ListTile(
                  dense: true,
                  title: Text(inv.number, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(inv.client ?? ''),
                  trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(money(inv.total), style: const TextStyle(fontWeight: FontWeight.w600)),
                    StatusBadge(inv.status),
                  ]),
                ),
            ]),
          ),
        ],
      ]),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String? value;
  final IconData icon;

  const _Metric({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 10),
        Text(value ?? '…', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        Text(label, style: const TextStyle(color: Colors.black54, fontSize: 12.5)),
      ]),
    );
  }
}
