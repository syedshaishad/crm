import 'package:flutter/material.dart';

import '../core/models.dart';
import 'app_scope.dart';
import 'form_page.dart';
import 'widgets.dart';

/// New invoice with line items (the API creates it as a draft; send it from
/// the invoice detail screen).
class InvoiceFormScreen extends StatefulWidget {
  const InvoiceFormScreen({super.key});

  @override
  State<InvoiceFormScreen> createState() => _InvoiceFormScreenState();
}

class _ItemRow {
  final TextEditingController description = TextEditingController();
  final TextEditingController qty = TextEditingController(text: '1');
  final TextEditingController rate = TextEditingController();

  double get amount => (double.tryParse(qty.text) ?? 0) * (double.tryParse(rate.text) ?? 0);

  void dispose() {
    description.dispose();
    qty.dispose();
    rate.dispose();
  }
}

class _InvoiceFormScreenState extends State<InvoiceFormScreen> {
  static const _gstRates = ['0', '5', '12', '18', '28'];

  final _formKey = GlobalKey<FormState>();
  final _discount = TextEditingController();
  final _notes = TextEditingController();
  final _placeOfSupply = TextEditingController();
  final _issueDate = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 10));
  final _dueDate = TextEditingController();
  final List<_ItemRow> _items = [_ItemRow()];
  List<Client> _clients = const [];
  List<Project> _projects = const [];
  int? _clientId;
  int? _projectId;
  String _gstRate = '18';
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _items.first.qty.addListener(_recalc);
    _items.first.rate.addListener(_recalc);
    _init();
  }

  @override
  void dispose() {
    for (final i in _items) {
      i.dispose();
    }
    for (final c in [_discount, _notes, _placeOfSupply, _issueDate, _dueDate]) {
      c.dispose();
    }
    super.dispose();
  }

  void _recalc() {
    if (mounted) setState(() {});
  }

  Future<void> _init() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = AppScope.read(context);
    final clientsRes = await state.get('api/v1/clients?per_page=100');
    final projectsRes = await state.get('api/v1/projects?per_page=100');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (!clientsRes.ok) {
        _error = coreErrorMessage(clientsRes.error);
        return;
      }
      _clients = (((clientsRes.data as JsonMap?) ?? const {})['data'] as List? ?? const []).map((e) => Client.fromJson(e as JsonMap)).toList();
      if (projectsRes.ok) {
        _projects = (((projectsRes.data as JsonMap?) ?? const {})['data'] as List? ?? const []).map((e) => Project.fromJson(e as JsonMap)).toList();
      }
    });
  }

  void _addItem() {
    final row = _ItemRow();
    row.qty.addListener(_recalc);
    row.rate.addListener(_recalc);
    setState(() => _items.add(row));
  }

  void _removeItem(int i) {
    if (_items.length == 1) return;
    final row = _items[i];
    setState(() => _items.removeAt(i));
    row.dispose();
  }

  double get _subtotal => _items.fold(0, (sum, i) => sum + i.amount);

  double get _taxable => (_subtotal - (double.tryParse(_discount.text) ?? 0)).clamp(0, double.infinity);

  double get _gstAmount => _taxable * (double.tryParse(_gstRate) ?? 0) / 100;

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final body = <String, dynamic>{
      'client_id': _clientId,
      'project_id': _projectId,
      'issue_date': _issueDate.text.trim(),
      'due_date': fieldValue(_dueDate),
      'gst_rate': double.parse(_gstRate),
      'discount': double.tryParse(_discount.text.trim()) ?? 0,
      'notes': fieldValue(_notes),
      'place_of_supply': fieldValue(_placeOfSupply),
      'items': [
        for (final i in _items)
          {
            'description': i.description.text.trim(),
            'qty': double.tryParse(i.qty.text) ?? 0,
            'rate': double.tryParse(i.rate.text) ?? 0,
          },
      ],
    };
    final res = await AppScope.read(context).post('api/v1/invoices', body);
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
    if (_loading) {
      return Scaffold(appBar: AppBar(title: const Text('New invoice')), body: const LoadingList());
    }
    if (_error != null) {
      return Scaffold(appBar: AppBar(title: const Text('Invoice')), body: ErrorBanner(message: _error!, onRetry: _init));
    }
    return FormPage(
      title: 'New invoice',
      formKey: _formKey,
      busy: _busy,
      onSave: _save,
      saveLabel: 'Create invoice',
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<int>(
            initialValue: _clientId,
            decoration: const InputDecoration(labelText: 'Client *'),
            items: [for (final c in _clients) DropdownMenuItem(value: c.id, child: Text(c.displayName))],
            onChanged: (v) => setState(() => _clientId = v),
            validator: (v) => v == null ? 'Pick a client' : null,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<int?>(
            initialValue: _projectId,
            decoration: const InputDecoration(labelText: 'Project'),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('No project')),
              for (final p in _projects) DropdownMenuItem<int?>(value: p.id, child: Text(p.name)),
            ],
            onChanged: (v) => setState(() => _projectId = v),
          ),
        ),
        DateField(label: 'Issue date', controller: _issueDate),
        DateField(label: 'Due date', controller: _dueDate),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            initialValue: _gstRate,
            decoration: const InputDecoration(labelText: 'GST rate'),
            items: [for (final r in _gstRates) DropdownMenuItem(value: r, child: Text('$r%'))],
            onChanged: (v) => setState(() => _gstRate = v ?? '18'),
          ),
        ),
        LabeledField(label: 'Discount (₹)', controller: _discount),
        LabeledField(label: 'Place of supply', controller: _placeOfSupply),
        LabeledField(label: 'Notes', controller: _notes, multiline: true),
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Text('Line items', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        ),
        for (var i = 0; i < _items.length; i++) _itemCard(i),
        OutlinedButton.icon(onPressed: _addItem, icon: const Icon(Icons.add, size: 18), label: const Text('Add item')),
        const SizedBox(height: 12),
        SurfaceCard(
          child: Column(children: [
            DetailRow(label: 'Subtotal', value: money(_subtotal)),
            DetailRow(label: 'GST', value: money(_gstAmount)),
            DetailRow(label: 'Total', value: money(_taxable + _gstAmount)),
          ]),
        ),
      ],
    );
  }

  Widget _itemCard(int i) {
    final row = _items[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        Row(children: [
          const Text('Item', style: TextStyle(fontWeight: FontWeight.w600)),
          const Spacer(),
          Text(money(row.amount), style: const TextStyle(fontWeight: FontWeight.w600)),
          IconButton(
            tooltip: 'Remove item',
            onPressed: _items.length == 1 ? null : () => _removeItem(i),
            icon: const Icon(Icons.delete_outline, size: 20),
          ),
        ]),
        TextFormField(
          controller: row.description,
          decoration: const InputDecoration(labelText: 'Description *', isDense: true),
          validator: (v) => (v == null || v.trim().isEmpty) ? 'Describe the item' : null,
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: TextFormField(
              controller: row.qty,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Qty', isDense: true),
              validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Qty > 0' : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextFormField(
              controller: row.rate,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Rate (₹)', isDense: true),
              validator: (v) => (double.tryParse(v ?? '') ?? -1) < 0 ? 'Rate ≥ 0' : null,
            ),
          ),
        ]),
        const SizedBox(height: 4),
      ]),
    );
  }
}
