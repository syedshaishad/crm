import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'lead_form.dart';
import 'record_detail.dart';
import 'register_screen.dart';
import 'widgets.dart';

class LeadsScreen extends StatefulWidget {
  const LeadsScreen({super.key});

  @override
  State<LeadsScreen> createState() => _LeadsScreenState();
}

class _LeadsScreenState extends State<LeadsScreen> {
  int _refresh = 0;

  @override
  Widget build(BuildContext context) {
    return RegisterScreen<Lead>(
      refreshToken: _refresh,
      spec: RegisterSpec<Lead>(
        title: 'Leads',
        path: 'api/v1/leads',
        searchHint: 'Search leads',
        emptyText: 'No leads yet',
        filterParam: 'stage',
        filterValues: const ['new', 'contacted', 'qualified', 'proposal', 'won', 'lost'],
        fromJson: Lead.fromJson,
        createForm: () => const LeadFormScreen(),
        tileBuilder: (context, l) => ListTile(
          leading: const TileIcon(icon: Icons.filter_alt_outlined, color: Color(0xFF7C3AED)),
          title: Text(l.displayName, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text([l.name, if ((l.city ?? '').isNotEmpty) l.city!].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(money(l.value), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            StatusBadge(l.stage),
          ]),
          onTap: () async {
            final gone = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => LeadDetailScreen(leadId: l.id)));
            if (gone == true && mounted) setState(() => _refresh++);
          },
        ),
      ),
    );
  }
}

class LeadDetailScreen extends StatelessWidget {
  final int leadId;

  const LeadDetailScreen({super.key, required this.leadId});

  static const _stages = ['new', 'contacted', 'qualified', 'proposal', 'won', 'lost'];

  @override
  Widget build(BuildContext context) {
    return RecordDetailScreen(
      title: 'Lead',
      path: 'api/v1/leads',
      id: leadId,
      builder: (context, j, actions) {
        final stage = '${j['stage'] ?? 'new'}';
        return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          RecordHeader(
            title: '${j['company'] ?? j['name'] ?? ''}',
            subtitle: '${j['name'] ?? ''}',
            badge: StatusBadge(stage),
            rows: [
              if (('${j['email'] ?? ''}').isNotEmpty) DetailRow(label: 'Email', value: '${j['email']}'),
              if (('${j['phone'] ?? ''}').isNotEmpty) DetailRow(label: 'Phone', value: '${j['phone']}'),
              if (('${j['city'] ?? ''}').isNotEmpty) DetailRow(label: 'City', value: '${j['city']}'),
              if (('${j['source'] ?? ''}').isNotEmpty) DetailRow(label: 'Source', value: '${j['source']}'),
              DetailRow(label: 'Value', value: money((j['value'] as num?) ?? 0)),
              if (('${j['follow_up_on'] ?? ''}').isNotEmpty) DetailRow(label: 'Follow up', value: shortDate('${j['follow_up_on']}')),
              if (('${j['assigned_to'] ?? ''}').isNotEmpty) DetailRow(label: 'Assigned', value: '${j['assigned_to']}'),
              if (('${j['notes'] ?? ''}').isNotEmpty) DetailRow(label: 'Notes', value: '${j['notes']}'),
            ],
          ),
          if (actions.canWrite)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: OutlinedButton.icon(
                onPressed: () async {
                  final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => LeadFormScreen(leadId: leadId)));
                  if (saved == true) await actions.reload();
                },
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Edit lead'),
              ),
            ),
          if (actions.canWrite) DeleteRecordButton(label: 'Delete lead', onDelete: actions.deleteRecord),
          if (actions.canWrite)
            SurfaceCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Move stage', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final s in _stages)
                    ChoiceChip(
                      label: Text(s),
                      selected: stage == s,
                      onSelected: (_) => actions.post('api/v1/leads/${j['id']}/move', {'stage': s}),
                    ),
                ]),
              ]),
            ),
        ]);
      },
    );
  }
}
