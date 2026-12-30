import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'product_form.dart';
import 'record_detail.dart';
import 'register_screen.dart';
import 'widgets.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  int _refresh = 0;

  @override
  Widget build(BuildContext context) {
    return RegisterScreen<Product>(
      refreshToken: _refresh,
      spec: RegisterSpec<Product>(
        title: 'Products',
        path: 'api/v1/products',
        searchHint: 'Search products',
        emptyText: 'No products yet',
        fromJson: Product.fromJson,
        createForm: () => const ProductFormScreen(),
        tileBuilder: (context, p) => ListTile(
          leading: const TileIcon(icon: Icons.inventory_2_outlined, color: Color(0xFF0D9488)),
          title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text([p.sku ?? '', p.hsnCode ?? ''].where((s) => s.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Text(money(p.rate), style: const TextStyle(fontWeight: FontWeight.w600)),
          onTap: () async {
            final gone = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ProductDetailScreen(productId: p.id)));
            if (gone == true && mounted) setState(() => _refresh++);
          },
        ),
      ),
    );
  }
}

class ProductDetailScreen extends StatelessWidget {
  final int productId;

  const ProductDetailScreen({super.key, required this.productId});

  @override
  Widget build(BuildContext context) {
    return RecordDetailScreen(
      title: 'Product',
      path: 'api/v1/products',
      id: productId,
      builder: (context, j, actions) => ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        RecordHeader(
          title: '${j['name'] ?? ''}',
          subtitle: '${j['sku'] ?? ''}',
          badge: StatusBadge('${j['status'] ?? 'active'}'),
          rows: [
            DetailRow(label: 'Rate', value: money((j['rate'] as num?) ?? 0)),
            if (j['tax_rate'] != null) DetailRow(label: 'GST', value: '${j['tax_rate']}%'),
            if (('${j['hsn_code'] ?? ''}').isNotEmpty) DetailRow(label: 'HSN', value: '${j['hsn_code']}'),
            if (('${j['unit'] ?? ''}').isNotEmpty) DetailRow(label: 'Unit', value: '${j['unit']}'),
            if (('${j['description'] ?? ''}').isNotEmpty) DetailRow(label: 'About', value: '${j['description']}'),
          ],
        ),
        EditRecordButton(label: 'Edit product', form: () => ProductFormScreen(productId: productId), reload: actions.reload),
        DeleteRecordButton(label: 'Delete product', onDelete: actions.deleteRecord),
      ]),
    );
  }
}
