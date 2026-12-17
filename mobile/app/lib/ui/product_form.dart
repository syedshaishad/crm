import 'package:flutter/material.dart';

import '../core/models.dart';
import 'app_scope.dart';
import 'form_page.dart';
import 'widgets.dart';

/// Create (productId == null) or edit a product.
class ProductFormScreen extends StatefulWidget {
  final int? productId;

  const ProductFormScreen({super.key, this.productId});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  static const _taxRates = ['0', '5', '12', '18', '28'];

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _sku = TextEditingController();
  final _description = TextEditingController();
  final _rate = TextEditingController();
  final _hsn = TextEditingController();
  final _unit = TextEditingController(text: 'NOS');
  String _taxRate = '18';
  String _status = 'active';
  bool _loading = false;
  bool _busy = false;
  String? _error;

  bool get _editing => widget.productId != null;

  @override
  void initState() {
    super.initState();
    if (_editing) _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _sku, _description, _rate, _hsn, _unit]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await AppScope.read(context).get('api/v1/products/${widget.productId}');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (!res.ok) {
        _error = coreErrorMessage(res.error);
        return;
      }
      final j = (res.data as JsonMap?) ?? const {};
      _name.text = '${j['name'] ?? ''}';
      _sku.text = '${j['sku'] ?? ''}';
      _description.text = '${j['description'] ?? ''}';
      _rate.text = j['rate'] == null ? '' : '${j['rate']}';
      _hsn.text = '${j['hsn_code'] ?? ''}';
      _unit.text = '${j['unit'] ?? 'NOS'}';
      _taxRate = '${(j['tax_rate'] as num?)?.toInt() ?? 18}';
      _status = '${j['status'] ?? 'active'}';
    });
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'sku': fieldValue(_sku),
      'description': fieldValue(_description),
      'rate': double.tryParse(_rate.text.trim()) ?? 0,
      'tax_rate': double.parse(_taxRate),
      'hsn_code': fieldValue(_hsn),
      'unit': fieldValue(_unit) ?? 'NOS',
      'status': _status,
    };
    final state = AppScope.read(context);
    final res = _editing ? await state.put('api/v1/products/${widget.productId}', body) : await state.post('api/v1/products', body);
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
      return Scaffold(appBar: AppBar(title: const Text('Edit product')), body: const LoadingList());
    }
    if (_error != null) {
      return Scaffold(appBar: AppBar(title: const Text('Product')), body: ErrorBanner(message: _error!, onRetry: _load));
    }
    return FormPage(
      title: _editing ? 'Edit product' : 'New product',
      formKey: _formKey,
      busy: _busy,
      onSave: _save,
      saveLabel: _editing ? 'Save changes' : 'Create product',
      children: [
        LabeledField(label: 'Name', controller: _name, required: true),
        LabeledField(label: 'SKU', controller: _sku),
        LabeledField(label: 'Rate (₹)', controller: _rate, keyboard: const TextInputType.numberWithOptions(decimal: true)),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            initialValue: _taxRate,
            decoration: const InputDecoration(labelText: 'GST rate'),
            items: [for (final t in _taxRates) DropdownMenuItem(value: t, child: Text('$t%'))],
            onChanged: (v) => setState(() => _taxRate = v ?? '18'),
          ),
        ),
        LabeledField(label: 'HSN code', controller: _hsn),
        LabeledField(label: 'Unit', controller: _unit),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            initialValue: _status,
            decoration: const InputDecoration(labelText: 'Status'),
            items: const [
              DropdownMenuItem(value: 'active', child: Text('Active')),
              DropdownMenuItem(value: 'archived', child: Text('Archived')),
            ],
            onChanged: (v) => setState(() => _status = v ?? 'active'),
          ),
        ),
        LabeledField(label: 'Description', controller: _description, multiline: true),
      ],
    );
  }
}
