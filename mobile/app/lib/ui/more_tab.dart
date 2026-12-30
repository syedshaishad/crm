import 'package:material_ui/material_ui.dart';

import 'expenses_screen.dart';
import 'leads_screen.dart';
import 'payments_screen.dart';
import 'products_screen.dart';
import 'projects_screen.dart';
import 'proposals_screen.dart';
import 'theme.dart';

/// Grid of the registers that do not get their own bottom-nav slot.
class MoreTab extends StatelessWidget {
  const MoreTab({super.key});

  @override
  Widget build(BuildContext context) {
    final entries = <(String, IconData, Widget Function())>[
      ('Leads', Icons.filter_alt_outlined, () => const LeadsScreen()),
      ('Projects', Icons.folder_outlined, () => const ProjectsScreen()),
      ('Payments', Icons.payments_outlined, () => const PaymentsScreen()),
      ('Expenses', Icons.receipt_outlined, () => const ExpensesScreen()),
      ('Proposals', Icons.description_outlined, () => const ProposalsScreen()),
      ('Products', Icons.inventory_2_outlined, () => const ProductsScreen()),
    ];

    return GridView(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.55,
      ),
      children: [
        for (final e in entries)
          _Tile(
            label: e.$1,
            icon: e.$2,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => e.$3())),
          ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _Tile({required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Icon(icon, color: brandColor),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}
