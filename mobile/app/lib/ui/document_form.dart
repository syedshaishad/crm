import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'app_scope.dart';
import 'form_page.dart';
import 'widgets.dart';

/// Invoices and proposals share almost everything: client/project pickers,
/// GST rate, discount, notes and dynamic line items. Proposals add terms, a
/// validity date and draft editing; invoices are create-only over the API.
enum DocKind { invoice, proposal }

class DocumentFormScreen extends StatefulWidget {
  final DocKind kind;

  /// Proposal id when editing a draft (invoices have no update endpoint).
  final int? id;

  const DocumentFormScreen({super.key, required this.kind, this.id});

  @override
  State<DocumentFormScreen> createState() => _DocumentFormScreenState();
}

class _ItemRow {
  final TextEditingController description;
  final TextEditingController qty;
  final TextEditingController rate;

  _ItemRow({String description = '', String qty = '1', String rate = ''})
      : description = TextEditingController(text: description),
        qty = TextEditingController(text: qty),
        rate = TextEditingController(text: rate);

  double get amount => (double.tryParse(qty.text) ?? 0) * (double.tryParse(rate.text) ?? 0);

  JsonMap toJson() => {
        'description': description.text.trim(),
        'qty': double.tryParse(qty.text) ?? 0,
        'rate': double.tryParse(rate.text) ?? 0,
      };

  void dispose() {
    description.dispose();
    qty.dispose();
    rate.dispose();
  }
}

class _DocumentFormScreenState extends State<DocumentFormScreen> {
  static const _gstRates = ['0', '5', '12', '18', '28'];

  final _formKey = GlobalKey<FormState>();
  final _discount = TextEditingController();
  final _notes = TextEditingController();
  final _terms = TextEditingController();
  final _placeOfSupply = TextEditingController();
  final _issueDate = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 10));
  final _secondDate = TextEditingController();
  final List<_ItemRow> _items = [_ItemRow()];
  List<Client> _clients = const [];
  List<Project> _projects = const [];
  int? _clientId;
  int? _projectId;
  String _gstRate = '18';
  bool _loading = true;
  bool _busy = false;
  String? _error;

  bool get _isProposal => widget.kind == DocKind.proposal;
  bool get _editing => widget.id != null;
  String get _path => _isProposal ? 'api/v1/proposals' : 'api/v1/invoices';
  String get _noun => _isProposal ? 'proposal' : 'invoice';

  @override
  void initState() {
    super.initState();
    for (final i in _items) {
      i.qty.addListener(_recalc);
      i.rate.addListener(_recalc);
    }
    _init();
  }

  @override
  void dispose() {
    for (final i in _items) {
      i.dispose();
    }
    for (final c in [_discount, _notes, _terms, _placeOfSupply, _issueDate, _secondDate]) {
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
    final docRes = _editing ? await state.get('$_path/${widget.id}') : null;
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
      if (docRes != null) {
        if (!docRes.ok) {
          _error = coreErrorMessage(docRes.error);
          return;
        }
        final j = unwrapSingle(docRes.data);
        _clientId = (j['client_id'] as num?)?.toInt();
        _projectId = (j['project_id'] as num?)?.toInt();
        _issueDate.text = '${j['issue_date'] ?? _issueDate.text}';
        _secondDate.text = '${j[_isProposal ? 'valid_until' : 'due_date'] ?? ''}';
        _gstRate = '${((j['gst_rate'] as num?)?.toInt() ?? 18)}';
        _discount.text = j['discount'] == null ? '' : '${j['discount']}';
        _notes.text = '${j['notes'] ?? ''}';
        _terms.text = '${j['terms'] ?? ''}';
        _placeOfSupply.text = '${j['place_of_supply'] ?? ''}';
        final rows = (j['items'] as List? ?? const []);
        if (rows.isNotEmpty) {
          for (final i in _items) {
            i.dispose();
          }
          _items.clear();
          for (final raw in rows) {
            final it = raw as JsonMap;
            final row = _ItemRow(
              description: '${it['description'] ?? ''}',
              qty: '${it['qty'] ?? 1}',
              rate: '${it['rate'] ?? ''}',
            );
            row.qty.addListener(_recalc);
            row.rate.addListener(_recalc);
            _items.add(row);
          }
        }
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
      _isProposal ? 'valid_until' : 'due_date': fieldValue(_secondDate),
      'gst_rate': double.parse(_gstRate),
      'discount': double.tryParse(_discount.text.trim()) ?? 0,
      'notes': fieldValue(_notes),
      'place_of_supply': fieldValue(_placeOfSupply),
      if (_isProposal) 'terms': fieldValue(_terms),
      'items': [for (final i in _items) i.toJson()],
    };
    final state = AppScope.read(context);
    final res = _editing ? await state.put('$_path/${widget.id}', body) : await state.post(_path, body);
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
    final title = _editing ? 'Edit $_noun' : 'New $_noun';
    if (_loading) {
      return Scaffold(appBar: AppBar(title: Text(title)), body: const LoadingList());
    }
    if (_error != null) {
      return Scaffold(appBar: AppBar(title: Text(title)), body: ErrorBanner(message: _error!, onRetry: _init));
    }
    return FormPage(
      title: title,
      formKey: _formKey,
      busy: _busy,
      onSave: _save,
      saveLabel: _editing ? 'Save changes' : 'Create $_noun',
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
        DateField(label: _isProposal ? 'Valid until' : 'Due date', controller: _secondDate),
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
        if (_isProposal) LabeledField(label: 'Terms', controller: _terms, multiline: true),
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
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Column(children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: scheme.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
            child: Text('ITEM ${i + 1}', style: TextStyle(color: scheme.primary, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
          ),
          const Spacer(),
          Text(money(row.amount), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          IconButton(
            tooltip: 'Remove item',
            onPressed: _items.length == 1 ? null : () => _removeItem(i),
            icon: Icon(Icons.delete_outline, size: 20, color: scheme.error),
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
