import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/storage.dart';
import '../../data/models.dart';
import '../../data/stores.dart';
import '../../services/notifications.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import 'city_picker_screen.dart';
import 'inbox_screen.dart';
import 'product_list_screen.dart';
import 'search_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListenableBuilder(
        listenable: catalog,
        builder: (context, _) {
          final products = catalog.products;
          return RefreshIndicator(
            onRefresh: () => catalog.sync(force: true),
            child: CustomScrollView(
              slivers: [
                _HomeAppBar(),
                if (catalog.offline && products.isNotEmpty)
                  SliverToBoxAdapter(child: OfflineBanner(onRetry: () => catalog.sync(force: true))),
                if (products.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: catalog.loading
                        ? const Center(child: CircularProgressIndicator())
                        : EmptyState(
                            icon: Icons.wifi_off_rounded,
                            title: 'محصولات بارگذاری نشد',
                            message: catalog.error ?? 'اتصال اینترنت را بررسی کنید.',
                            action: 'تلاش مجدد',
                            onAction: () => catalog.sync(force: true),
                          ),
                  )
                else ...[
                  if (catalog.slides.isNotEmpty) SliverToBoxAdapter(child: _Slider(catalog.slides)),
                  SliverToBoxAdapter(child: _CategoryChips()),
                  const SliverToBoxAdapter(child: _GameBanner()),
                  ..._section(context, 'تخفیف‌های ویژه', Icons.local_fire_department_rounded, catalog.discounted),
                  ..._section(context, 'پرفروش‌ترین‌ها', Icons.trending_up_rounded, catalog.bestsellers),
                  ..._section(context, 'محصولات جدید', Icons.fiber_new_rounded, catalog.newest),
                  const SliverToBoxAdapter(child: SectionHeader('همه محصولات', icon: Icons.apps_rounded)),
                  ProductGrid(_sortedAll(products)),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  List<Product> _sortedAll(List<Product> list) {
    final l = List<Product>.from(list);
    l.sort((a, b) {
      if (a.inStock != b.inStock) return a.inStock ? -1 : 1;
      return 0;
    });
    return l;
  }

  List<Widget> _section(BuildContext context, String title, IconData icon, List<Product> items) {
    if (items.isEmpty) return const [];
    return [
      SliverToBoxAdapter(
        child: SectionHeader(
          title,
          icon: icon,
          onMore: items.length > 4 ? () => push(context, ProductListScreen(title: title, products: items)) : null,
        ),
      ),
      SliverToBoxAdapter(child: ProductStrip(items.take(12).toList())),
    ];
  }
}

class _HomeAppBar extends StatelessWidget {
  // ignore: prefer_const_constructors_in_immutables
  _HomeAppBar();

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      pinned: true,
      floating: true,
      toolbarHeight: 60,
      titleSpacing: 16,
      title: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Image.asset('assets/images/mark.png', width: 34, height: 34),
          ),
          const SizedBox(width: 10),
          const Text(AppConfig.appName, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19, color: Brand.red)),
        ],
      ),
      actions: [
        ValueListenableBuilder(
          valueListenable: Notifications.inbox,
          builder: (context, _, __) => IconButton(
            tooltip: 'اعلان‌ها',
            onPressed: () => push(context, const InboxScreen()),
            icon: Badge(
              isLabelVisible: Notifications.unread > 0,
              smallSize: 9,
              child: const Icon(Icons.notifications_none_rounded),
            ),
          ),
        ),
        const SizedBox(width: 6),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(104),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Column(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => push(context, const SearchScreen()),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F0EE),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.search_rounded, color: Brand.muted),
                      SizedBox(width: 8),
                      Text('جستجو در محصولات شونیز…', style: TextStyle(color: Brand.muted)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: () => push(context, const CityPickerScreen()),
                child: Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 18, color: Brand.red),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        Prefs.city != null
                            ? 'ارسال به ${Prefs.city} (انبار ${Prefs.warehouseName ?? ''})'
                            : 'شهر خود را برای قیمت و موجودی دقیق انتخاب کنید',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, color: Brand.ink),
                      ),
                    ),
                    const Icon(Icons.expand_more_rounded, size: 18),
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

class _Slider extends StatefulWidget {
  const _Slider(this.slides);

  final List<Slide> slides;

  @override
  State<_Slider> createState() => _SliderState();
}

class _SliderState extends State<_Slider> {
  final _controller = PageController(viewportFraction: 0.92);
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    if (widget.slides.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 5), (_) {
        if (!_controller.hasClients) return;
        final next = (_page + 1) % widget.slides.length;
        _controller.animateToPage(next, duration: const Duration(milliseconds: 450), curve: Curves.easeOut);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _open(Slide s) {
    final url = s.linkUrl;
    if (url.contains('discount')) {
      push(context, ProductListScreen(title: 'تخفیف‌های ویژه', products: catalog.discounted));
    } else if (url.startsWith('http')) {
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 12),
        AspectRatio(
          aspectRatio: 2.1,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.slides.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) {
              final s = widget.slides[i];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: GestureDetector(
                  onTap: () => _open(s),
                  child: NetImage(s.imageUrl, fit: BoxFit.cover, radius: 18),
                ),
              );
            },
          ),
        ),
        if (widget.slides.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < widget.slides.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _page ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _page ? Brand.red : Colors.black12,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CategoryChips extends StatelessWidget {
  // ignore: prefer_const_constructors_in_immutables
  _CategoryChips();

  static const _icons = [
    Icons.cookie_outlined,
    Icons.icecream_outlined,
    Icons.cake_outlined,
    Icons.bakery_dining_outlined,
    Icons.emoji_food_beverage_outlined,
    Icons.card_giftcard_outlined,
    Icons.local_cafe_outlined,
    Icons.breakfast_dining_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    final cats = catalog.rootCategories;
    if (cats.isEmpty) return const SizedBox(height: 8);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: SizedBox(
        height: 98,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          itemCount: cats.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, i) {
            final c = cats[i];
            return InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => push(context, ProductListScreen(title: c.name, products: catalog.productsIn(c))),
              child: SizedBox(
                width: 76,
                child: Column(
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        color: Brand.red.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(_icons[i % _icons.length], color: Brand.red, size: 28),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _GameBanner extends StatelessWidget {
  const _GameBanner();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => shellTab.value = 2,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(colors: [Brand.red, Color(0xFFD6455A)]),
          ),
          child: Row(
            children: [
              const Icon(Icons.sports_esports_rounded, color: Colors.white, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'برج شکلات: بازی جدید!',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'بازی‌های شونیز حتی بدون اینترنت هم اجرا می‌شوند',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                child: Text('${fa(4)} بازی', style: const TextStyle(color: Brand.red, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
