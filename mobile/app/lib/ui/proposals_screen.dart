import 'package:flutter/material.dart';

import '../core/models.dart';
import 'app_scope.dart';
import 'document_form.dart';
import 'invoices_tab.dart';
import 'record_detail.dart';
import 'register_screen.dart';
import 'widgets.dart';

class ProposalsScreen extends StatefulWidget {
  const ProposalsScreen({super.key});

  @override
  State<ProposalsScreen> createState() => _ProposalsScreenState();
}

class _ProposalsScreenState extends State<ProposalsScreen> {
  int _refresh = 0;

  @override
  Widget build(BuildContext context) {
    return RegisterScreen<Proposal>(
      refreshToken: _refresh,
      spec: RegisterSpec<Proposal>(
        title: 'Proposals',
        path: 'api/v1/proposals',
        searchHint: 'Search proposals',
        emptyText: 'No proposals yet',
        filterParam: 'status',
        filterValues: const ['draft', 'sent', 'accepted', 'declined', 'expired', 'invoiced'],
        fromJson: Proposal.fromJson,
        createForm: () => const DocumentFormScreen(kind: DocKind.proposal),
        tileBuilder: (context, p) => ListTile(
          title: Text(p.number, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(p.client ?? p.subject ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(money(p.total), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            StatusBadge(p.status),
          ]),
          onTap: () async {
            final gone = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ProposalDetailScreen(proposalId: p.id)));
            if (gone == true && mounted) setState(() => _refresh++);
          },
        ),
      ),
    );
  }
}

class ProposalDetailScreen extends StatelessWidget {
  final int proposalId;

  const ProposalDetailScreen({super.key, required this.proposalId});

  @override
  Widget build(BuildContext context) {
    return RecordDetailScreen(
      title: 'Proposal',
      path: 'api/v1/proposals',
      id: proposalId,
      builder: (context, j, actions) {
        final status = '${j['status'] ?? 'draft'}';
        return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          RecordHeader(
            title: '${j['number'] ?? ''}',
            subtitle: '${j['client'] ?? ''}',
            badge: StatusBadge(status),
            rows: [
              if (('${j['subject'] ?? ''}').isNotEmpty) DetailRow(label: 'Subject', value: '${j['subject']}'),
              DetailRow(label: 'Total', value: money((j['total'] as num?) ?? 0)),
              DetailRow(label: 'Valid until', value: shortDate('${j['valid_until'] ?? ''}')),
              if (('${j['signed_by'] ?? ''}').isNotEmpty) DetailRow(label: 'Signed by', value: '${j['signed_by']}'),
              if (('${j['signed_at'] ?? ''}').isNotEmpty) DetailRow(label: 'Signed at', value: shortDate('${j['signed_at']}')),
            ],
          ),
          if (actions.canWrite && status == 'draft')
            EditRecordButton(label: 'Edit proposal', form: () => DocumentFormScreen(kind: DocKind.proposal, id: (j['id'] as num?)?.toInt()), reload: actions.reload),
          if (actions.canWrite && status == 'draft')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: FilledButton.icon(
                onPressed: () => actions.post('api/v1/proposals/${j['id']}/send', const {}),
                icon: const Icon(Icons.send_outlined, size: 18),
                label: const Text('Send to client'),
              ),
            ),
          if (actions.canWrite && (status == 'accepted' || status == 'invoiced'))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: FilledButton.icon(
                onPressed: () async {
                  // The server's convert is idempotent: calling it on an
                  // already-invoiced proposal just returns that invoice.
                  final res = await AppScope.read(context).post('api/v1/proposals/${j['id']}/convert', const {});
                  if (!context.mounted) return;
                  if (!res.ok) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(coreErrorMessage(res.error))));
                    return;
                  }
                  final invId = (((res.data as JsonMap?) ?? const {})['id'] as num?)?.toInt();
                  await actions.reload();
                  if (!context.mounted || invId == null) return;
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoiceId: invId)));
                },
                icon: Icon(status == 'accepted' ? Icons.receipt_long_outlined : Icons.open_in_new, size: 18),
                label: Text(status == 'accepted' ? 'Convert to invoice' : 'View invoice'),
              ),
            ),
          if (actions.canWrite) DeleteRecordButton(label: 'Delete proposal', onDelete: actions.deleteRecord),
        ]);
      },
    );
  }
}
