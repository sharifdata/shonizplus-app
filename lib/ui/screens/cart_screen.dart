import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/stores.dart';
import '../../play/gift.dart';
import '../widgets/common.dart';
import 'checkout_screen.dart';
import 'login_screen.dart';
import 'product_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  Future<void> _checkout(BuildContext context) async {
    if (!auth.loggedIn) {
      final ok = await push<bool>(context, const LoginScreen(reason: 'برای ثبت سفارش وارد حساب کاربری شوید'));
      if (ok != true || !context.mounted) return;
    }
    await push(context, const CheckoutScreen());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('سبد خرید'),
        actions: [
          ListenableBuilder(
            listenable: cart,
            builder: (context, _) => (cart.data?.isEmpty ?? true)
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'خالی کردن سبد',
                    icon: const Icon(Icons.delete_sweep_outlined),
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: const Text('خالی کردن سبد خرید'),
                          content: const Text('همه کالاها از سبد حذف شوند؟'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف')),
                            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف همه')),
                          ],
                        ),
                      );
                      if (ok != true) return;
                      try {
                        for (final l in List<CartLine>.from(cart.data!.lines)) {
                          await cart.remove(l.variantId);
                        }
                      } catch (e) {
                        if (context.mounted) toast(context, errorText(e), error: true);
                      }
                    },
                  ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: cart,
        builder: (context, _) {
          final data = cart.data;
          if (data == null && cart.loading) return const Center(child: CircularProgressIndicator());
          if (data == null || data.isEmpty) {
            return EmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'سبد خرید شما خالی است',
              message: 'محصولات شونیز را ببینید و به سبد اضافه کنید.',
              action: 'رفتن به فروشگاه',
              onAction: () => shellTab.value = 0,
            );
          }
          return RefreshIndicator(
            onRefresh: cart.refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              children: [
                if (data.warning.isNotEmpty) _Notice(data.warning),
                for (final line in data.lines) _LineTile(line),
                const GiftCardEditor(),
                const SizedBox(height: 6),
                _CouponBox(data),
                const SizedBox(height: 10),
                _Summary(data),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: cart,
        builder: (context, _) {
          final data = cart.data;
          if (data == null || data.isEmpty) return const SizedBox.shrink();
          return Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, -2))],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _checkout(context),
                      child: const Text('ادامه فرایند خرید'),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('جمع سبد خرید', style: TextStyle(fontSize: 11.5, color: Brand.muted)),
                      Text(toman(data.total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _LineTile extends StatelessWidget {
  const _LineTile(this.line);

  final CartLine line;

  @override
  Widget build(BuildContext context) {
    final busy = cart.busy.contains(line.variantId);
    final product = catalog.byId(line.productId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: product == null ? null : () => push(context, ProductScreen(product: product)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 84, height: 84, child: NetImage(line.imageUrl, radius: 12)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(line.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, height: 1.6, fontSize: 13.5)),
                      for (final a in line.attributes)
                        Text(a, style: const TextStyle(color: Brand.muted, fontSize: 11.5)),
                      if (line.notice.isNotEmpty)
                        Text(line.notice, style: const TextStyle(color: Brand.red, fontSize: 11.5)),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          QtyStepper(
                            qty: line.quantity,
                            max: line.stock > 0 ? line.stock : null,
                            busy: busy,
                            compact: true,
                            onChanged: (n) async {
                              try {
                                await cart.setQty(line.variantId, n);
                              } catch (e) {
                                if (context.mounted) toast(context, errorText(e), error: true);
                              }
                            },
                          ),
                          const Spacer(),
                          PriceView(
                            price: line.unitPrice * line.quantity,
                            finalPrice: line.lineTotal,
                            discountPercent: line.discountPercent,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CouponBox extends StatefulWidget {
  const _CouponBox(this.data);

  final CartData data;

  @override
  State<_CouponBox> createState() => _CouponBoxState();
}

class _CouponBoxState extends State<_CouponBox> {
  final _ctrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() => _busy = true);
    try {
      await f();
      _ctrl.clear();
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final coupon = widget.data.coupon;
    final hint = widget.data.couponHint;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (coupon != null && coupon.isNotEmpty)
              Row(
                children: [
                  const Icon(Icons.local_offer_rounded, color: Brand.success),
                  const SizedBox(width: 8),
                  Expanded(child: Text('کد تخفیف «$coupon» اعمال شد', style: const TextStyle(fontWeight: FontWeight.w600))),
                  TextButton(
                    onPressed: _busy ? null : () => _run(cart.removeCoupon),
                    child: const Text('حذف'),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        hintText: 'کد تخفیف',
                        isDense: true,
                        prefixIcon: Icon(Icons.local_offer_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () {
                            if (_ctrl.text.trim().isEmpty) return;
                            _run(() => cart.applyCoupon(_ctrl.text));
                          },
                    child: _busy
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('اعمال'),
                  ),
                ],
              ),
            if (hint != null && asInt(hint['remaining']) > 0) ...[
              const SizedBox(height: 8),
              Text(
                'با ${toman(asInt(hint['remaining']))} خرید بیشتر می‌توانید از کد «${asStr(hint['code'])}» استفاده کنید.',
                style: const TextStyle(fontSize: 12.5, color: Brand.red),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.data);

  final CartData data;

  @override
  Widget build(BuildContext context) {
    final totalDiscount = data.discount + data.couponDiscount + data.ladderDiscount;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _row('قیمت کالاها (${fa(data.totalQuantity)})', toman(data.totalBeforeDiscount)),
            if (data.discount > 0) _row('تخفیف کالاها', '− ${toman(data.discount)}', color: Brand.red),
            if (data.couponDiscount > 0) _row('کد تخفیف', '− ${toman(data.couponDiscount)}', color: Brand.red),
            if (data.ladderDiscount > 0) _row('تخفیف پلکانی', '− ${toman(data.ladderDiscount)}', color: Brand.red),
            const Divider(height: 24),
            _row('جمع سبد خرید', toman(data.total), bold: true),
            if (totalDiscount > 0) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Brand.success.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'سود شما از این خرید: ${toman(totalDiscount)}',
                  style: const TextStyle(color: Brand.success, fontWeight: FontWeight.w700),
                ),
              ),
            ],
            const SizedBox(height: 8),
            const Text(
              'هزینه ارسال در مرحله بعد بر اساس آدرس محاسبه می‌شود.',
              style: TextStyle(fontSize: 11.5, color: Brand.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value, {Color? color, bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(label, style: TextStyle(color: bold ? Brand.ink : Colors.black54, fontWeight: bold ? FontWeight.w800 : null))),
            Text(value, style: TextStyle(color: color, fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
          ],
        ),
      );
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4DB),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: Color(0xFF9A6B00)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(color: Color(0xFF6B4A00), height: 1.6))),
        ],
      ),
    );
  }
}
