import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'app_scope.dart';
import 'widgets.dart';

/// Helpers handed to [RecordDetailScreen] builders so a module can run its
/// own actions (move a lead stage, send a proposal) without re-implementing
/// loading, errors or refresh.
class RecordActions {
  /// POST a path; reloads the record on success and shows a snackbar on error.
  final Future<bool> Function(String path, JsonMap body) post;

  /// Confirms, DELETEs this record and pops back to the list on success.
  final Future<void> Function() deleteRecord;
  final Future<void> Function() reload;
  final bool canWrite;

  const RecordActions({required this.post, required this.deleteRecord, required this.reload, required this.canWrite});
}

/// Fetches one record (`GET path/id`) and renders module-specific sections.
class RecordDetailScreen extends StatefulWidget {
  final String title;
  final String path;
  final int id;
  final Widget Function(BuildContext, JsonMap, RecordActions) builder;

  const RecordDetailScreen({super.key, required this.title, required this.path, required this.id, required this.builder});

  @override
  State<RecordDetailScreen> createState() => _RecordDetailScreenState();
}

class _RecordDetailScreenState extends State<RecordDetailScreen> {
  bool _loading = true;
  bool _stale = false;
  String? _error;
  JsonMap _json = const {};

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
    final res = await AppScope.read(context).get('${widget.path}/${widget.id}');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (!res.ok) {
        _error = coreErrorMessage(res.error);
        return;
      }
      _json = unwrapSingle(res.data);
      _stale = res.stale;
    });
  }

  Future<bool> _post(String path, JsonMap body) async {
    final res = await AppScope.read(context).post(path, body);
    if (!mounted) return false;
    if (!res.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(coreErrorMessage(res.error))));
      return false;
    }
    await _load();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved.')));
    return true;
  }

  Future<void> _deleteRecord() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this record?'),
        content: const Text('This removes it from your CRM. On the server it is kept in Trash, where a manager can restore it.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: Theme.of(dialogContext).colorScheme.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final res = await AppScope.read(context).delete('${widget.path}/${widget.id}');
    if (!mounted) return;
    if (!res.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(coreErrorMessage(res.error))));
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    final canWrite = user?.canFull('sales') ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _loading
          ? const LoadingList()
          : _error != null
              ? ErrorBanner(message: _error!, onRetry: _load)
              : Column(children: [
                  if (_stale) const StaleBanner(),
                  Expanded(
                    child: RefreshIndicator(onRefresh: _load, child: widget.builder(context, _json, RecordActions(post: _post, deleteRecord: _deleteRecord, reload: _load, canWrite: canWrite))),
                  ),
                ]),
    );
  }
}

/// Red delete button for record detail screens (confirm + DELETE + pop back).
class DeleteRecordButton extends StatelessWidget {
  final String label;
  final Future<void> Function() onDelete;

  const DeleteRecordButton({super.key, required this.label, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: OutlinedButton.icon(
        onPressed: onDelete,
        icon: const Icon(Icons.delete_outline, size: 18),
        label: Text(label),
        style: OutlinedButton.styleFrom(foregroundColor: scheme.error, side: BorderSide(color: scheme.error.withValues(alpha: 0.5))),
      ),
    );
  }
}

/// Pushes an edit form and reloads the record when it saves.
class EditRecordButton extends StatelessWidget {
  final String label;
  final Widget Function() form;
  final Future<void> Function() reload;

  const EditRecordButton({super.key, required this.label, required this.form, required this.reload});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: OutlinedButton.icon(
        onPressed: () async {
          final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => form()));
          if (saved == true) await reload();
        },
        icon: const Icon(Icons.edit_outlined, size: 18),
        label: Text(label),
      ),
    );
  }
}

/// Standard header card for a record: title line + label/value rows.
class RecordHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? badge;
  final List<Widget> rows;

  const RecordHeader({super.key, required this.title, this.subtitle, this.badge, this.rows = const []});

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
          if (badge != null) badge!,
        ]),
        if ((subtitle ?? '').isNotEmpty) Text(subtitle!, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 8),
        ...rows,
      ]),
    );
  }
}
