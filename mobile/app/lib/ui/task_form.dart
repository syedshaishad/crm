import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/session.dart';
import 'app_scope.dart';
import 'form_page.dart';
import 'widgets.dart';

/// Create (taskId == null) or edit a task. The assignee picker is left out:
/// the v1 API does not expose a users list.
class TaskFormScreen extends StatefulWidget {
  final int? taskId;

  const TaskFormScreen({super.key, this.taskId});

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  static const _priorities = ['low', 'medium', 'high', 'urgent'];
  static const _statuses = ['todo', 'in_progress', 'review', 'done'];

  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _dueDate = TextEditingController();
  List<Project> _projects = const [];
  int? _projectId;
  String _priority = 'medium';
  String _status = 'todo';
  bool _loading = false;
  bool _busy = false;
  String? _error;

  bool get _editing => widget.taskId != null;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _dueDate.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = AppScope.read(context);
    final projectsRes = await state.get('api/v1/projects?per_page=100');
    CoreResult? taskRes;
    if (_editing) taskRes = await state.get('api/v1/tasks/${widget.taskId}');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (projectsRes.ok) {
        final map = (projectsRes.data as JsonMap?) ?? const {};
        _projects = (map['data'] as List? ?? const []).map((e) => Project.fromJson(e as JsonMap)).toList();
      }
      if (taskRes != null) {
        if (!taskRes.ok) {
          _error = coreErrorMessage(taskRes.error);
          return;
        }
        final j = (taskRes.data as JsonMap?) ?? const {};
        _title.text = '${j['title'] ?? ''}';
        _description.text = '${j['description'] ?? ''}';
        _dueDate.text = '${j['due_date'] ?? ''}';
        _priority = '${j['priority'] ?? 'medium'}';
        _status = '${j['status'] ?? 'todo'}';
        _projectId = (j['project_id'] as num?)?.toInt();
      }
    });
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final body = <String, dynamic>{
      'title': _title.text.trim(),
      'description': fieldValue(_description),
      'due_date': fieldValue(_dueDate),
      'priority': _priority,
      'status': _status,
      'project_id': _projectId,
    };
    final state = AppScope.read(context);
    final res = _editing ? await state.put('api/v1/tasks/${widget.taskId}', body) : await state.post('api/v1/tasks', body);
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
      return Scaffold(appBar: AppBar(title: Text(_editing ? 'Edit task' : 'New task')), body: const LoadingList());
    }
    if (_error != null) {
      return Scaffold(appBar: AppBar(title: const Text('Task')), body: ErrorBanner(message: _error!, onRetry: _init));
    }
    return FormPage(
      title: _editing ? 'Edit task' : 'New task',
      formKey: _formKey,
      busy: _busy,
      onSave: _save,
      saveLabel: _editing ? 'Save changes' : 'Create task',
      children: [
        LabeledField(label: 'Title', controller: _title, required: true),
        LabeledField(label: 'Description', controller: _description, multiline: true),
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
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            initialValue: _priority,
            decoration: const InputDecoration(labelText: 'Priority'),
            items: [for (final p in _priorities) DropdownMenuItem(value: p, child: Text(p))],
            onChanged: (v) => setState(() => _priority = v ?? 'medium'),
          ),
        ),
        if (_editing)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Status'),
              items: [for (final s in _statuses) DropdownMenuItem(value: s, child: Text(s.replaceAll('_', ' ')))],
              onChanged: (v) => setState(() => _status = v ?? 'todo'),
            ),
          ),
        DateField(label: 'Due date', controller: _dueDate),
      ],
    );
  }
}
