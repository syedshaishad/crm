import 'package:flutter/material.dart';

import '../core/models.dart';
import 'app_scope.dart';
import 'form_page.dart';
import 'widgets.dart';

/// Create (clientId == null) or edit a client.
class ClientFormScreen extends StatefulWidget {
  final int? clientId;

  const ClientFormScreen({super.key, this.clientId});

  @override
  State<ClientFormScreen> createState() => _ClientFormScreenState();
}

class _ClientFormScreenState extends State<ClientFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _company = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _gstin = TextEditingController();
  final _state = TextEditingController();
  final _address = TextEditingController();
  final _notes = TextEditingController();
  String _status = 'active';
  bool _loading = false;
  bool _busy = false;
  String? _error;

  bool get _editing => widget.clientId != null;

  @override
  void initState() {
    super.initState();
    if (_editing) _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _company, _email, _phone, _gstin, _state, _address, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await AppScope.read(context).get('api/v1/clients/${widget.clientId}');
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
      _gstin.text = '${j['gstin'] ?? ''}';
      _state.text = '${j['state'] ?? ''}';
      _address.text = '${j['address'] ?? ''}';
      _notes.text = '${j['notes'] ?? ''}';
      _status = '${j['status'] ?? 'active'}';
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
      'gstin': fieldValue(_gstin),
      'state': fieldValue(_state),
      'address': fieldValue(_address),
      'notes': fieldValue(_notes),
      'status': _status,
    };
    final state = AppScope.read(context);
    final res = _editing ? await state.put('api/v1/clients/${widget.clientId}', body) : await state.post('api/v1/clients', body);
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
      return Scaffold(appBar: AppBar(title: Text(_editing ? 'Edit client' : 'New client')), body: const LoadingList());
    }
    if (_error != null) {
      return Scaffold(appBar: AppBar(title: const Text('Client')), body: ErrorBanner(message: _error!, onRetry: _load));
    }
    return FormPage(
      title: _editing ? 'Edit client' : 'New client',
      formKey: _formKey,
      busy: _busy,
      onSave: _save,
      saveLabel: _editing ? 'Save changes' : 'Create client',
      children: [
        LabeledField(label: 'Name', controller: _name, required: true),
        LabeledField(label: 'Company', controller: _company),
        LabeledField(label: 'Email', controller: _email, email: true),
        LabeledField(label: 'Phone', controller: _phone),
        LabeledField(label: 'GSTIN', controller: _gstin),
        LabeledField(label: 'State', controller: _state),
        LabeledField(label: 'Address', controller: _address, multiline: true),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            initialValue: _status,
            decoration: const InputDecoration(labelText: 'Status'),
            items: const [
              DropdownMenuItem(value: 'active', child: Text('Active')),
              DropdownMenuItem(value: 'inactive', child: Text('Inactive')),
            ],
            onChanged: (v) => setState(() => _status = v ?? 'active'),
          ),
        ),
        LabeledField(label: 'Notes', controller: _notes, multiline: true),
      ],
    );
  }
}
