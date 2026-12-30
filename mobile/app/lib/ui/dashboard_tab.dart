import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'app_scope.dart';
import 'invoices_tab.dart';
import 'tasks_tab.dart';
import 'theme.dart';
import 'widgets.dart';

const _green = Color(0xFF15803D);
const _red = Color(0xFFB91C1C);

/// Overview fed by `api/v1/dashboard`: money position, 6-month trend, recent
/// invoices and tasks due soon - already scoped to the signed-in user.
class DashboardTab extends StatefulWidget {
  /// Switch to another bottom-nav tab (count chips use this).
  final void Function(int tab)? onOpenTab;

  const DashboardTab({super.key, this.onOpenTab});

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  bool _loaded = false;
  bool _loading = true;
  bool _stale = false;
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
      _stale = res.stale;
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
        _Hero(
          userName: user?.name.split(' ').first ?? '',
          initials: user?.initials ?? '?',
          serverLine: server == null ? 'Connected to your server' : '${server.name} · v${server.version}',
          serverUrl: state.serverUrl ?? '',
          snap: snap,
        ),
        if (_stale) const StaleBanner(),
        if (_error != null)
          ErrorBanner(message: _error!, onRetry: _load)
        else if (_loading && snap == null)
          const LoadingList()
        else if (snap != null) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Row(children: [
              Expanded(child: _CountChip(label: 'Clients', value: snap.count('clients'), onTap: () => widget.onOpenTab?.call(1))),
              const SizedBox(width: 8),
              Expanded(child: _CountChip(label: 'Open tasks', value: snap.count('open_tasks'), onTap: () => widget.onOpenTab?.call(3))),
              const SizedBox(width: 8),
              Expanded(child: _CountChip(label: 'Unpaid invoices', value: snap.count('unpaid_invoices'), onTap: () => widget.onOpenTab?.call(2))),
            ]),
          ),
          _TrendCard(trend: snap.trend),
          if (snap.recentInvoices.isNotEmpty)
            SurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 6), child: Text('RECENT INVOICES', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: Theme.of(context).colorScheme.onSurfaceVariant))),
                for (final inv in snap.recentInvoices)
                  ListTile(
                    dense: true,
                    title: Text('${inv['number'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${inv['client'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(money((inv['total'] as num?) ?? 0), style: const TextStyle(fontWeight: FontWeight.w600)),
                      StatusBadge('${inv['status'] ?? ''}'),
                    ]),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoiceId: (inv['id'] as num?)?.toInt() ?? 0)),
                    ),
                  ),
              ]),
            ),
          if (snap.dueTasks.isNotEmpty)
            SurfaceCard(
              padding: EdgeInsets.zero,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 6), child: Text('DUE THIS WEEK', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: Theme.of(context).colorScheme.onSurfaceVariant))),
                for (final t in snap.dueTasks)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.task_alt_outlined, size: 20),
                    title: Text('${t['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${t['status'] ?? ''} · ${shortDate(t['due_date'] as String?)}'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => TaskDetailScreen(taskId: (t['id'] as num?)?.toInt() ?? 0)),
                    ),
                  ),
              ]),
            ),
        ],
      ]),
    );
  }
}

/// Gradient header: who you are, where you're connected, and the money
/// position at a glance (outstanding big, collected/overdue as chips).
class _Hero extends StatelessWidget {
  final String userName;
  final String initials;
  final String serverLine;
  final String serverUrl;
  final DashboardSnapshot? snap;

  const _Hero({required this.userName, required this.initials, required this.serverLine, required this.serverUrl, required this.snap});

  @override
  Widget build(BuildContext context) {
    final rate = (snap?.stat('collection_rate') ?? 0).clamp(0, 100) / 100;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(gradient: brandGradient, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            radius: 23,
            backgroundColor: Colors.white.withValues(alpha: 0.22),
            child: Text(initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Welcome back, $userName', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
              Text(serverLine, style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12.5)),
              Text(serverUrl, style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 11.5)),
            ]),
          ),
        ]),
        const SizedBox(height: 20),
        Text('OUTSTANDING', style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
        const SizedBox(height: 2),
        FittedBox(
          child: Text(snap == null ? '…' : money(snap!.stat('outstanding')), style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: [
          _HeroChip(icon: Icons.savings_outlined, text: 'Collected ${snap == null ? '…' : money(snap!.stat('collected'))}'),
          _HeroChip(icon: Icons.warning_amber_rounded, text: 'Overdue ${snap == null ? '…' : money(snap!.stat('overdue'))}'),
        ]),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: snap == null ? null : rate,
            minHeight: 6,
            backgroundColor: Colors.white.withValues(alpha: 0.25),
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
        const SizedBox(height: 6),
        Text(snap == null ? 'Loading your numbers…' : '${(rate * 100).round()}% collected', style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12)),
      ]),
    );
  }
}

class _HeroChip extends StatelessWidget {
  final IconData icon;
  final String text;

  const _HeroChip({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: Colors.white),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class _CountChip extends StatelessWidget {
  final String label;
  final int value;
  final VoidCallback? onTap;

  const _CountChip({required this.label, required this.value, this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.55)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$value', style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(width: 6),
            Flexible(child: Text(label, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
        ),
      ),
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
