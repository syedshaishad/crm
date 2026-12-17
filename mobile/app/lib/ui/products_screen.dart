import 'package:flutter/material.dart';

import '../core/models.dart';
import 'product_form.dart';
import 'record_detail.dart';
import 'register_screen.dart';
import 'widgets.dart';

class ProductsScreen extends StatelessWidget {
  const ProductsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RegisterScreen<Product>(
      spec: RegisterSpec<Product>(
        title: 'Products',
        path: 'api/v1/products',
        searchHint: 'Search products',
        emptyText: 'No products yet',
        fromJson: Product.fromJson,
        createForm: () => const ProductFormScreen(),
        tileBuilder: (context, p) => ListTile(
          title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text([p.sku ?? '', p.hsnCode ?? ''].where((s) => s.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Text(money(p.rate), style: const TextStyle(fontWeight: FontWeight.w600)),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductDetailScreen(productId: p.id))),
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
      ]),
    );
  }
}
