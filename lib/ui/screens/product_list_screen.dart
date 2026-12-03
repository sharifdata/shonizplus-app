import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';

enum _Sort { suggested, cheap, expensive, discount }

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key, required this.title, required this.products});

  final String title;
  final List<Product> products;

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  _Sort _sort = _Sort.suggested;
  bool _onlyInStock = false;

  List<Product> get _items {
    final list = widget.products.where((p) => !_onlyInStock || p.inStock).toList();
    switch (_sort) {
      case _Sort.suggested:
        list.sort((a, b) => a.inStock == b.inStock ? 0 : (a.inStock ? -1 : 1));
      case _Sort.cheap:
        list.sort((a, b) => a.finalPrice.compareTo(b.finalPrice));
      case _Sort.expensive:
        list.sort((a, b) => b.finalPrice.compareTo(a.finalPrice));
      case _Sort.discount:
        list.sort((a, b) => b.discountPercent.compareTo(a.discountPercent));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                children: [
                  FilterChip(
                    label: const Text('فقط موجود'),
                    selected: _onlyInStock,
                    onSelected: (v) => setState(() => _onlyInStock = v),
                  ),
                  const SizedBox(width: 8),
                  for (final s in _Sort.values) ...[
                    ChoiceChip(
                      label: Text(switch (s) {
                        _Sort.suggested => 'پیشنهادی',
                        _Sort.cheap => 'ارزان‌ترین',
                        _Sort.expensive => 'گران‌ترین',
                        _Sort.discount => 'بیشترین تخفیف',
                      }),
                      selected: _sort == s,
                      onSelected: (_) => setState(() => _sort = s),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text('${fa(items.length)} محصول', style: const TextStyle(color: Colors.black54)),
            ),
          ),
          if (items.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(icon: Icons.search_off_rounded, title: 'محصولی پیدا نشد'),
            )
          else
            ProductGrid(items),
        ],
      ),
    );
  }
}
