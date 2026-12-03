import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/storage.dart';
import '../../data/models.dart';
import '../../data/stores.dart';
import '../widgets/common.dart';

Color statusColor(String status) => switch (status) {
      'delivered' => Brand.success,
      'shipped' => const Color(0xFF2D6CDF),
      'processing' || 'packaged' => const Color(0xFFE8A23A),
      'cancelled' || 'refunded' => Brand.muted,
      _ => Brand.red,
    };

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<Order>? _orders;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cached = await LocalStore.get('user:orders');
    if (cached is List && _orders == null && mounted) {
      setState(() => _orders = asMapList(cached).map(Order.new).toList());
    }
    try {
      final data = asMap(await Api.I.get('orders/', query: {'page_size': 50, 'ordering': '-created_at'}));
      final list = asMapList(data['results']);
      await LocalStore.put('user:orders', list);
      if (mounted) setState(() => _orders = list.map(Order.new).toList());
    } catch (e) {
      if (mounted && _orders == null) setState(() => _error = errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = _orders;
    return Scaffold(
      appBar: AppBar(title: const Text('سفارش‌های من')),
      body: orders == null
          ? (_error == null
              ? const Center(child: CircularProgressIndicator())
              : EmptyState(icon: Icons.error_outline, title: 'خطا', message: _error, action: 'تلاش مجدد', onAction: _load))
          : orders.isEmpty
              ? EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'هنوز سفارشی ثبت نکرده‌اید',
                  action: 'شروع خرید',
                  onAction: () {
                    shellTab.value = 0;
                    Navigator.of(context).popUntil((r) => r.isFirst);
                  },
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: orders.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final o = orders[i];
                      return Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => push(context, OrderDetailScreen(orderId: o.id)),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text('سفارش ${fa(o.displayCode)}',
                                          style: const TextStyle(fontWeight: FontWeight.w800)),
                                    ),
                                    _StatusPill(o),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    const Icon(Icons.event_outlined, size: 16, color: Brand.muted),
                                    const SizedBox(width: 4),
                                    Text(fa(o.createdJalali.isNotEmpty ? o.createdJalali : o.createdAt.split('T').first),
                                        style: const TextStyle(color: Brand.muted, fontSize: 12.5)),
                                    const Spacer(),
                                    Text(toman(o.total), style: const TextStyle(fontWeight: FontWeight.w700)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill(this.o);

  final Order o;

  @override
  Widget build(BuildContext context) {
    final c = statusColor(o.status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
      child: Text(o.statusLabel, style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final int orderId;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Order? _order;
  String? _error;
  bool _repeating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final key = 'user:order:${widget.orderId}';
    final cached = await LocalStore.get(key);
    if (cached is Map && mounted) setState(() => _order = Order(asMap(cached)));
    try {
      final data = asMap(await Api.I.get('orders/${widget.orderId}/'));
      await LocalStore.put(key, data);
      if (mounted) setState(() => _order = Order(data));
    } catch (e) {
      if (mounted && _order == null) setState(() => _error = errorText(e));
    }
  }

  Future<void> _repeat() async {
    setState(() => _repeating = true);
    try {
      await Api.I.post('orders/${widget.orderId}/repeat/', {});
      await cart.refresh();
      if (!mounted) return;
      toast(context, 'کالاهای این سفارش به سبد خرید اضافه شد');
      shellTab.value = 3;
      Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _repeating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    return Scaffold(
      appBar: AppBar(title: Text(o == null ? 'جزئیات سفارش' : 'سفارش ${fa(o.displayCode)}')),
      body: o == null
          ? (_error == null
              ? const Center(child: CircularProgressIndicator())
              : EmptyState(icon: Icons.error_outline, title: 'خطا', message: _error, action: 'تلاش مجدد', onAction: _load))
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(child: Text('وضعیت', style: TextStyle(color: Brand.muted))),
                            _StatusPill(o),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _Progress(o.status),
                        const SizedBox(height: 14),
                        _kv('تاریخ ثبت', fa(o.createdJalali)),
                        if (o.deliveryDateJalali.isNotEmpty) _kv('تاریخ تحویل', fa(o.deliveryDateJalali)),
                        if (o.warehouseName.isNotEmpty) _kv('انبار', o.warehouseName),
                        _kv('پرداخت', o.isPaid ? 'پرداخت شده' : 'پرداخت نشده'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                if (o.addressText.isNotEmpty)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.location_on_outlined, color: Brand.red),
                      title: Text(o.recipient.isNotEmpty ? o.recipient : 'آدرس تحویل'),
                      subtitle: Text(fa(o.addressText), style: const TextStyle(height: 1.7)),
                    ),
                  ),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('کالاها (${fa(o.items.length)})', style: const TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        for (final it in o.items)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: NetImage(catalog.byId(it.productId)?.imageUrl ?? '', radius: 8),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(it.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13, height: 1.6)),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text('${fa(it.quantity)} عدد', style: const TextStyle(color: Brand.muted, fontSize: 12)),
                                    Text(toman(it.price * it.quantity), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        const Divider(height: 24),
                        if (o.discount > 0) _kv('تخفیف', '− ${toman(o.discount)}'),
                        _kv('هزینه ارسال', o.shippingCost == 0 ? 'رایگان' : toman(o.shippingCost)),
                        _kv('مبلغ کل', toman(o.total), bold: true),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _repeating ? null : _repeat,
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('خرید دوباره همین سفارش'),
                ),
              ],
            ),
    );
  }

  Widget _kv(String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(k, style: const TextStyle(color: Colors.black54))),
            Text(v, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
          ],
        ),
      );
}

class _Progress extends StatelessWidget {
  const _Progress(this.status);

  final String status;

  static const _steps = ['processing', 'packaged', 'shipped', 'delivered'];
  static const _labels = ['پردازش', 'بسته‌بندی', 'ارسال', 'تحویل'];

  @override
  Widget build(BuildContext context) {
    if (status == 'cancelled' || status == 'refunded') return const SizedBox.shrink();
    final current = _steps.indexOf(status);
    return Row(
      children: [
        for (var i = 0; i < _steps.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: i <= current ? Brand.red : const Color(0xFFEDE7E4),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 6),
                Text(_labels[i],
                    style: TextStyle(fontSize: 11, color: i <= current ? Brand.red : Brand.muted,
                        fontWeight: i == current ? FontWeight.w700 : null)),
              ],
            ),
          ),
          if (i < _steps.length - 1) const SizedBox(width: 4),
        ],
      ],
    );
  }
}
