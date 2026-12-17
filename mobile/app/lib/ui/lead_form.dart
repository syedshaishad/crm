import 'package:flutter/material.dart';

import '../core/models.dart';
import 'app_scope.dart';
import 'form_page.dart';
import 'widgets.dart';

/// Create (leadId == null) or edit a lead.
class LeadFormScreen extends StatefulWidget {
  final int? leadId;

  const LeadFormScreen({super.key, this.leadId});

  @override
  State<LeadFormScreen> createState() => _LeadFormScreenState();
}

class _LeadFormScreenState extends State<LeadFormScreen> {
  static const _stages = ['new', 'contacted', 'qualified', 'proposal', 'won', 'lost'];

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _company = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _source = TextEditingController();
  final _value = TextEditingController();
  final _followUp = TextEditingController();
  final _notes = TextEditingController();
  String _stage = 'new';
  bool _loading = false;
  bool _busy = false;
  String? _error;

  bool get _editing => widget.leadId != null;

  @override
  void initState() {
    super.initState();
    if (_editing) _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _company, _email, _phone, _city, _state, _source, _value, _followUp, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await AppScope.read(context).get('api/v1/leads/${widget.leadId}');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (!res.ok) {
        _error = coreErrorMessage(res.error);
        return;
      }
      final j = (res.data as JsonMap?) ?? const {};
      _name.text = '${j['name'] ?? ''}';
      _company.text = '${j['company'] ?? ''}';
      _email.text = '${j['email'] ?? ''}';
      _phone.text = '${j['phone'] ?? ''}';
      _city.text = '${j['city'] ?? ''}';
      _state.text = '${j['state'] ?? ''}';
      _source.text = '${j['source'] ?? ''}';
      _value.text = j['value'] == null ? '' : '${j['value']}';
      _followUp.text = '${j['follow_up_on'] ?? ''}';
      _notes.text = '${j['notes'] ?? ''}';
      _stage = '${j['stage'] ?? 'new'}';
    });
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'company': fieldValue(_company),
      'email': fieldValue(_email),
      'phone': fieldValue(_phone),
      'city': fieldValue(_city),
      'state': fieldValue(_state),
      'source': fieldValue(_source),
      'value': double.tryParse(_value.text.trim()) ?? 0,
      'follow_up_on': fieldValue(_followUp),
      'notes': fieldValue(_notes),
      'stage': _stage,
    };
    final state = AppScope.read(context);
    final res = _editing ? await state.put('api/v1/leads/${widget.leadId}', body) : await state.post('api/v1/leads', body);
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
      return Scaffold(appBar: AppBar(title: Text(_editing ? 'Edit lead' : 'New lead')), body: const LoadingList());
    }
    if (_error != null) {
      return Scaffold(appBar: AppBar(title: const Text('Lead')), body: ErrorBanner(message: _error!, onRetry: _load));
    }
    return FormPage(
      title: _editing ? 'Edit lead' : 'New lead',
      formKey: _formKey,
      busy: _busy,
      onSave: _save,
      saveLabel: _editing ? 'Save changes' : 'Create lead',
      children: [
        LabeledField(label: 'Name', controller: _name, required: true),
        LabeledField(label: 'Company', controller: _company),
        LabeledField(label: 'Email', controller: _email, email: true),
        LabeledField(label: 'Phone', controller: _phone),
        LabeledField(label: 'City', controller: _city),
        LabeledField(label: 'State', controller: _state),
        LabeledField(label: 'Source', controller: _source, hint: 'referral, website…'),
        LabeledField(label: 'Value (₹)', controller: _value),
        DateField(label: 'Follow up on', controller: _followUp),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            initialValue: _stage,
            decoration: const InputDecoration(labelText: 'Stage'),
            items: [for (final s in _stages) DropdownMenuItem(value: s, child: Text(s))],
            onChanged: (v) => setState(() => _stage = v ?? 'new'),
          ),
        ),
        LabeledField(label: 'Notes', controller: _notes, multiline: true),
      ],
    );
  }
}
