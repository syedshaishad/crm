import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'app_scope.dart';
import 'clients_tab.dart';
import 'invoices_tab.dart';
import 'leads_screen.dart';
import 'tasks_tab.dart';
import 'widgets.dart';

/// Cross-register search over the four everyday lists (clients, invoices,
/// tasks, leads), each queried server-side with the same `?q=` the registers
/// use. Results are grouped; tapping one opens its detail screen.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  bool _searched = false;
  String? _error;
  List<Client> _clients = const [];
  List<Invoice> _invoices = const [];
  List<TaskItem> _tasks = const [];
  List<Lead> _leads = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _run(value.trim()));
  }

  Future<void> _run(String q) async {
    if (q.isEmpty) {
      setState(() {
        _searched = false;
        _clients = const [];
        _invoices = const [];
        _tasks = const [];
        _leads = const [];
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final state = AppScope.read(context);
    final enc = Uri.encodeQueryComponent(q);
    final results = await Future.wait([
      state.get('api/v1/clients?q=$enc&per_page=5'),
      state.get('api/v1/invoices?q=$enc&per_page=5'),
      state.get('api/v1/tasks?q=$enc&per_page=5'),
      state.get('api/v1/leads?q=$enc&per_page=5'),
    ]);
    if (!mounted) return;
    List<T> rows<T>(int i, T Function(JsonMap) fromJson) {
      final res = results[i];
      if (!res.ok) return const [];
      return ApiPage.fromJson((res.data as JsonMap?) ?? const {}, fromJson).items;
    }

    final failed = results.where((r) => !r.ok).toList();
    setState(() {
      _loading = false;
      _searched = true;
      _clients = rows(0, Client.fromJson);
      _invoices = rows(1, Invoice.fromJson);
      _tasks = rows(2, TaskItem.fromJson);
      _leads = rows(3, Lead.fromJson);
      if (failed.isNotEmpty && _clients.isEmpty && _invoices.isEmpty && _tasks.isEmpty && _leads.isEmpty) {
        _error = coreErrorMessage(failed.first.error);
      }
    });
  }

  bool get _noResults => _searched && !_loading && _clients.isEmpty && _invoices.isEmpty && _tasks.isEmpty && _leads.isEmpty;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            controller: _query,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Search clients, invoices, tasks, leads…',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _loading
                  ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                  : (_query.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _query.clear();
                            _run('');
                          },
                        )),
            ),
            onChanged: _onChanged,
            onSubmitted: (v) => _run(v.trim()),
          ),
        ),
        Expanded(
          child: _error != null
              ? ErrorBanner(message: _error!, onRetry: () => _run(_query.text.trim()))
              : !_searched
                  ? const EmptyState(message: 'Type to search across your CRM.', icon: Icons.search)
                  : _noResults
                      ? const EmptyState(message: 'No matches found.', icon: Icons.search_off_outlined)
                      : ListView(padding: const EdgeInsets.only(bottom: 24), children: [
                          if (_clients.isNotEmpty) ...[
                            const _SectionTitle('Clients'),
                            for (final c in _clients)
                              ListTile(
                                leading: const TileIcon(icon: Icons.people_outline),
                                title: Text(c.displayName, style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text(c.email ?? c.phone ?? ''),
                                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClientDetailScreen(clientId: c.id, fallback: c))),
                              ),
                          ],
                          if (_invoices.isNotEmpty) ...[
                            const _SectionTitle('Invoices'),
                            for (final inv in _invoices)
                              ListTile(
                                leading: const TileIcon(icon: Icons.receipt_long_outlined),
                                title: Text(inv.number, style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text(inv.client ?? ''),
                                trailing: StatusBadge(inv.status),
                                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoiceId: inv.id))),
                              ),
                          ],
                          if (_tasks.isNotEmpty) ...[
                            const _SectionTitle('Tasks'),
                            for (final t in _tasks)
                              ListTile(
                                leading: const TileIcon(icon: Icons.task_alt_outlined, color: Color(0xFF15803D)),
                                title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text(t.project ?? t.status),
                                trailing: PriorityDot(priority: t.priority),
                                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TaskDetailScreen(taskId: t.id))),
                              ),
                          ],
                          if (_leads.isNotEmpty) ...[
                            const _SectionTitle('Leads'),
                            for (final l in _leads)
                              ListTile(
                                leading: const TileIcon(icon: Icons.filter_alt_outlined, color: Color(0xFF7C3AED)),
                                title: Text(l.displayName, style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text(l.name),
                                trailing: StatusBadge(l.stage),
                                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LeadDetailScreen(leadId: l.id))),
                              ),
                          ],
                        ]),
        ),
      ]),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Text(text, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant, letterSpacing: 0.4)),
    );
  }
}
