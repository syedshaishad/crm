import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'api_list.dart';
import 'app_scope.dart';
import 'task_form.dart';
import 'widgets.dart';

/// Task list with status chips; the detail screen can move the task forward.
class TasksTab extends StatefulWidget {
  final int refreshToken;

  const TasksTab({super.key, this.refreshToken = 0});

  @override
  State<TasksTab> createState() => _TasksTabState();
}

class _TasksTabState extends State<TasksTab> {
  static const _statuses = ['all', 'todo', 'in_progress', 'review', 'done'];
  String _status = 'all';
  int _refresh = 0;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SizedBox(
        height: 46,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          itemCount: _statuses.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final s = _statuses[i];
            return ChoiceChip(
              label: Text(s == 'all' ? 'All' : s.replaceAll('_', ' ')),
              selected: _status == s,
              onSelected: (_) => setState(() => _status = s),
            );
          },
        ),
      ),
      Expanded(
        child: ApiList<TaskItem>(
          path: 'api/v1/tasks',
          query: {if (_status != 'all') 'status': _status},
          refreshToken: _refresh + widget.refreshToken,
          fromJson: TaskItem.fromJson,
          emptyText: _status == 'all' ? 'No tasks yet' : 'No ${_status.replaceAll('_', ' ')} tasks',
          itemBuilder: (context, t) => ListTile(
            leading: TileIcon(
              icon: t.status == 'done' ? Icons.check_circle : Icons.radio_button_unchecked,
              color: t.status == 'done' ? const Color(0xFF15803D) : null,
            ),
            title: Text(t.title, style: TextStyle(fontWeight: FontWeight.w600, decoration: t.status == 'done' ? TextDecoration.lineThrough : null)),
            subtitle: Text(
              [if ((t.project ?? '').isNotEmpty) t.project!, if ((t.assignedTo ?? '').isNotEmpty) t.assignedTo!, if (t.dueDate != null) shortDate(t.dueDate)].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: PriorityDot(priority: t.priority),
            onTap: () async {
              final gone = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => TaskDetailScreen(taskId: t.id)));
              if (gone == true && mounted) setState(() => _refresh++);
            },
          ),
        ),
      ),
    ]);
  }
}

class PriorityDot extends StatelessWidget {
  final String priority;

  const PriorityDot({super.key, required this.priority});

  @override
  Widget build(BuildContext context) {
    final color = switch (priority) {
      'high' || 'urgent' => const Color(0xFFB91C1C),
      'medium' => const Color(0xFFB45309),
      _ => const Color(0xFF6B7280),
    };
    return Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
  }
}

class TaskDetailScreen extends StatefulWidget {
  final int taskId;

  const TaskDetailScreen({super.key, required this.taskId});

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  static const _flow = ['todo', 'in_progress', 'review', 'done'];

  bool _loading = true;
  bool _moving = false;
  String? _error;
  TaskItem? _task;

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
    final res = await AppScope.read(context).get('api/v1/tasks/${widget.taskId}');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (!res.ok) {
        _error = coreErrorMessage(res.error);
        return;
      }
      _task = TaskItem.fromJson(unwrapSingle(res.data));
    });
  }

  Future<void> _move(String status) async {
    setState(() => _moving = true);
    final res = await AppScope.read(context).post('api/v1/tasks/${widget.taskId}/move', {'status': status});
    if (!mounted) return;
    setState(() => _moving = false);
    if (!res.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(coreErrorMessage(res.error))));
      return;
    }
    setState(() => _task = TaskItem.fromJson(unwrapSingle(res.data)));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Moved to ${status.replaceAll('_', ' ')}')));
  }

  @override
  Widget build(BuildContext context) {
    final canWrite = AppScope.of(context).user?.canFull('work') ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Task'),
        actions: [
          if (canWrite)
            IconButton(
              tooltip: 'Edit task',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => TaskFormScreen(taskId: widget.taskId)));
                if (saved == true) await _load();
              },
            ),
        ],
      ),
      body: _loading
          ? const LoadingList()
          : _error != null
              ? ErrorBanner(message: _error!, onRetry: _load)
              : _task == null
                  ? const EmptyState(message: 'Task not found')
                  : _detail(_task!, canWrite),
    );
  }

  Widget _detail(TaskItem task, bool canWrite) {
    final idx = _flow.indexOf(task.status);
    final nextStatus = idx >= 0 && idx < _flow.length - 1 ? _flow[idx + 1] : null;

    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      SurfaceCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(task.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
            StatusBadge(task.status),
          ]),
          const SizedBox(height: 8),
          if ((task.description ?? '').isNotEmpty)
            Text(task.description!, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, height: 1.4)),
          const SizedBox(height: 8),
          if ((task.project ?? '').isNotEmpty) DetailRow(label: 'Project', value: task.project!),
          if ((task.assignedTo ?? '').isNotEmpty) DetailRow(label: 'Assigned', value: task.assignedTo!),
          DetailRow(label: 'Priority', value: task.priority),
          if (task.dueDate != null) DetailRow(label: 'Due', value: shortDate(task.dueDate)),
        ]),
      ),
      if (canWrite && nextStatus != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: FilledButton.icon(
            onPressed: _moving ? null : () => _move(nextStatus),
            icon: _moving
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.arrow_forward, size: 18),
            label: Text('Move to ${nextStatus.replaceAll('_', ' ')}'),
          ),
        ),
      if (canWrite && task.status != 'done')
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: OutlinedButton.icon(
            onPressed: _moving ? null : () => _move('done'),
            icon: const Icon(Icons.check, size: 18),
            label: const Text('Mark done'),
          ),
        ),
      if (canWrite)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: OutlinedButton.icon(
            onPressed: _moving ? null : _deleteTask,
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Delete task'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
              side: BorderSide(color: Theme.of(context).colorScheme.error.withValues(alpha: 0.5)),
            ),
          ),
        ),
    ]);
  }

  Future<void> _deleteTask() async {
    if (!await confirmDelete(context) || !mounted) return;
    setState(() => _moving = true);
    final res = await AppScope.read(context).delete('api/v1/tasks/${widget.taskId}');
    if (!mounted) return;
    setState(() => _moving = false);
    if (!res.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(coreErrorMessage(res.error))));
      return;
    }
    Navigator.of(context).pop(true);
  }
}
