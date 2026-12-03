import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/stores.dart';
import '../widgets/common.dart';
import 'product_list_screen.dart';
import 'search_screen.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('دسته‌بندی محصولات'),
        actions: [
          IconButton(
            onPressed: () => push(context, const SearchScreen()),
            icon: const Icon(Icons.search_rounded),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: catalog,
        builder: (context, _) {
          final roots = catalog.rootCategories;
          if (roots.isEmpty) {
            // Categories API unavailable: fall back to the categories printed on products.
            final names = catalog.productCategoryNames;
            if (names.isEmpty) {
              return const EmptyState(icon: Icons.grid_view_rounded, title: 'دسته‌بندی‌ای موجود نیست');
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final n in names)
                  _Tile(
                    title: n,
                    count: catalog.products.where((p) => p.category == n).length,
                    onTap: () => push(
                      context,
                      ProductListScreen(title: n, products: catalog.products.where((p) => p.category == n).toList()),
                    ),
                  ),
              ],
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _Tile(
                title: 'همه محصولات',
                count: catalog.products.length,
                highlight: true,
                onTap: () => push(context, ProductListScreen(title: 'همه محصولات', products: catalog.products)),
              ),
              for (final c in roots) _CategoryTile(c),
            ],
          );
        },
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile(this.c);

  final Category c;

  @override
  Widget build(BuildContext context) {
    final children = catalog.childrenOf(c);
    final products = catalog.productsIn(c);
    if (children.isEmpty) {
      return _Tile(
        title: c.name,
        count: products.length,
        onTap: () => push(context, ProductListScreen(title: c.name, products: products)),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            shape: const RoundedRectangleBorder(),
            leading: const _Dot(),
            title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${fa(products.length)} محصول', style: const TextStyle(fontSize: 12, color: Brand.muted)),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            children: [
              ListTile(
                dense: true,
                title: Text('همه ${c.name}'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => push(context, ProductListScreen(title: c.name, products: products)),
              ),
              for (final child in children)
                ListTile(
                  dense: true,
                  title: Text(child.name),
                  subtitle: Text('${fa(catalog.productsIn(child).length)} محصول'),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => push(
                    context,
                    ProductListScreen(title: child.name, products: catalog.productsIn(child)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.title, required this.count, required this.onTap, this.highlight = false});

  final String title;
  final int count;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        color: highlight ? Brand.red : null,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: highlight ? const Icon(Icons.apps_rounded, color: Colors.white) : const _Dot(),
          title: Text(
            title,
            style: TextStyle(fontWeight: FontWeight.w700, color: highlight ? Colors.white : null),
          ),
          subtitle: Text(
            '${fa(count)} محصول',
            style: TextStyle(fontSize: 12, color: highlight ? Colors.white70 : Brand.muted),
          ),
          trailing: Icon(Icons.chevron_left, color: highlight ? Colors.white : null),
          onTap: onTap,
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: Brand.red.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
        child: const Icon(Icons.cookie_outlined, color: Brand.red, size: 20),
      );
}
