import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'project_form.dart';
import 'record_detail.dart';
import 'register_screen.dart';
import 'widgets.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  int _refresh = 0;

  @override
  Widget build(BuildContext context) {
    return RegisterScreen<Project>(
      refreshToken: _refresh,
      spec: RegisterSpec<Project>(
        title: 'Projects',
        path: 'api/v1/projects',
        searchHint: 'Search projects',
        emptyText: 'No projects yet',
        filterParam: 'status',
        filterValues: const ['new', 'in_progress', 'on_hold', 'completed', 'cancelled'],
        fromJson: Project.fromJson,
        createForm: () => const ProjectFormScreen(),
        tileBuilder: (context, p) => ListTile(
          leading: const TileIcon(icon: Icons.folder_outlined, color: Color(0xFF0D9488)),
          title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(p.client ?? 'No client', maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(money(p.budget), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            StatusBadge(p.status),
          ]),
          onTap: () async {
            final gone = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ProjectDetailScreen(projectId: p.id)));
            if (gone == true && mounted) setState(() => _refresh++);
          },
        ),
      ),
    );
  }
}

class ProjectDetailScreen extends StatelessWidget {
  final int projectId;

  const ProjectDetailScreen({super.key, required this.projectId});

  @override
  Widget build(BuildContext context) {
    return RecordDetailScreen(
      title: 'Project',
      path: 'api/v1/projects',
      id: projectId,
      builder: (context, j, actions) => ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        RecordHeader(
          title: '${j['name'] ?? ''}',
          subtitle: '${j['client'] ?? ''}',
          badge: StatusBadge('${j['status'] ?? 'new'}'),
          rows: [
            DetailRow(label: 'Budget', value: money((j['budget'] as num?) ?? 0)),
            if (('${j['start_date'] ?? ''}').isNotEmpty) DetailRow(label: 'Starts', value: shortDate('${j['start_date']}')),
            if (('${j['due_date'] ?? ''}').isNotEmpty) DetailRow(label: 'Due', value: shortDate('${j['due_date']}')),
            if (('${j['description'] ?? ''}').isNotEmpty) DetailRow(label: 'About', value: '${j['description']}'),
          ],
        ),
        EditRecordButton(label: 'Edit project', form: () => ProjectFormScreen(projectId: projectId), reload: actions.reload),
        DeleteRecordButton(label: 'Delete project', onDelete: actions.deleteRecord),
      ]),
    );
  }
}
