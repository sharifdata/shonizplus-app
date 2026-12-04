import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/stores.dart';
import '../../play/gift.dart';
import '../widgets/common.dart';
import 'address_form_screen.dart';
import 'orders_screen.dart';

/// Step 1: address + delivery day/time (stored server-side in the session).
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  Map<String, dynamic>? _ctx;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  int? _addressId;
  String? _date;
  int? _sliceId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({int? addressId}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ctx = asMap(await Api.I.get('checkout/', query: {if (addressId != null) 'address_id': addressId}));
      final addresses = asMapList(ctx['addresses']).map(Address.new).toList();
      final selected = ctx['selected_address'] is Map ? asInt(asMap(ctx['selected_address'])['id']) : null;
      setState(() {
        _ctx = ctx;
        _addressId = addressId ??
            selected ??
            (addresses.where((a) => a.isDefault).isNotEmpty
                ? addresses.firstWhere((a) => a.isDefault).id
                : (addresses.isNotEmpty ? addresses.first.id : null));
        final days = _days;
        if (_date == null || !days.any((d) => asStr(d['date']) == _date)) {
          _date = days.isNotEmpty ? asStr(days.first['date']) : null;
          _sliceId = null;
        }
        _autoPickSlice();
      });
    } catch (e) {
      setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Address> get _addresses => asMapList(_ctx?['addresses']).map(Address.new).toList();

  List<Map<String, dynamic>> get _days => asMapList(_ctx?['days_with_slices'])
      .where((d) => _slicesOf(d).any(_orderable))
      .toList();

  List<Map<String, dynamic>> _slicesOf(Map<String, dynamic> day) => asMapList(day['time_slices']);

  bool _orderable(Map<String, dynamic> s) =>
      s.containsKey('is_orderable') ? asBool(s['is_orderable']) : asBool(s['is_available']);

  Map<String, dynamic>? get _selectedDay {
    for (final d in _days) {
      if (asStr(d['date']) == _date) return d;
    }
    return null;
  }

  void _autoPickSlice() {
    final day = _selectedDay;
    if (day == null) return;
    final slices = _slicesOf(day).where(_orderable).toList();
    if (_sliceId == null || !slices.any((s) => asInt(s['id']) == _sliceId)) {
      _sliceId = slices.isNotEmpty ? asInt(slices.first['id']) : null;
    }
  }

  Future<void> _addAddress() async {
    final created = await push<Address>(context, const AddressFormScreen());
    if (created != null) await _load(addressId: created.id);
  }

  Future<void> _continue() async {
    if (_addressId == null) {
      toast(context, 'لطفاً آدرس تحویل را انتخاب کنید', error: true);
      return;
    }
    if (_date == null || _sliceId == null) {
      toast(context, 'لطفاً روز و بازه زمانی تحویل را انتخاب کنید', error: true);
      return;
    }
    final options = asMapList(_ctx?['delivery_options']);
    final option = options.isNotEmpty ? asStr(options.first['code']) : 'shoniz_custom_delivery';
    setState(() => _saving = true);
    try {
      await Api.I.post('checkout/shipping/', {
        'address_id': _addressId,
        'delivery_option': option,
        'delivery_date': _date,
        'delivery_time_slice_id': _sliceId,
      });
      if (!mounted) return;
      await push(context, const PaymentScreen());
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('آدرس و زمان ارسال')),
      body: _loading && _ctx == null
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _ctx == null
              ? EmptyState(
                  icon: Icons.error_outline_rounded,
                  title: 'امکان ادامه خرید نیست',
                  message: _error,
                  action: 'تلاش مجدد',
                  onAction: _load,
                )
              : _body(),
      bottomNavigationBar: _ctx == null
          ? null
          : _BottomAction(
              label: 'ادامه و انتخاب روش پرداخت',
              busy: _saving,
              amountLabel: 'مبلغ قابل پرداخت',
              amount: asInt(_ctx!['payable_total']),
              onPressed: _continue,
            ),
    );
  }

  Widget _body() {
    final ctx = _ctx!;
    final addresses = _addresses;
    final days = _days;
    final day = _selectedDay;
    final warehouse = asMap(ctx['warehouse']);
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          children: [
            _Section(
              title: 'آدرس تحویل',
              trailing: TextButton.icon(
                onPressed: _addAddress,
                icon: const Icon(Icons.add_location_alt_outlined, size: 20),
                label: const Text('آدرس جدید'),
              ),
              child: addresses.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('هنوز آدرسی ثبت نکرده‌اید. یک آدرس جدید اضافه کنید.', style: TextStyle(color: Brand.muted)),
                    )
                  : Column(
                      children: [
                        for (final a in addresses)
                          _AddressOption(
                            address: a,
                            selected: a.id == _addressId,
                            onTap: () {
                              if (a.id != _addressId) _load(addressId: a.id);
                            },
                          ),
                      ],
                    ),
            ),
            if (warehouse.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
                child: Text('ارسال از انبار ${asStr(warehouse['name'])}',
                    style: const TextStyle(color: Brand.muted, fontSize: 12.5)),
              ),
            _Section(
              title: 'زمان تحویل',
              child: days.isEmpty
                  ? const Text(
                      'برای این آدرس فعلاً زمان تحویل آزادی وجود ندارد. آدرس دیگری انتخاب کنید یا بعداً دوباره تلاش کنید.',
                      style: TextStyle(color: Brand.muted, height: 1.7),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 74,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: days.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (context, i) {
                              final d = days[i];
                              final selected = asStr(d['date']) == _date;
                              return InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => setState(() {
                                  _date = asStr(d['date']);
                                  _sliceId = null;
                                  _autoPickSlice();
                                }),
                                child: Container(
                                  width: 86,
                                  decoration: BoxDecoration(
                                    color: selected ? Brand.red : Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: selected ? Brand.red : const Color(0xFFE3DCD9)),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(asStr(d['day_name']),
                                          style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: selected ? Colors.white : Brand.ink)),
                                      const SizedBox(height: 2),
                                      Text(fa(_shortJalali(asStr(d['jalali_date']))),
                                          style: TextStyle(fontSize: 12, color: selected ? Colors.white70 : Brand.muted)),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (day != null)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final s in _slicesOf(day))
                                ChoiceChip(
                                  label: Text(fa(asStr(s['time_range']).isNotEmpty
                                      ? asStr(s['time_range'])
                                      : '${asStr(s['start_hour'])} تا ${asStr(s['end_hour'])}')),
                                  selected: asInt(s['id']) == _sliceId,
                                  onSelected: _orderable(s) ? (_) => setState(() => _sliceId = asInt(s['id'])) : null,
                                ),
                            ],
                          ),
                      ],
                    ),
            ),
            _Section(
              title: 'خلاصه سفارش',
              child: Column(
                children: [
                  _kv('مبلغ سبد خرید', toman(asInt(ctx['cart_total']))),
                  _kv('هزینه ارسال', asInt(ctx['shipping_cost']) == 0 ? 'رایگان' : toman(asInt(ctx['shipping_cost']))),
                  const Divider(height: 20),
                  _kv('مبلغ قابل پرداخت', toman(asInt(ctx['payable_total'])), bold: true),
                ],
              ),
            ),
          ],
        ),
        if (_loading) const LinearProgressIndicator(minHeight: 2),
      ],
    );
  }

  String _shortJalali(String j) {
    final parts = j.split('/');
    return parts.length == 3 ? '${parts[2]}/${parts[1]}' : j;
  }
}

/// Step 2: payment method, wallet, notes -> order + gateway.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  Map<String, dynamic>? _ctx;
  String? _error;
  String? _gateway;
  bool _useWallet = false;
  bool _paying = false;
  final _notes = TextEditingController();
  final _nationalCode = TextEditingController();

  @override
  void initState() {
    super.initState();
    _nationalCode.text = asStr(auth.user['national_code']);
    _load();
  }

  @override
  void dispose() {
    _notes.dispose();
    _nationalCode.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final ctx = asMap(await Api.I.get('checkout/payment/'));
      setState(() {
        _ctx = ctx;
        _error = null;
        final gws = _gateways;
        _gateway ??= gws.isNotEmpty ? asStr(gws.first['code']) : null;
      });
    } catch (e) {
      setState(() => _error = errorText(e));
    }
  }

  Set<String> get _hidden =>
      asMapList(_ctx?['hidden_payment_gateways']).map((g) => asStr(g['code'])).toSet();

  List<Map<String, dynamic>> get _gateways =>
      asMapList(_ctx?['payment_gateways']).where((g) => !_hidden.contains(asStr(g['code']))).toList();

  Future<void> _pay() async {
    final ctx = _ctx;
    if (ctx == null) return;
    final payable = asInt(ctx['payable_total']);
    final walletCovers = _useWallet && asInt(ctx['wallet_balance']) >= payable;
    if (_gateway == null && !walletCovers) {
      toast(context, 'روش پرداخت را انتخاب کنید', error: true);
      return;
    }
    setState(() => _paying = true);
    try {
      final res = asMap(await Api.I.post('checkout/pay/', {
        if (_gateway != null) 'payment_gateway': _gateway,
        'use_wallet': _useWallet,
        'order_notes': Gift.I.orderNotes(_notes.text.trim()),
        if (en(_nationalCode.text).trim().isNotEmpty) 'national_code': en(_nationalCode.text).trim(),
      }));
      final orderId = asInt(res['order_id']);
      await Gift.I.orderPlaced(orderId);
      final url = res['gateway_redirect_url']?.toString();
      unawaited(cart.refresh());
      if (!mounted) return;
      if (url != null && url.isNotEmpty) {
        final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
        if (!ok && mounted) toast(context, 'مرورگر باز نشد. از بخش سفارش‌ها پرداخت را پیگیری کنید.', error: true);
      }
      if (!mounted) return;
      await Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => PaymentResultScreen(
            orderId: orderId,
            waitingForGateway: url != null && url.isNotEmpty,
            offlineOrder: asBool(res['offline_order']),
          ),
        ),
        (r) => r.isFirst,
      );
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctx = _ctx;
    return Scaffold(
      appBar: AppBar(title: const Text('پرداخت')),
      body: ctx == null
          ? (_error == null
              ? const Center(child: CircularProgressIndicator())
              : EmptyState(icon: Icons.error_outline_rounded, title: 'خطا', message: _error, action: 'تلاش مجدد', onAction: _load))
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              children: [
                if (!asBool(ctx['allow_payment']))
                  const _Warn('پرداخت آنلاین در حال حاضر غیرفعال است؛ سفارش شما ثبت و برای هماهنگی با شما تماس گرفته می‌شود.'),
                _Section(
                  title: 'تحویل',
                  child: Text(
                    _deliveryText(asMap(ctx['delivery'])),
                    style: const TextStyle(height: 1.8),
                  ),
                ),
                _Section(
                  title: 'روش پرداخت',
                  child: Column(
                    children: [
                      for (final g in _gateways)
                        _RadioTile(
                          title: asStr(g['label']).isNotEmpty ? asStr(g['label']) : asStr(g['code']),
                          icon: Icons.credit_card_rounded,
                          selected: _gateway == asStr(g['code']),
                          onTap: () => setState(() => _gateway = asStr(g['code'])),
                        ),
                      for (final h in asMapList(ctx['hidden_payment_gateways']))
                        if (asStr(h['message']).isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(asStr(h['message']), style: const TextStyle(fontSize: 12, color: Brand.muted)),
                          ),
                    ],
                  ),
                ),
                if (asInt(ctx['wallet_balance']) > 0)
                  _Section(
                    title: 'کیف پول',
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _useWallet,
                      onChanged: (v) => setState(() => _useWallet = v),
                      title: Text('استفاده از موجودی (${toman(asInt(ctx['wallet_balance']))})'),
                      subtitle: _useWallet
                          ? Text('${toman(asInt(ctx['wallet_use_amount']))} از کیف پول کسر می‌شود')
                          : null,
                    ),
                  ),
                _Section(
                  title: 'توضیحات (اختیاری)',
                  child: Column(
                    children: [
                      TextField(
                        controller: _notes,
                        maxLines: 3,
                        decoration: const InputDecoration(hintText: 'مثلاً: قبل از ارسال تماس بگیرید'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _nationalCode,
                        keyboardType: TextInputType.number,
                        textDirection: TextDirection.ltr,
                        maxLength: 10,
                        decoration: const InputDecoration(
                          labelText: 'کد ملی (برای برخی روش‌های پرداخت لازم است)',
                          counterText: '',
                        ),
                      ),
                    ],
                  ),
                ),
                _Section(
                  title: 'مبلغ',
                  child: Column(
                    children: [
                      _kv('مبلغ سبد خرید', toman(asInt(ctx['cart_total']))),
                      _kv('هزینه ارسال', asInt(ctx['shipping_cost']) == 0 ? 'رایگان' : toman(asInt(ctx['shipping_cost']))),
                      if (_useWallet) _kv('پرداخت از کیف پول', '− ${toman(asInt(ctx['wallet_use_amount']))}'),
                      const Divider(height: 20),
                      _kv('مبلغ قابل پرداخت', toman(_due(ctx)), bold: true),
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar: ctx == null
          ? null
          : _BottomAction(
              label: 'پرداخت و ثبت سفارش',
              busy: _paying,
              amountLabel: 'مبلغ قابل پرداخت',
              amount: _due(ctx),
              onPressed: _pay,
            ),
    );
  }

  int _due(Map<String, dynamic> ctx) =>
      _useWallet ? asInt(ctx['wallet_remaining_due']) : asInt(ctx['payable_total']);

  String _deliveryText(Map<String, dynamic> d) {
    final summary = d['delivery_summary'];
    final parts = <String>[];
    if (summary is String && summary.isNotEmpty) parts.add(summary);
    if (summary is Map) {
      for (final v in summary.values) {
        if (v is String && v.isNotEmpty) parts.add(v);
      }
    }
    final addr = asMap(d['address']);
    if (addr.isNotEmpty) parts.add(Address(addr).full);
    return fa(parts.isEmpty ? 'ارسال شونیز' : parts.join('\n'));
  }
}

/// Step 3: result. After the bank page the user comes back to the app; the
/// order status is re-checked automatically on resume.
class PaymentResultScreen extends StatefulWidget {
  const PaymentResultScreen({
    super.key,
    required this.orderId,
    this.waitingForGateway = false,
    this.offlineOrder = false,
  });

  final int orderId;
  final bool waitingForGateway;
  final bool offlineOrder;

  @override
  State<PaymentResultScreen> createState() => _PaymentResultScreenState();
}

class _PaymentResultScreenState extends State<PaymentResultScreen> with WidgetsBindingObserver {
  Map<String, dynamic>? _result;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      final r = asMap(await Api.I.get('checkout/result/${widget.orderId}/'));
      if (mounted) setState(() => _result = r);
      if (asBool(r['is_paid']) || widget.offlineOrder) unawaited(Gift.rewardOrder(widget.orderId));
      unawaited(cart.refresh());
    } catch (_) {
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _repay() async {
    try {
      final res = asMap(await Api.I.post('checkout/pay/', {'repay_order_id': widget.orderId}));
      final url = res['gateway_redirect_url']?.toString();
      if (url != null && url.isNotEmpty) {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      } else {
        await _check();
      }
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final paid = r != null && asBool(r['is_paid']);
    final code = r == null ? '' : asStr(r['code']);
    final pending = !paid && !widget.offlineOrder;
    return Scaffold(
      appBar: AppBar(title: const Text('نتیجه سفارش'), automaticallyImplyLeading: false),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (paid || widget.offlineOrder ? Brand.success : const Color(0xFFE8A23A)).withValues(alpha: 0.12),
                ),
                child: Icon(
                  paid || widget.offlineOrder ? Icons.check_circle_rounded : Icons.hourglass_top_rounded,
                  size: 64,
                  color: paid || widget.offlineOrder ? Brand.success : const Color(0xFFE8A23A),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                paid
                    ? 'پرداخت موفق بود 🎉'
                    : widget.offlineOrder
                        ? 'سفارش شما ثبت شد'
                        : 'در انتظار تکمیل پرداخت',
                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Text(
                paid
                    ? 'سفارش شما ثبت شد و به‌زودی آماده ارسال می‌شود.'
                    : widget.offlineOrder
                        ? 'همکاران ما برای هماهنگی با شما تماس می‌گیرند.'
                        : 'پس از پرداخت در صفحه بانک، به اپ برگردید تا وضعیت به‌روز شود.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Brand.muted, height: 1.8),
              ),
              if (code.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('کد سفارش: ${fa(code)}', style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
              if (r != null) ...[
                const SizedBox(height: 6),
                Text('مبلغ: ${toman(asInt(r['total_amount']))}', style: const TextStyle(color: Brand.muted)),
              ],
              const SizedBox(height: 28),
              if (pending) ...[
                FilledButton.icon(
                  onPressed: _checking ? null : _check,
                  icon: _checking
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.refresh_rounded),
                  label: const Text('بررسی وضعیت پرداخت'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: _repay, child: const Text('پرداخت مجدد')),
                const SizedBox(height: 10),
              ],
              OutlinedButton(
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: widget.orderId)),
                ),
                child: const Text('مشاهده جزئیات سفارش'),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () {
                  shellTab.value = 0;
                  Navigator.of(context).popUntil((r) => r.isFirst);
                },
                child: const Text('بازگشت به فروشگاه'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- widgets

Widget _kv(String k, String v, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(k, style: TextStyle(color: bold ? Brand.ink : Colors.black54, fontWeight: bold ? FontWeight.w800 : null))),
          Text(v, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
        ],
      ),
    );

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                  if (trailing != null) trailing!,
                ],
              ),
              const SizedBox(height: 8),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _AddressOption extends StatelessWidget {
  const _AddressOption({required this.address, required this.selected, required this.onTap});

  final Address address;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? Brand.red : const Color(0xFFE3DCD9), width: selected ? 1.6 : 1),
            color: selected ? Brand.red.withValues(alpha: 0.04) : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: selected ? Brand.red : Brand.muted, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(address.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(fa(address.full), style: const TextStyle(fontSize: 12.5, color: Colors.black54, height: 1.6)),
                    if (address.recipient.isNotEmpty || address.phone.isNotEmpty)
                      Text(fa('${address.recipient} ${address.phone}'.trim()),
                          style: const TextStyle(fontSize: 12, color: Brand.muted)),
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

class _RadioTile extends StatelessWidget {
  const _RadioTile({required this.title, required this.icon, required this.selected, required this.onTap});

  final String title;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? Brand.red : const Color(0xFFE3DCD9), width: selected ? 1.6 : 1),
          ),
          child: Row(
            children: [
              Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: selected ? Brand.red : Brand.muted, size: 22),
              const SizedBox(width: 10),
              Icon(icon, color: Brand.muted, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600))),
            ],
          ),
        ),
      ),
    );
  }
}

class _Warn extends StatelessWidget {
  const _Warn(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFFFF4DB), borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: const TextStyle(color: Color(0xFF6B4A00), height: 1.7)),
      );
}

class _BottomAction extends StatelessWidget {
  const _BottomAction({
    required this.label,
    required this.busy,
    required this.amountLabel,
    required this.amount,
    required this.onPressed,
  });

  final String label;
  final bool busy;
  final String amountLabel;
  final int amount;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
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
                onPressed: busy ? null : onPressed,
                child: busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                    : Text(label),
              ),
            ),
            const SizedBox(width: 14),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(amountLabel, style: const TextStyle(fontSize: 11.5, color: Brand.muted)),
                Text(toman(amount), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
