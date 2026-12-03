import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/storage.dart';
import '../../data/models.dart';
import '../../data/stores.dart';
import '../widgets/common.dart';

/// Prices and stock depend on the warehouse that serves the customer's city.
class CityPickerScreen extends StatefulWidget {
  const CityPickerScreen({super.key, this.firstRun = false});

  final bool firstRun;

  @override
  State<CityPickerScreen> createState() => _CityPickerScreenState();
}

class _CityPickerScreenState extends State<CityPickerScreen> {
  final _q = TextEditingController();
  List<Warehouse> _warehouses = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _warehouses = catalog.warehouses;
    if (_warehouses.isEmpty) _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await Api.I.get('warehouses/');
      final list = data is List ? asMapList(data) : asMapList(asMap(data)['results']);
      if (mounted) setState(() => _warehouses = list.map(Warehouse.new).toList());
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<({String city, Warehouse w})> get _entries {
    final q = normalizeFa(_q.text);
    final seen = <String>{};
    final list = <({String city, Warehouse w})>[];
    for (final w in _warehouses) {
      for (final c in [w.name, ...w.cities]) {
        final key = normalizeFa(c);
        if (key.isEmpty || seen.contains('$key|${w.code}')) continue;
        seen.add('$key|${w.code}');
        if (q.isEmpty || key.contains(q)) list.add((city: c, w: w));
      }
    }
    list.sort((a, b) => a.city.compareTo(b.city));
    return list;
  }

  Future<void> _select(String city, Warehouse w) async {
    Navigator.of(context).pop();
    await catalog.setLocation(city, w);
    await cart.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    return Scaffold(
      appBar: AppBar(
        title: const Text('انتخاب شهر'),
        actions: [
          if (widget.firstRun)
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('بعداً')),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'قیمت و موجودی محصولات بر اساس انبار نزدیک به شهر شما نمایش داده می‌شود.',
                  style: TextStyle(color: Brand.muted, height: 1.7),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _q,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'نام شهر را جستجو کنید…',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ],
            ),
          ),
          if (Prefs.city != null)
            ListTile(
              leading: const Icon(Icons.my_location_rounded, color: Brand.red),
              title: Text('شهر فعلی: ${Prefs.city}'),
              subtitle: Text('انبار ${Prefs.warehouseName ?? ''}'),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null && _warehouses.isEmpty
                    ? EmptyState(icon: Icons.wifi_off_rounded, title: 'خطا', message: _error, action: 'تلاش مجدد', onAction: _load)
                    : entries.isEmpty
                        ? const EmptyState(icon: Icons.location_off_outlined, title: 'شهری پیدا نشد')
                        : ListView.separated(
                            itemCount: entries.length,
                            separatorBuilder: (_, __) => const Divider(indent: 56),
                            itemBuilder: (context, i) {
                              final e = entries[i];
                              final current = Prefs.city == e.city && Prefs.warehouseCode == e.w.code;
                              return ListTile(
                                leading: Icon(
                                  current ? Icons.check_circle_rounded : Icons.location_city_rounded,
                                  color: current ? Brand.red : Brand.muted,
                                ),
                                title: Text(e.city),
                                subtitle: Text('انبار ${e.w.name}', style: const TextStyle(fontSize: 12)),
                                onTap: () => _select(e.city, e.w),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
