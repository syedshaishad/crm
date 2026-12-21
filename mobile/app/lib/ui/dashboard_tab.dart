import 'package:flutter/material.dart';

import '../core/models.dart';
import 'app_scope.dart';
import 'widgets.dart';

const _green = Color(0xFF15803D);
const _red = Color(0xFFB91C1C);

/// Overview fed by `api/v1/dashboard`: money position, 6-month trend, recent
/// invoices and tasks due soon - already scoped to the signed-in user.
class DashboardTab extends StatefulWidget {
  const DashboardTab({super.key});

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  bool _loaded = false;
  bool _loading = true;
  String? _error;
  DashboardSnapshot? _snap;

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
    final res = await AppScope.read(context).get('api/v1/dashboard');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (!res.ok) {
        _error = coreErrorMessage(res.error);
        return;
      }
      _snap = DashboardSnapshot.fromJson((res.data as JsonMap?) ?? const {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final user = state.user;
    final server = state.server;
    final snap = _snap;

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
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
                ),
                Text(state.serverUrl ?? '', style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12)),
              ]),
            ),
          ]),
        ),
        if (_error != null)
          ErrorBanner(message: _error!, onRetry: _load)
        else if (_loading && snap == null)
          const LoadingList()
        else if (snap != null) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(children: [
              Expanded(child: _Metric(label: 'Outstanding', value: money(snap.stat('outstanding')), icon: Icons.hourglass_bottom)),
              const SizedBox(width: 10),
              Expanded(child: _Metric(label: 'Overdue', value: money(snap.stat('overdue')), icon: Icons.warning_amber_rounded, tint: _red)),
              const SizedBox(width: 10),
              Expanded(child: _Metric(label: 'Collected', value: money(snap.stat('collected')), icon: Icons.savings_outlined, tint: _green)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Row(children: [
              Expanded(child: _CountChip(label: 'Clients', value: snap.count('clients'))),
              const SizedBox(width: 8),
              Expanded(child: _CountChip(label: 'Open tasks', value: snap.count('open_tasks'))),
              const SizedBox(width: 8),
              Expanded(child: _CountChip(label: 'Unpaid invoices', value: snap.count('unpaid_invoices'))),
            ]),
          ),
          _TrendCard(trend: snap.trend),
          if (snap.recentInvoices.isNotEmpty)
            SurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.fromLTRB(16, 14, 16, 4), child: Text('Recent invoices', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                for (final inv in snap.recentInvoices)
                  ListTile(
                    dense: true,
                    title: Text('${inv['number'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${inv['client'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(money((inv['total'] as num?) ?? 0), style: const TextStyle(fontWeight: FontWeight.w600)),
                      StatusBadge('${inv['status'] ?? ''}'),
                    ]),
                  ),
              ]),
            ),
          if (snap.dueTasks.isNotEmpty)
            SurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.fromLTRB(16, 14, 16, 4), child: Text('Due this week', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                for (final t in snap.dueTasks)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.task_alt_outlined, size: 20),
                    title: Text('${t['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${t['status'] ?? ''} · ${shortDate(t['due_date'] as String?)}'),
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
  final String value;
  final IconData icon;
  final Color? tint;

  const _Metric({required this.label, required this.value, required this.icon, this.tint});

  @override
  Widget build(BuildContext context) {
    final color = tint ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(height: 10),
        FittedBox(child: Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.5))),
        Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
      ]),
    );
  }
}

class _CountChip extends StatelessWidget {
  final String label;
  final int value;

  const _CountChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('$value', style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(width: 6),
        Flexible(child: Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
    );
  }
}

class _TrendCard extends StatelessWidget {
  final List<JsonMap> trend;

  const _TrendCard({required this.trend});

  @override
  Widget build(BuildContext context) {
    final max = trend.fold<double>(0, (m, row) {
      final inV = ((row['revenue'] as num?) ?? 0).toDouble();
      final outV = ((row['expenses'] as num?) ?? 0).toDouble();
      return [m, inV, outV].reduce((a, b) => a > b ? a : b);
    });
    double barHeight(num v) => max <= 0 ? 2 : 4 + 64 * (v / max);

    return SurfaceCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Last 6 months', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        const Row(children: [
          _LegendDot(color: _green, label: 'Money in'),
          SizedBox(width: 12),
          _LegendDot(color: _red, label: 'Money out'),
        ]),
        const SizedBox(height: 12),
        SizedBox(
          height: 96,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final row in trend)
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(width: 9, height: barHeight((row['revenue'] as num?) ?? 0), decoration: BoxDecoration(color: _green.withValues(alpha: 0.85), borderRadius: const BorderRadius.vertical(top: Radius.circular(3)))),
                    const SizedBox(width: 3),
                    Container(width: 9, height: barHeight((row['expenses'] as num?) ?? 0), decoration: BoxDecoration(color: _red.withValues(alpha: 0.7), borderRadius: const BorderRadius.vertical(top: Radius.circular(3)))),
                  ]),
                  const SizedBox(height: 6),
                  Text('${row['label'] ?? ''}', style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.outline)),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 4),
      Text(label, style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
    ]);
  }
}
