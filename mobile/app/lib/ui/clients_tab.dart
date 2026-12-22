import 'dart:async';

import 'package:flutter/material.dart';

import '../core/models.dart';
import 'api_list.dart';
import 'app_scope.dart';
import 'client_form.dart';
import 'widgets.dart';

/// Client register with server-side search.
class ClientsTab extends StatefulWidget {
  const ClientsTab({super.key});

  @override
  State<ClientsTab> createState() => _ClientsTabState();
}

class _ClientsTabState extends State<ClientsTab> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _q = '';
  int _refresh = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: 'Search clients',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _q.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _search.clear();
                          setState(() => _q = '');
                        },
                      ),
              ),
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 350), () {
                  if (mounted) setState(() => _q = v.trim());
                });
              },
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            tooltip: 'New client',
            onPressed: () async {
              final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const ClientFormScreen()));
              if (saved == true && mounted) setState(() => _refresh++);
            },
            icon: const Icon(Icons.add),
          ),
        ]),
      ),
      Expanded(
        child: ApiList<Client>(
          path: 'api/v1/clients',
          query: {if (_q.isNotEmpty) 'q': _q},
          refreshToken: _refresh,
          fromJson: Client.fromJson,
          emptyText: _q.isEmpty ? 'No clients yet' : 'No clients match “$_q”',
          itemBuilder: (context, c) => ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
              child: Text(c.name.isNotEmpty ? c.name[0].toUpperCase() : '?', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)),
            ),
            title: Text(c.displayName, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(c.email ?? c.phone ?? c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(money(c.billed), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              Text('billed', style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 11)),
            ]),
            onTap: () async {
              final gone = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ClientDetailScreen(clientId: c.id, fallback: c)));
              if (gone == true && mounted) setState(() => _refresh++);
            },
          ),
        ),
      ),
    ]);
  }
}

/// One client: contacts, money summary and their invoices.
class ClientDetailScreen extends StatefulWidget {
  final int clientId;
  final Client? fallback;

  const ClientDetailScreen({super.key, required this.clientId, this.fallback});

  @override
  State<ClientDetailScreen> createState() => _ClientDetailScreenState();
}

class _ClientDetailScreenState extends State<ClientDetailScreen> {
  bool _loading = true;
  String? _error;
  JsonMap _json = const {};
  List<Invoice> _invoices = const [];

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
    final res = await AppScope.read(context).get('api/v1/clients/${widget.clientId}');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (!res.ok) {
        _error = coreErrorMessage(res.error);
        return;
      }
      _json = (res.data as JsonMap?) ?? const {};
      final inv = (_json['invoices'] as List? ?? const []);
      _invoices = inv.map((e) => Invoice.fromJson(e as JsonMap)).toList();
    });
  }

  Future<void> _deleteClient() async {
    if (!await confirmDelete(context) || !mounted) return;
    final res = await AppScope.read(context).delete('api/v1/clients/${widget.clientId}');
    if (!mounted) return;
    if (!res.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(coreErrorMessage(res.error))));
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = _json.isEmpty ? widget.fallback : Client.fromJson(_json);
    final canWrite = AppScope.of(context).user?.canFull('sales') ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text(c?.displayName ?? 'Client'),
        actions: [
          if (canWrite)
            IconButton(
              tooltip: 'Edit client',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ClientFormScreen(clientId: widget.clientId)));
                if (saved == true) await _load();
              },
            ),
          if (canWrite)
            IconButton(
              tooltip: 'Delete client',
              icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
              onPressed: _deleteClient,
            ),
        ],
      ),
      body: _loading
          ? const LoadingList()
          : _error != null
              ? ErrorBanner(message: _error!, onRetry: _load)
              : ListView(padding: const EdgeInsets.only(bottom: 24), children: [
                  SurfaceCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c?.displayName ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      if (c != null && (c.company ?? '').isNotEmpty && c.company != c.name)
                        Text(c.name, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 10),
                      if (c != null && (c.email ?? '').isNotEmpty) DetailRow(label: 'Email', value: c.email!),
                      if (c != null && (c.phone ?? '').isNotEmpty) DetailRow(label: 'Phone', value: c.phone!),
                      if ((_json['gstin'] as String? ?? '').isNotEmpty) DetailRow(label: 'GSTIN', value: '${_json['gstin']}'),
                      if ((_json['address'] as String? ?? '').isNotEmpty) DetailRow(label: 'Address', value: '${_json['address']}'),
                      DetailRow(label: 'Status', value: '', trailing: StatusBadge(c?.status ?? 'active')),
                    ]),
                  ),
                  SurfaceCard(
                    child: Row(children: [
                      Expanded(child: _MoneyCol(label: 'Billed', value: c?.billed ?? 0)),
                      Expanded(child: _MoneyCol(label: 'Collected', value: c?.collected ?? 0)),
                      Expanded(child: _MoneyCol(label: 'Outstanding', value: (c?.billed ?? 0) - (c?.collected ?? 0))),
                    ]),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 12, 20, 6),
                    child: Text('Invoices', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                  if (_invoices.isEmpty)
                    Padding(padding: const EdgeInsets.all(20), child: Text('No invoices for this client yet.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)))
                  else
                    SurfaceCard(
                      padding: EdgeInsets.zero,
                      child: Column(children: [
                        for (final inv in _invoices)
                          ListTile(
                            dense: true,
                            title: Text(inv.number, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(shortDate(inv.issueDate)),
                            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                              Text(money(inv.total), style: const TextStyle(fontWeight: FontWeight.w600)),
                              StatusBadge(inv.status),
                            ]),
                          ),
                      ]),
                    ),
                ]),
    );
  }
}

class _MoneyCol extends StatelessWidget {
  final String label;
  final double value;

  const _MoneyCol({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
      const SizedBox(height: 4),
      FittedBox(child: Text(money(value), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
    ]);
  }
}
