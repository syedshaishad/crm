import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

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
          leading: const TileIcon(icon: Icons.description_outlined),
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

/// Sends the proposal, then shows the client signing link the server hands
/// out at send time (it is never in list/detail payloads).
Future<void> _sendProposal(BuildContext context, JsonMap j, RecordActions actions) async {
  final res = await AppScope.read(context).post('api/v1/proposals/${j['id']}/send', const {});
  if (!context.mounted) return;
  if (!res.ok) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(coreErrorMessage(res.error))));
    return;
  }
  await actions.reload();
  if (!context.mounted) return;
  final link = _signingLink(res.data, AppScope.read(context).serverUrl);
  if (link == null) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Proposal sent.')));
    return;
  }
  await _showSigningLink(context, link);
}

/// Re-fetches the signing link for an already-sent proposal and shows it.
Future<void> _copySigningLink(BuildContext context, JsonMap j) async {
  final res = await AppScope.read(context).get('api/v1/proposals/${j['id']}/sign-link');
  if (!context.mounted) return;
  if (!res.ok) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(coreErrorMessage(res.error))));
    return;
  }
  final link = _signingLink(res.data, AppScope.read(context).serverUrl);
  if (link == null) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No signing link available.')));
    return;
  }
  await _showSigningLink(context, link);
}

/// Pull the signing URL out of either response shape: send() puts the token
/// next to `data`, sign-link returns `url` directly.
String? _signingLink(dynamic data, String? serverUrl) {
  if (data is! JsonMap) return null;
  final url = data['url'] as String?;
  if (url != null && url.isNotEmpty) return url;
  final token = (data['sign_token'] ?? (data['data'] as JsonMap?)?['sign_token']) as String?;
  if (token == null || token.isEmpty || serverUrl == null) return null;
  return '$serverUrl/proposals/sign/$token';
}

Future<void> _showSigningLink(BuildContext context, String link) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Signing link ready'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Share this link with your client to review and sign the proposal.', style: TextStyle(color: Theme.of(dialogContext).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        Container(
          width: double.maxFinite,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Theme.of(dialogContext).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
          child: SelectableText(link, style: const TextStyle(fontSize: 13)),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('Close')),
        OutlinedButton(
          onPressed: () {
            Navigator.of(dialogContext).pop();
            // Fire-and-forget: some hosts (tests, restricted desktops) never
            // answer the clipboard channel; the link stays selectable above.
            Clipboard.setData(ClipboardData(text: link)).catchError((Object _) {});
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link copied.')));
          },
          child: const Text('Copy'),
        ),
        FilledButton(
          onPressed: () async {
            try {
              await Share.share('Please review and sign our proposal: $link', subject: 'Proposal signing link');
            } catch (_) {
              try {
                await Clipboard.setData(ClipboardData(text: link));
              } catch (_) {}
            }
            if (!dialogContext.mounted) return;
            Navigator.of(dialogContext).pop();
          },
          child: const Text('Share'),
        ),
      ],
    ),
  );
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
                onPressed: () => _sendProposal(context, j, actions),
                icon: const Icon(Icons.send_outlined, size: 18),
                label: const Text('Send to client'),
              ),
            ),
          if (actions.canWrite && status != 'draft')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: OutlinedButton.icon(
                onPressed: () => _copySigningLink(context, j),
                icon: const Icon(Icons.copy_outlined, size: 18),
                label: const Text('Copy signing link'),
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
                  final invId = (unwrapSingle(res.data)['id'] as num?)?.toInt();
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
