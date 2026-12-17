import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/session.dart';
import 'app_scope.dart';
import 'form_page.dart';
import 'widgets.dart';

/// Create (projectId == null) or edit a project.
class ProjectFormScreen extends StatefulWidget {
  final int? projectId;

  const ProjectFormScreen({super.key, this.projectId});

  @override
  State<ProjectFormScreen> createState() => _ProjectFormScreenState();
}

class _ProjectFormScreenState extends State<ProjectFormScreen> {
  static const _statuses = ['new', 'in_progress', 'on_hold', 'completed', 'cancelled'];

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _budget = TextEditingController();
  final _startDate = TextEditingController();
  final _dueDate = TextEditingController();
  List<Client> _clients = const [];
  int? _clientId;
  String _status = 'new';
  bool _loading = true;
  bool _busy = false;
  String? _error;

  bool get _editing => widget.projectId != null;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    for (final c in [_name, _description, _budget, _startDate, _dueDate]) {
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
    final clientsRes = await state.get('api/v1/clients?per_page=100');
    CoreResult? projectRes;
    if (_editing) projectRes = await state.get('api/v1/projects/${widget.projectId}');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (clientsRes.ok) {
        final map = (clientsRes.data as JsonMap?) ?? const {};
        _clients = (map['data'] as List? ?? const []).map((e) => Client.fromJson(e as JsonMap)).toList();
      }
      if (projectRes != null) {
        if (!projectRes.ok) {
          _error = coreErrorMessage(projectRes.error);
          return;
        }
        final j = (projectRes.data as JsonMap?) ?? const {};
        _name.text = '${j['name'] ?? ''}';
        _description.text = '${j['description'] ?? ''}';
        _budget.text = j['budget'] == null ? '' : '${j['budget']}';
        _startDate.text = '${j['start_date'] ?? ''}';
        _dueDate.text = '${j['due_date'] ?? ''}';
        _status = '${j['status'] ?? 'new'}';
        _clientId = (j['client_id'] as num?)?.toInt();
      }
    });
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final body = <String, dynamic>{
      'client_id': _clientId,
      'name': _name.text.trim(),
      'description': fieldValue(_description),
      'budget': double.tryParse(_budget.text.trim()) ?? 0,
      'status': _status,
      'start_date': fieldValue(_startDate),
      'due_date': fieldValue(_dueDate),
    };
    final state = AppScope.read(context);
    final res = _editing ? await state.put('api/v1/projects/${widget.projectId}', body) : await state.post('api/v1/projects', body);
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
      return Scaffold(appBar: AppBar(title: Text(_editing ? 'Edit project' : 'New project')), body: const LoadingList());
    }
    if (_error != null) {
      return Scaffold(appBar: AppBar(title: const Text('Project')), body: ErrorBanner(message: _error!, onRetry: _init));
    }
    return FormPage(
      title: _editing ? 'Edit project' : 'New project',
      formKey: _formKey,
      busy: _busy,
      onSave: _save,
      saveLabel: _editing ? 'Save changes' : 'Create project',
      children: [
        LabeledField(label: 'Name', controller: _name, required: true),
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
          child: DropdownButtonFormField<String>(
            initialValue: _status,
            decoration: const InputDecoration(labelText: 'Status'),
            items: [for (final s in _statuses) DropdownMenuItem(value: s, child: Text(s.replaceAll('_', ' ')))],
            onChanged: (v) => setState(() => _status = v ?? 'new'),
          ),
        ),
        LabeledField(label: 'Budget (₹)', controller: _budget),
        DateField(label: 'Start date', controller: _startDate),
        DateField(label: 'Due date', controller: _dueDate),
        LabeledField(label: 'Description', controller: _description, multiline: true),
      ],
    );
  }
}
