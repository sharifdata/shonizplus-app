import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/stores.dart';
import '../../play/gift.dart';
import '../widgets/common.dart';
import '../widgets/fun.dart';
import '../widgets/product_card.dart';
import 'product_list_screen.dart';

class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key, required this.product});

  final Product product;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  ProductDetail? _detail;
  String? _error;
  int? _variantId;

  @override
  void initState() {
    super.initState();
    _detail = catalog.cachedDetail(widget.product.id);
    _variantId = widget.product.variantId;
    _load();
  }

  Future<void> _load() async {
    try {
      await for (final d in catalog.detail(widget.product.id)) {
        if (!mounted) return;
        setState(() {
          _detail = d;
          _error = null;
          if (_variantId == null || !d.variants.any((v) => v.id == _variantId)) {
            _variantId = d.variants.isNotEmpty ? d.variants.first.id : d.base.variantId;
          }
        });
      }
    } catch (e) {
      if (mounted && _detail == null) setState(() => _error = errorText(e));
    }
  }

  Variant? get _variant {
    final d = _detail;
    if (d == null) return null;
    for (final v in d.variants) {
      if (v.id == _variantId) return v;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = _detail?.base ?? widget.product;
    final d = _detail;
    final v = _variant;
    final price = v?.price ?? p.price;
    final finalPrice = v?.finalPrice ?? p.finalPrice;
    final percent = v?.discountPercent ?? p.discountPercent;
    final inStock = v != null ? v.stock > 0 : p.inStock;
    final related = catalog.products.where((x) => x.category == p.category && x.id != p.id).take(10).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('جزئیات محصول'),
        actions: [
          ListenableBuilder(
            listenable: cart,
            builder: (context, _) => IconButton(
              onPressed: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                shellTab.value = 3;
              },
              icon: Badge(
                isLabelVisible: cart.count > 0,
                label: Text(fa(cart.count)),
                child: const Icon(Icons.shopping_bag_outlined),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(20),
            child: AspectRatio(
              aspectRatio: 1.15,
              child: NetImage(p.imageUrl, radius: 16),
            ),
          ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (p.brand.isNotEmpty) _Chip(p.brand, Icons.verified_outlined),
                    if (p.category.isNotEmpty)
                      _Chip(p.category, Icons.category_outlined, onTap: () {
                        push(
                          context,
                          ProductListScreen(
                            title: p.category,
                            products: catalog.products.where((x) => x.category == p.category).toList(),
                          ),
                        );
                      }),
                  ],
                ),
                const SizedBox(height: 12),
                Text(p.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.6)),
                if (d != null && d.reviewCount > 0) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, color: Brand.gold, size: 20),
                      const SizedBox(width: 4),
                      Text(fa(d.rating.toStringAsFixed(1)), style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(width: 6),
                      Text('(${fa(d.reviewCount)} نظر)', style: const TextStyle(color: Brand.muted, fontSize: 12.5)),
                    ],
                  ),
                ],
                if (p.sku.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('کد کالا: ${fa(p.sku)}', style: const TextStyle(color: Brand.muted, fontSize: 12)),
                ],
              ],
            ),
          ),
          if (d != null && d.variants.length > 1)
            _Box(
              title: 'انتخاب نوع',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final x in d.variants)
                    ChoiceChip(
                      label: Text('${fa(x.sku)} • ${money(x.finalPrice)}'),
                      selected: x.id == _variantId,
                      onSelected: (_) => setState(() => _variantId = x.id),
                    ),
                ],
              ),
            ),
          _Box(
            child: Row(
              children: [
                Icon(
                  inStock ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  color: inStock ? Brand.success : Brand.muted,
                  size: 20,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    inStock
                        ? (v != null && v.stock > 0 && v.stock <= 5
                            ? 'فقط ${fa(v.stock)} عدد در انبار باقی مانده'
                            : 'موجود در انبار')
                        : 'فعلاً ناموجود',
                    style: TextStyle(color: inStock ? Brand.success : Brand.muted, fontWeight: FontWeight.w600),
                  ),
                ),
                const Icon(Icons.local_shipping_outlined, size: 20, color: Brand.muted),
                const SizedBox(width: 4),
                const Text('ارسال شونیز', style: TextStyle(color: Brand.muted, fontSize: 12.5)),
              ],
            ),
          ),
          if (d == null && _error != null)
            _Box(child: Text(_error!, style: const TextStyle(color: Brand.muted))),
          if (d == null && _error == null)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          if (d != null && (d.shortDescription.isNotEmpty || d.description.isNotEmpty))
            _Box(
              title: 'معرفی محصول',
              child: Text(
                [d.shortDescription, d.description].where((s) => s.isNotEmpty).join('\n\n'),
                style: const TextStyle(height: 1.9, color: Color(0xFF444444)),
              ),
            ),
          if (d != null && d.specs.isNotEmpty)
            _Box(
              title: 'مشخصات',
              child: Column(
                children: [
                  for (var i = 0; i < d.specs.length; i++)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                      decoration: BoxDecoration(
                        color: i.isEven ? const Color(0xFFF8F5F4) : Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 110,
                            child: Text(d.specs[i].name, style: const TextStyle(color: Brand.muted, fontSize: 13)),
                          ),
                          Expanded(
                            child: Text(fa(d.specs[i].value), style: const TextStyle(fontSize: 13, height: 1.7)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          if (related.isNotEmpty) ...[
            const SectionHeader('محصولات مشابه'),
            ProductStrip(related),
          ],
        ],
      ),
      bottomNavigationBar: _BuyBar(
        variantId: _variantId,
        price: price,
        finalPrice: finalPrice,
        percent: percent,
        inStock: inStock,
        maxQty: v?.stock,
      ),
    );
  }
}

class _BuyBar extends StatelessWidget {
  const _BuyBar({
    required this.variantId,
    required this.price,
    required this.finalPrice,
    required this.percent,
    required this.inStock,
    this.maxQty,
  });

  final int? variantId;
  final int price;
  final int finalPrice;
  final int percent;
  final bool inStock;
  final int? maxQty;

  @override
  Widget build(BuildContext context) {
    final vid = variantId;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, -2))],
      ),
      child: ListenableBuilder(
        listenable: cart,
        builder: (context, _) {
          final qty = vid == null ? 0 : cart.qtyOf(vid);
          final busy = vid != null && cart.busy.contains(vid);
          Widget action;
          if (!inStock || vid == null) {
            action = const FilledButton(onPressed: null, child: Text('ناموجود'));
          } else if (qty > 0) {
            action = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                QtyStepper(
                  qty: qty,
                  max: maxQty,
                  busy: busy,
                  onChanged: (n) async {
                    try {
                      await cart.setQty(vid, n);
                    } catch (e) {
                      if (context.mounted) toast(context, errorText(e), error: true);
                    }
                  },
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () {
                    Navigator.of(context).popUntil((r) => r.isFirst);
                    shellTab.value = 3;
                  },
                  child: const Text('مشاهده سبد'),
                ),
              ],
            );
          } else {
            action = FilledButton.icon(
              onPressed: busy ? null : () => addToCart(context, vid),
              icon: busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.add_shopping_cart_rounded),
              label: const Text('افزودن به سبد'),
            );
          }
          final row = Row(
            children: [
              Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: action)),
              PriceView(price: price, finalPrice: finalPrice, discountPercent: percent, big: true),
            ],
          );
          if (!inStock || vid == null) return row;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Bouncy(
                onTap: busy
                    ? null
                    : () async {
                        if (qty == 0) await addToCart(context, vid);
                        await Gift.I.update(enabled: true);
                        if (!context.mounted || cart.qtyOf(vid) == 0) return;
                        Navigator.of(context).popUntil((r) => r.isFirst);
                        shellTab.value = 3;
                      },
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Fun.pink, Fun.purple]),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  alignment: Alignment.center,
                  child: const Text('🎁 برای کسی هدیه بفرست و خوشحالش کن',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                ),
              ),
              row,
            ],
          );
        },
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.child, this.title});

  final Widget child;
  final String? title;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Text(title!, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, this.icon, {this.onTap});

  final String text;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Brand.red.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: Brand.red),
            const SizedBox(width: 4),
            Text(text, style: const TextStyle(fontSize: 12, color: Brand.red, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
