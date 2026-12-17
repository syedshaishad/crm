import 'package:flutter/material.dart';

import '../core/models.dart';
import 'api_list.dart';
import 'app_scope.dart';
import 'widgets.dart';

/// Invoice register with status filter chips.
class InvoicesTab extends StatefulWidget {
  const InvoicesTab({super.key});

  @override
  State<InvoicesTab> createState() => _InvoicesTabState();
}

class _InvoicesTabState extends State<InvoicesTab> {
  static const _statuses = ['all', 'draft', 'sent', 'partial', 'paid', 'overdue', 'cancelled'];
  String _status = 'all';

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SizedBox(
        height: 46,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          itemCount: _statuses.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final s = _statuses[i];
            return ChoiceChip(
              label: Text(s == 'all' ? 'All' : s),
              selected: _status == s,
              onSelected: (_) => setState(() => _status = s),
            );
          },
        ),
      ),
      Expanded(
        child: ApiList<Invoice>(
          path: 'api/v1/invoices',
          query: {if (_status != 'all') 'status': _status},
          fromJson: Invoice.fromJson,
          emptyText: _status == 'all' ? 'No invoices yet' : 'No $_status invoices',
          itemBuilder: (context, inv) => ListTile(
            title: Row(children: [
              Expanded(child: Text(inv.number, style: const TextStyle(fontWeight: FontWeight.w600))),
              StatusBadge(inv.status),
            ]),
            subtitle: Text(inv.client ?? 'Client #${inv.id}', maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(money(inv.total), style: const TextStyle(fontWeight: FontWeight.w700)),
              if (inv.balance > 0) Text('${money(inv.balance)} due', style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 11.5)),
            ]),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoiceId: inv.id))),
          ),
        ),
      ),
    ]);
  }
}

class InvoiceDetailScreen extends StatefulWidget {
  final int invoiceId;

  const InvoiceDetailScreen({super.key, required this.invoiceId});

  @override
  State<InvoiceDetailScreen> createState() => _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends State<InvoiceDetailScreen> {
  bool _loading = true;
  String? _error;
  Invoice? _invoice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await AppScope.read(context).get('api/v1/invoices/${widget.invoiceId}');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (!res.ok) {
        _error = coreErrorMessage(res.error);
        return;
      }
      _invoice = Invoice.fromJson((res.data as JsonMap?) ?? const {});
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_invoice?.number ?? 'Invoice')),
      body: _loading
          ? const LoadingList()
          : _error != null
              ? ErrorBanner(message: _error!, onRetry: _load)
              : _invoice == null
                  ? const EmptyState(message: 'Invoice not found')
                  : _detail(_invoice!),
    );
  }

  Widget _detail(Invoice inv) {
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      SurfaceCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(inv.number, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
            StatusBadge(inv.status),
          ]),
          const SizedBox(height: 8),
          DetailRow(label: 'Client', value: inv.client ?? 'Client #${inv.id}'),
          DetailRow(label: 'Issued', value: shortDate(inv.issueDate)),
          DetailRow(label: 'Due', value: shortDate(inv.dueDate)),
        ]),
      ),
      SurfaceCard(
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (final it in inv.items)
            ListTile(
              dense: true,
              title: Text(it.description, style: const TextStyle(fontWeight: FontWeight.w500)),
              subtitle: Text('${it.qty} × ${money(it.rate)}'),
              trailing: Text(money(it.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
        ]),
      ),
      SurfaceCard(
        child: Column(children: [
          DetailRow(label: 'Total', value: money(inv.total)),
          DetailRow(label: 'Paid', value: money(inv.paid)),
          DetailRow(label: 'Balance', value: money(inv.balance)),
        ]),
      ),
    ]);
  }
}
