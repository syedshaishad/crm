import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'expense_form.dart';
import 'record_detail.dart';
import 'register_screen.dart';
import 'widgets.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  int _refresh = 0;

  @override
  Widget build(BuildContext context) {
    return RegisterScreen<Expense>(
      refreshToken: _refresh,
      spec: RegisterSpec<Expense>(
        title: 'Expenses',
        path: 'api/v1/expenses',
        searchHint: 'Search expenses',
        emptyText: 'No expenses yet',
        filterParam: 'status',
        filterValues: const ['pending', 'approved', 'rejected'],
        fromJson: Expense.fromJson,
        createForm: () => const ExpenseFormScreen(),
        tileBuilder: (context, e) => ListTile(
          leading: const TileIcon(icon: Icons.receipt_outlined, color: Color(0xFFB45309)),
          title: Text(e.title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text([e.number, if ((e.vendor ?? '').isNotEmpty) e.vendor!].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(money(e.amount), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            StatusBadge(e.status),
          ]),
          onTap: () async {
            final gone = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ExpenseDetailScreen(expenseId: e.id)));
            if (gone == true && mounted) setState(() => _refresh++);
          },
        ),
      ),
    );
  }
}

class ExpenseDetailScreen extends StatelessWidget {
  final int expenseId;

  const ExpenseDetailScreen({super.key, required this.expenseId});

  @override
  Widget build(BuildContext context) {
    return RecordDetailScreen(
      title: 'Expense',
      path: 'api/v1/expenses',
      id: expenseId,
      builder: (context, j, actions) => ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        RecordHeader(
          title: '${j['title'] ?? ''}',
          subtitle: '${j['number'] ?? ''}',
          badge: StatusBadge('${j['status'] ?? 'pending'}'),
          rows: [
            DetailRow(label: 'Amount', value: money((j['amount'] as num?) ?? 0)),
            DetailRow(label: 'Category', value: '${j['category'] ?? 'general'}'),
            if (('${j['vendor'] ?? ''}').isNotEmpty) DetailRow(label: 'Vendor', value: '${j['vendor']}'),
            if (('${j['method'] ?? ''}').isNotEmpty) DetailRow(label: 'Paid by', value: '${j['method']}'),
            DetailRow(label: 'Spent on', value: shortDate('${j['spent_on'] ?? ''}')),
            if (('${j['project'] ?? ''}').isNotEmpty) DetailRow(label: 'Project', value: '${j['project']}'),
            if (('${j['notes'] ?? ''}').isNotEmpty) DetailRow(label: 'Notes', value: '${j['notes']}'),
          ],
        ),
        EditRecordButton(label: 'Edit expense', form: () => ExpenseFormScreen(expenseId: expenseId), reload: actions.reload),
        DeleteRecordButton(label: 'Delete expense', onDelete: actions.deleteRecord),
      ]),
    );
  }
}
