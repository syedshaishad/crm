import 'package:flutter/material.dart';

import '../core/models.dart';
import 'api_list.dart';
import 'app_scope.dart';
import 'document_form.dart';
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
  int _refresh = 0;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Row(children: [
        Expanded(
          child: SizedBox(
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
        ),
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: IconButton.filledTonal(
            tooltip: 'New invoice',
            onPressed: () async {
              final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const DocumentFormScreen(kind: DocKind.invoice)));
              if (saved == true && mounted) setState(() => _refresh++);
            },
            icon: const Icon(Icons.add),
          ),
        ),
      ]),
      Expanded(
        child: ApiList<Invoice>(
          path: 'api/v1/invoices',
          query: {if (_status != 'all') 'status': _status},
          refreshToken: _refresh,
          fromJson: Invoice.fromJson,
          emptyText: _status == 'all' ? 'No invoices yet' : 'No $_status invoices',
          itemBuilder: (context, inv) => ListTile(
            leading: const TileIcon(icon: Icons.receipt_long_outlined),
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
  bool _busy = false;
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
      _invoice = Invoice.fromJson(unwrapSingle(res.data));
    });
  }

  Future<void> _post(String path, JsonMap body, String okMessage) async {
    setState(() => _busy = true);
    final res = await AppScope.read(context).post(path, body);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!res.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(coreErrorMessage(res.error))));
      return;
    }
    await _load();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(okMessage)));
  }

  Future<void> _recordPayment(Invoice inv) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => PaymentForm(invoice: inv),
    );
    if (saved == true && mounted) {
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Payment recorded.')));
    }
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
    final canWrite = AppScope.of(context).user?.canFull('billing') ?? false;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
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
        if (canWrite)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(children: [
              if (inv.status == 'draft')
                FilledButton.icon(
                  onPressed: _busy ? null : () => _post('api/v1/invoices/${inv.id}/sent', const {}, 'Invoice marked as sent.'),
                  icon: const Icon(Icons.send_outlined, size: 18),
                  label: const Text('Mark sent'),
                ),
              if (inv.status != 'draft' && inv.balance > 0) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _recordPayment(inv),
                  icon: const Icon(Icons.payments_outlined, size: 18),
                  label: const Text('Record payment'),
                ),
              ],
            ]),
          ),
      ]),
    );
  }
}

/// Bottom sheet to record a payment against one invoice.
class PaymentForm extends StatefulWidget {
  final Invoice invoice;

  const PaymentForm({super.key, required this.invoice});

  @override
  State<PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<PaymentForm> {
  static const _methods = ['cash', 'bank', 'upi', 'card', 'razorpay', 'other'];

  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(text: widget.invoice.balance.toStringAsFixed(2));
  final _reference = TextEditingController();
  final _notes = TextEditingController();
  String _method = 'upi';
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final res = await AppScope.read(context).post('api/v1/payments', {
      'invoice_id': widget.invoice.id,
      'client_id': widget.invoice.clientId,
      'amount': double.parse(_amount.text),
      'method': _method,
      'reference': _reference.text.trim().isEmpty ? null : _reference.text.trim(),
      'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      'paid_on': DateTime.now().toIso8601String().substring(0, 10),
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (!res.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(coreErrorMessage(res.error))));
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + insets),
      child: Form(
        key: _formKey,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Record payment · ${widget.invoice.number}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          TextFormField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Amount', prefixText: '₹ '),
            validator: (v) {
              final n = double.tryParse(v ?? '');
              if (n == null || n <= 0) return 'Enter an amount';
              if (n > widget.invoice.balance + 0.009) return 'More than the balance (${money(widget.invoice.balance)})';
              return null;
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _method,
            decoration: const InputDecoration(labelText: 'Method'),
            items: [for (final m in _methods) DropdownMenuItem(value: m, child: Text(m))],
            onChanged: (v) => setState(() => _method = v ?? 'upi'),
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _reference, decoration: const InputDecoration(labelText: 'Reference (UTR, cheque no… )')),
          const SizedBox(height: 12),
          TextFormField(controller: _notes, decoration: const InputDecoration(labelText: 'Notes')),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                : const Text('Save payment'),
          ),
        ]),
      ),
    );
  }
}
