import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/storage.dart';
import '../../data/models.dart';
import '../../data/stores.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';

/// Search runs on the local catalog, so it works offline and is instant.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctrl = TextEditingController();
  List<Product> _results = [];
  List<String> _history = [];

  @override
  void initState() {
    super.initState();
    final h = Prefs.str('search_history');
    if (h != null && h.isNotEmpty) _history = h.split('\n');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String q) => setState(() => _results = catalog.search(q));

  Future<void> _remember(String q) async {
    q = q.trim();
    if (q.isEmpty) return;
    _history = [q, ..._history.where((x) => x != q)].take(8).toList();
    await Prefs.setStr('search_history', _history.join('\n'));
  }

  @override
  Widget build(BuildContext context) {
    final q = _ctrl.text.trim();
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: TextField(
            controller: _ctrl,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: _onChanged,
            onSubmitted: _remember,
            decoration: InputDecoration(
              hintText: 'نام محصول، برند یا دسته…',
              isDense: true,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: q.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _ctrl.clear();
                        _onChanged('');
                      },
                    ),
            ),
          ),
        ),
      ),
      body: q.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_history.isNotEmpty) ...[
                  const Text('جستجوهای اخیر', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final h in _history)
                        ActionChip(
                          avatar: const Icon(Icons.history, size: 18),
                          label: Text(h),
                          onPressed: () {
                            _ctrl.text = h;
                            _onChanged(h);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
                const Text('دسته‌های پرطرفدار', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in catalog.productCategoryNames.take(10))
                      ActionChip(
                        label: Text(c),
                        onPressed: () {
                          _ctrl.text = c;
                          _onChanged(c);
                        },
                      ),
                  ],
                ),
              ],
            )
          : _results.isEmpty
              ? EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'نتیجه‌ای برای «$q» پیدا نشد',
                  message: 'املای کلمه را بررسی کنید یا عبارت کوتاه‌تری بنویسید.',
                )
              : CustomScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                        child: Text(
                          '${fa(_results.length)} محصول',
                          style: const TextStyle(color: Brand.muted),
                        ),
                      ),
                    ),
                    ProductGrid(_results),
                  ],
                ),
    );
  }
}
