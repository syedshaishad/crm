import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'api_list.dart';
import 'app_scope.dart';
import 'document_form.dart';
import 'theme.dart';
import 'widgets.dart';

const _invoiceRed = Color(0xFFB91C1C);
const _invoiceGreen = Color(0xFF15803D);

bool _isOverdue(Invoice inv) {
  if (inv.balance <= 0) return false;
  if (inv.status == 'overdue') return true;
  final due = inv.dueDate == null ? null : DateTime.tryParse(inv.dueDate!);
  if (due == null) return false;
  final now = DateTime.now();
  return due.isBefore(DateTime(now.year, now.month, now.day));
}

/// One invoice as a proper card: number + status up top, client, then a
/// footer with due date and what's still owed.
class _InvoiceCard extends StatelessWidget {
  final Invoice invoice;
  final VoidCallback onTap;

  const _InvoiceCard({required this.invoice, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final overdue = _isOverdue(invoice);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.55)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                TileIcon(icon: Icons.receipt_long_outlined, color: overdue ? _invoiceRed : null),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(invoice.number, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
                      StatusBadge(invoice.status),
                    ]),
                    const SizedBox(height: 2),
                    Text(invoice.client ?? 'Client #${invoice.clientId ?? invoice.id}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13)),
                  ]),
                ),
                const SizedBox(width: 10),
                Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(money(invoice.total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  if (invoice.balance > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text('${money(invoice.balance)} due', style: const TextStyle(color: _invoiceRed, fontSize: 12, fontWeight: FontWeight.w700)),
                    )
                  else if (invoice.total > 0)
                    const Padding(
                      padding: EdgeInsets.only(top: 3),
                      child: Text('Settled', style: TextStyle(color: _invoiceGreen, fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                ]),
              ]),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Row(children: [
                Icon(Icons.calendar_today_outlined, size: 14, color: overdue ? _invoiceRed : scheme.onSurfaceVariant),
                const SizedBox(width: 5),
                Text(
                  (invoice.dueDate ?? '').isEmpty ? 'No due date' : 'Due ${shortDate(invoice.dueDate)}',
                  style: TextStyle(color: overdue ? _invoiceRed : scheme.onSurfaceVariant, fontSize: 12.5, fontWeight: overdue ? FontWeight.w700 : FontWeight.w500),
                ),
                const Spacer(),
                if ((invoice.issueDate ?? '').isNotEmpty) Text('Issued ${shortDate(invoice.issueDate)}', style: TextStyle(color: scheme.outline, fontSize: 12)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Invoice register with status filter chips.
class InvoicesTab extends StatefulWidget {
  final int refreshToken;

  const InvoicesTab({super.key, this.refreshToken = 0});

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
          refreshToken: _refresh + widget.refreshToken,
          fromJson: Invoice.fromJson,
          emptyText: _status == 'all' ? 'No invoices yet' : 'No $_status invoices',
          itemBuilder: (context, inv) => _InvoiceCard(
            invoice: inv,
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoiceId: inv.id)));
            },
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
    final scheme = Theme.of(context).colorScheme;
    final paidFraction = inv.total > 0 ? (inv.paid / inv.total).clamp(0.0, 1.0) : 0.0;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(gradient: brandGradient, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(inv.number, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -0.3))),
              StatusBadge(inv.status),
            ]),
            const SizedBox(height: 3),
            Text(inv.client ?? 'Client #${inv.clientId ?? inv.id}', style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: 13.5)),
            const SizedBox(height: 18),
            Text(inv.balance > 0 ? 'BALANCE DUE' : 'TOTAL', style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
            const SizedBox(height: 2),
            FittedBox(child: Text(money(inv.balance > 0 ? inv.balance : inv.total), style: const TextStyle(color: Colors.white, fontSize: 31, fontWeight: FontWeight.w800, letterSpacing: -0.6))),
            if (inv.total > 0) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: paidFraction,
                  minHeight: 6,
                  backgroundColor: Colors.white.withValues(alpha: 0.25),
                  valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
              const SizedBox(height: 6),
              Text('${money(inv.paid)} of ${money(inv.total)} paid', style: TextStyle(color: Colors.white.withValues(alpha: 0.78), fontSize: 12)),
            ],
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 6, children: [
              _HeroMeta(icon: Icons.schedule, text: 'Issued ${shortDate(inv.issueDate)}'),
              _HeroMeta(icon: Icons.calendar_today_outlined, text: (inv.dueDate ?? '').isEmpty ? 'No due date' : 'Due ${shortDate(inv.dueDate)}'),
            ]),
          ]),
        ),
        SurfaceCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Row(children: [
                Text('ITEMS', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: scheme.onSurfaceVariant)),
                const Spacer(),
                Text('${inv.items.length}', style: TextStyle(color: scheme.outline, fontSize: 12.5)),
              ]),
            ),
            for (final it in inv.items)
              ListTile(
                dense: true,
                title: Text(it.description, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${it.qty} × ${money(it.rate)}'),
                trailing: Text(money(it.amount), style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
          ]),
        ),
        SurfaceCard(
          child: Column(children: [
            _moneyRow('Subtotal', money(inv.subtotal)),
            if (inv.discount > 0) _moneyRow('Discount', '-${money(inv.discount)}'),
            _moneyRow('GST', money(inv.gstAmount)),
            const Divider(height: 18),
            _moneyRow('Total', money(inv.total), strong: true),
            _moneyRow('Paid', money(inv.paid)),
            _moneyRow('Balance', money(inv.balance), strong: true, color: inv.balance > 0 ? _invoiceRed : _invoiceGreen),
          ]),
        ),
        if (canWrite)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _shareInvoiceLink(inv),
                icon: const Icon(Icons.link_outlined, size: 18),
                label: const Text('Share invoice link'),
              ),
              if (inv.status == 'draft') ...[
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _busy ? null : () => _post('api/v1/invoices/${inv.id}/sent', const {}, 'Invoice marked as sent.'),
                  icon: const Icon(Icons.send_outlined, size: 18),
                  label: const Text('Mark sent'),
                ),
              ],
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

  Widget _moneyRow(String label, String value, {bool strong = false, Color? color}) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Text(label, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13.5, fontWeight: strong ? FontWeight.w700 : FontWeight.w500)),
        const Spacer(),
        Text(value, style: TextStyle(color: color ?? scheme.onSurface, fontSize: strong ? 15.5 : 14, fontWeight: strong ? FontWeight.w800 : FontWeight.w600)),
      ]),
    );
  }

  Future<void> _shareInvoiceLink(Invoice inv) async {
    final res = await AppScope.read(context).get('api/v1/invoices/${inv.id}/public-link');
    if (!mounted) return;
    if (!res.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(coreErrorMessage(res.error))));
      return;
    }
    final link = ((res.data as JsonMap?) ?? const {})['url'] as String?;
    if (link == null || link.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No public link available.')));
      return;
    }
    await showCopyLinkDialog(
      context,
      title: 'Invoice link ready',
      message: 'Share this link with your client to view and pay this invoice online.',
      link: link,
    );
  }
}

/// Small white-on-gradient meta chip used in the invoice hero.
class _HeroMeta extends StatelessWidget {
  final IconData icon;
  final String text;

  const _HeroMeta({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: Colors.white),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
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

/// Pick an open invoice to record a payment against (universal-create entry
/// point, mirroring the web "Record payment" flow).
class InvoicePickerScreen extends StatelessWidget {
  const InvoicePickerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Record payment')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Choose an invoice to record a payment against.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
        ),
        Expanded(
          child: ApiList<Invoice>(
            path: 'api/v1/invoices',
            query: const {'per_page': '30'},
            fromJson: Invoice.fromJson,
            emptyText: 'No invoices yet',
            itemBuilder: (context, inv) => ListTile(
              leading: const TileIcon(icon: Icons.receipt_long_outlined),
              title: Text(inv.number, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(inv.client ?? ''),
              trailing: Text(
                inv.balance > 0 ? '${money(inv.balance)} due' : 'Settled',
                style: TextStyle(color: inv.balance > 0 ? _invoiceRed : _invoiceGreen, fontWeight: FontWeight.w700),
              ),
              onTap: inv.balance <= 0
                  ? () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This invoice is already settled.')))
                  : () async {
                      final saved = await showModalBottomSheet<bool>(
                        context: context,
                        isScrollControlled: true,
                        showDragHandle: true,
                        builder: (_) => PaymentForm(invoice: inv),
                      );
                      if (saved == true && context.mounted) Navigator.of(context).pop(true);
                    },
            ),
          ),
        ),
      ]),
    );
  }
}
