import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/session.dart';
import 'app_scope.dart';
import 'form_page.dart';
import 'widgets.dart';

/// Create (expenseId == null) or edit an expense.
class ExpenseFormScreen extends StatefulWidget {
  final int? expenseId;

  const ExpenseFormScreen({super.key, this.expenseId});

  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  static const _methods = ['cash', 'bank', 'upi', 'card', 'other'];
  static const _categories = ['general', 'travel', 'software', 'hosting', 'salary', 'marketing', 'office'];

  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _category = TextEditingController(text: 'general');
  final _amount = TextEditingController();
  final _spentOn = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 10));
  final _vendor = TextEditingController();
  final _reference = TextEditingController();
  final _notes = TextEditingController();
  List<Project> _projects = const [];
  int? _projectId;
  String _method = 'cash';
  bool _loading = true;
  bool _busy = false;
  String? _error;

  bool get _editing => widget.expenseId != null;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    for (final c in [_title, _category, _amount, _spentOn, _vendor, _reference, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _init() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = AppScope.read(context);
    final projectsRes = await state.get('api/v1/projects?per_page=100');
    CoreResult? expenseRes;
    if (_editing) expenseRes = await state.get('api/v1/expenses/${widget.expenseId}');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (projectsRes.ok) {
        final map = (projectsRes.data as JsonMap?) ?? const {};
        _projects = (map['data'] as List? ?? const []).map((e) => Project.fromJson(e as JsonMap)).toList();
      }
      if (expenseRes != null) {
        if (!expenseRes.ok) {
          _error = coreErrorMessage(expenseRes.error);
          return;
        }
        final j = (expenseRes.data as JsonMap?) ?? const {};
        _title.text = '${j['title'] ?? ''}';
        _category.text = '${j['category'] ?? 'general'}';
        _amount.text = j['amount'] == null ? '' : '${j['amount']}';
        _spentOn.text = '${j['spent_on'] ?? _spentOn.text}';
        _vendor.text = '${j['vendor'] ?? ''}';
        _reference.text = '${j['reference'] ?? ''}';
        _notes.text = '${j['notes'] ?? ''}';
        _method = '${j['method'] ?? 'cash'}';
        _projectId = (j['project_id'] as num?)?.toInt();
      }
    });
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final body = <String, dynamic>{
      'title': _title.text.trim(),
      'category': fieldValue(_category) ?? 'general',
      'amount': double.tryParse(_amount.text.trim()) ?? 0,
      'spent_on': _spentOn.text.trim(),
      'vendor': fieldValue(_vendor),
      'method': _method,
      'reference': fieldValue(_reference),
      'notes': fieldValue(_notes),
      'project_id': _projectId,
    };
    final state = AppScope.read(context);
    final res = _editing ? await state.put('api/v1/expenses/${widget.expenseId}', body) : await state.post('api/v1/expenses', body);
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
      return Scaffold(appBar: AppBar(title: Text(_editing ? 'Edit expense' : 'New expense')), body: const LoadingList());
    }
    if (_error != null) {
      return Scaffold(appBar: AppBar(title: const Text('Expense')), body: ErrorBanner(message: _error!, onRetry: _init));
    }
    return FormPage(
      title: _editing ? 'Edit expense' : 'New expense',
      formKey: _formKey,
      busy: _busy,
      onSave: _save,
      saveLabel: _editing ? 'Save changes' : 'Create expense',
      children: [
        LabeledField(label: 'What for', controller: _title, required: true),
        LabeledField(label: 'Category', controller: _category, hint: _categories.join(', ')),
        LabeledField(
          label: 'Amount (₹)',
          controller: _amount,
          required: true,
          keyboard: const TextInputType.numberWithOptions(decimal: true),
        ),
        DateField(label: 'Spent on', controller: _spentOn),
        LabeledField(label: 'Vendor', controller: _vendor),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            initialValue: _method,
            decoration: const InputDecoration(labelText: 'Paid by'),
            items: [for (final m in _methods) DropdownMenuItem(value: m, child: Text(m))],
            onChanged: (v) => setState(() => _method = v ?? 'cash'),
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
        LabeledField(label: 'Vendor bill no / reference', controller: _reference),
        LabeledField(label: 'Notes', controller: _notes, multiline: true),
      ],
    );
  }
}
