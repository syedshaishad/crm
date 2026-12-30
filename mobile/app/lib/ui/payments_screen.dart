import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'record_detail.dart';
import 'register_screen.dart';
import 'widgets.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  int _refresh = 0;

  @override
  Widget build(BuildContext context) {
    return RegisterScreen<Payment>(
      refreshToken: _refresh,
      spec: RegisterSpec<Payment>(
        title: 'Payments',
        path: 'api/v1/payments',
        searchHint: 'Search payments',
        emptyText: 'No payments yet',
        filterParam: 'method',
        filterValues: const ['cash', 'bank', 'upi', 'card', 'razorpay', 'credit', 'other'],
        fromJson: Payment.fromJson,
        tileBuilder: (context, p) => ListTile(
          leading: const TileIcon(icon: Icons.payments_outlined, color: Color(0xFF15803D)),
          title: Text('${p.number} · ${money(p.amount)}', style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text([p.client ?? '', p.invoice ?? ''].where((s) => s.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Text(shortDate(p.paidOn), style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12)),
          onTap: () async {
            final gone = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => PaymentDetailScreen(paymentId: p.id)));
            if (gone == true && mounted) setState(() => _refresh++);
          },
        ),
      ),
    );
  }
}

class PaymentDetailScreen extends StatelessWidget {
  final int paymentId;

  const PaymentDetailScreen({super.key, required this.paymentId});

  @override
  Widget build(BuildContext context) {
    return RecordDetailScreen(
      title: 'Payment',
      path: 'api/v1/payments',
      id: paymentId,
      builder: (context, j, actions) => ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        RecordHeader(
          title: money((j['amount'] as num?) ?? 0),
          subtitle: '${j['number'] ?? ''}',
          rows: [
            DetailRow(label: 'Client', value: '${j['client'] ?? 'Client #${j['client_id'] ?? ''}'}'),
            if (('${j['invoice'] ?? ''}').isNotEmpty) DetailRow(label: 'Invoice', value: '${j['invoice']}'),
            DetailRow(label: 'Method', value: '${j['method'] ?? ''}'),
            if (('${j['reference'] ?? ''}').isNotEmpty) DetailRow(label: 'Reference', value: '${j['reference']}'),
            DetailRow(label: 'Paid on', value: shortDate('${j['paid_on'] ?? ''}')),
            if (('${j['notes'] ?? ''}').isNotEmpty) DetailRow(label: 'Notes', value: '${j['notes']}'),
          ],
        ),
        DeleteRecordButton(label: 'Delete payment', onDelete: actions.deleteRecord),
      ]),
    );
  }
}
