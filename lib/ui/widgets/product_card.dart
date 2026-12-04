import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/stores.dart';
import '../../play/progress.dart';
import '../screens/product_screen.dart';
import 'common.dart';

Future<void> addToCart(BuildContext context, int variantId, {int quantity = 1}) async {
  try {
    await cart.add(variantId, quantity: quantity);
    if (context.mounted) toast(context, 'به سبد خرید اضافه شد 🛒');
    await Progress.I.addedToCart();
  } catch (e) {
    if (context.mounted) toast(context, errorText(e), error: true);
  }
}

class ProductCard extends StatelessWidget {
  const ProductCard(this.product, {super.key, this.width});

  final Product product;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final p = product;
    return SizedBox(
      width: width,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => push(context, ProductScreen(product: p)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: NetImage(p.imageUrl, radius: 10),
                      ),
                    ),
                    if (!p.inStock)
                      Positioned.fill(
                        child: Container(
                          color: Colors.white.withValues(alpha: 0.55),
                          alignment: Alignment.center,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Brand.ink.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text('ناموجود', style: TextStyle(color: Colors.white, fontSize: 12)),
                          ),
                        ),
                      ),
                    if (p.isNew)
                      const Positioned(top: 10, right: 10, child: _Tag('جدید', Brand.success)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
                child: SizedBox(
                  height: 40,
                  child: Text(
                    p.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, height: 1.6, fontWeight: FontWeight.w500),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 10, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: PriceView(
                            price: p.price,
                            finalPrice: p.finalPrice,
                            discountPercent: p.discountPercent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    _CardCartButton(p),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardCartButton extends StatelessWidget {
  const _CardCartButton(this.p);

  final Product p;

  @override
  Widget build(BuildContext context) {
    final vid = p.variantId;
    if (!p.inStock || vid == null) return const SizedBox(width: 36, height: 36);
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        final qty = cart.qtyOf(vid);
        final busy = cart.busy.contains(vid);
        if (qty > 0) {
          return Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: Brand.red, borderRadius: BorderRadius.circular(10)),
            alignment: Alignment.center,
            child: busy
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(qty > 99 ? '+۹۹' : fa(qty),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          );
        }
        return SizedBox(
          width: 36,
          height: 36,
          child: IconButton.filled(
            padding: EdgeInsets.zero,
            style: IconButton.styleFrom(
              backgroundColor: Brand.red.withValues(alpha: 0.1),
              foregroundColor: Brand.red,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: busy ? null : () => addToCart(context, vid),
            icon: busy
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.add_shopping_cart_rounded, size: 19),
          ),
        );
      },
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
    );
  }
}

class ProductGrid extends StatelessWidget {
  const ProductGrid(this.products, {super.key});

  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 230,
          mainAxisExtent: 296,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, i) => ProductCard(products[i]),
          childCount: products.length,
        ),
      ),
    );
  }
}

class ProductStrip extends StatelessWidget {
  const ProductStrip(this.products, {super.key});

  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 296,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: products.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) => ProductCard(products[i], width: 168),
      ),
    );
  }
}
