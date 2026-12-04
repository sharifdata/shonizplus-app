import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/storage.dart';
import '../../data/models.dart';
import '../../data/stores.dart';
import '../../services/notifications.dart';
import '../../games/choco_tower.dart';
import '../../games/game_stats.dart';
import '../../games/quick_tap.dart';
import '../../games/snack_catch.dart';
import '../../play/gift.dart';
import '../../play/play_api.dart';
import '../../play/share.dart';
import '../widgets/common.dart';
import '../widgets/fun.dart';
import '../widgets/player_card.dart';
import '../widgets/product_card.dart';
import 'city_picker_screen.dart';
import 'inbox_screen.dart';
import 'leaderboard_screen.dart';
import 'player_screen.dart';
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
                  const SliverToBoxAdapter(
                    child: Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 0), child: PlayerCard()),
                  ),
                  const SliverToBoxAdapter(
                    child: _FunHeader('🎯 مأموریت‌های امروز', more: 'همه', target: _Target.player),
                  ),
                  const SliverToBoxAdapter(child: MissionsStrip()),
                  const SliverToBoxAdapter(child: _FunHeader('🎮 بازی کن، سکه ببر', more: 'همه بازی‌ها', target: _Target.games)),
                  const SliverToBoxAdapter(child: _GamesCarousel()),
                  const SliverToBoxAdapter(child: _GiftBanner()),
                  if (catalog.slides.isNotEmpty) SliverToBoxAdapter(child: _Slider(catalog.slides)),
                  SliverToBoxAdapter(child: _CategoryChips()),
                  const SliverToBoxAdapter(child: _ChampionTeaser()),
                  ..._section(context, '🔥 تخفیف‌های داغ', null, catalog.discounted),
                  ..._section(context, '⭐ محبوب‌ترین‌ها', null, catalog.bestsellers),
                  ..._section(context, '✨ تازه رسیده‌ها', null, catalog.newest),
                  const SliverToBoxAdapter(child: _InviteBanner()),
                  const SliverToBoxAdapter(child: SectionHeader('همه خوراکی‌ها', icon: Icons.apps_rounded)),
                  ProductGrid(_sortedAll(products)),
                  const SliverToBoxAdapter(child: SizedBox(height: 16)),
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

  List<Widget> _section(BuildContext context, String title, IconData? icon, List<Product> items) {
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

enum _Target { player, games }

class _FunHeader extends StatelessWidget {
  const _FunHeader(this.title, {this.more, this.target});

  final String title;
  final String? more;
  final _Target? target;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 8, 10),
      child: Row(
        children: [
          Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
          if (more != null)
            TextButton(
              onPressed: () {
                if (target == _Target.games) {
                  shellTab.value = 2;
                } else {
                  push(context, const PlayerScreen());
                }
              },
              child: Row(mainAxisSize: MainAxisSize.min, children: [Text(more!), const Icon(Icons.chevron_left, size: 20)]),
            ),
        ],
      ),
    );
  }
}

class _GamesCarousel extends StatelessWidget {
  const _GamesCarousel();

  @override
  Widget build(BuildContext context) {
    final games = <(String, String, List<Color>, Widget, String)>[
      ('برج شکلات', '🍫', const [Color(0xFF6B3415), Color(0xFFB0662E)], const ChocoTowerScreen(), 'choco_tower'),
      ('شکار خوراکی', '🧺', const [Color(0xFFE0314E), Color(0xFFFF7A59)], const SnackCatchScreen(), 'snack_catch'),
      ('ضربه سریع', '👆', const [Color(0xFF3A47D5), Color(0xFF00C2FF)], const QuickTapScreen(), 'quick_tap'),
    ];
    return SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: games.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final (title, emoji, colors, page, id) = games[i];
          final best = GameStats.best(id);
          return Bouncy(
            onTap: () => push(context, page),
            child: Container(
              width: 132,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: colors),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [BoxShadow(color: colors.last.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 6))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(emoji, style: const TextStyle(fontSize: 40)),
                  const Spacer(),
                  Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
                  Text(best > 0 ? 'رکورد: ${fa(best)}' : 'بازی کن!',
                      style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GiftBanner extends StatelessWidget {
  const _GiftBanner();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Bouncy(
        onTap: () async {
          await Gift.I.update(enabled: true);
          if (!context.mounted) return;
          push(context, ProductListScreen(title: '🎁 هدیه‌های شیرین', products: catalog.bestsellers.isNotEmpty ? catalog.bestsellers : catalog.products));
        },
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Fun.pink, Fun.purple]),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [BoxShadow(color: Fun.purple.withValues(alpha: 0.3), blurRadius: 18, offset: const Offset(0, 8))],
          ),
          child: const Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('یکی رو خوشحال کن! 💝',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
                    SizedBox(height: 4),
                    Text('خوراکی‌های شونیز را با کارت تبریک برای عزیزانت هدیه بفرست',
                        style: TextStyle(color: Colors.white, fontSize: 12.5, height: 1.6)),
                    SizedBox(height: 10),
                    Text('انتخاب هدیه ←', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
              SizedBox(width: 8),
              Text('🎁', style: TextStyle(fontSize: 64)),
            ],
          ),
        ),
      ),
    );
  }
}

/// This week's Choco Tower champion (from cache first, then the server).
class _ChampionTeaser extends StatefulWidget {
  const _ChampionTeaser();

  @override
  State<_ChampionTeaser> createState() => _ChampionTeaserState();
}

class _ChampionTeaserState extends State<_ChampionTeaser> {
  Leaderboard? _board;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cached = await PlayApi.cachedLeaderboard('choco_tower');
    if (mounted && cached != null) setState(() => _board = cached);
    try {
      final b = await PlayApi.leaderboard('choco_tower');
      if (mounted) setState(() => _board = b);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final b = _board;
    if (b == null || b.entries.isEmpty) return const SizedBox.shrink();
    final top = b.entries.take(3).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Bouncy(
        onTap: () => push(context, const LeaderboardScreen()),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF7B1427), Color(0xFF2A0A12)]),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('🏆 قهرمانان برج شکلات این هفته',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                  ),
                  if (b.myRank != null)
                    Text('رتبه تو: ${fa(b.myRank!)}',
                        style: const TextStyle(color: Brand.gold, fontWeight: FontWeight.w800, fontSize: 12.5)),
                ],
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < top.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Text(['🥇', '🥈', '🥉'][i], style: const TextStyle(fontSize: 20)),
                      const SizedBox(width: 8),
                      PlayerAvatar(top[i].avatar, size: 30, ring: false),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(top[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      ),
                      Text('${fa(top[i].score)} طبقه',
                          style: const TextStyle(color: Brand.gold, fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
              const Text('می‌تونی جای یکی از این‌ها رو بگیری؟ ←',
                  style: TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

class _InviteBanner extends StatelessWidget {
  const _InviteBanner();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Bouncy(
        onTap: () => shareInvite(context),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Fun.mint, width: 2),
          ),
          child: const Row(
            children: [
              Text('💌', style: TextStyle(fontSize: 36)),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('دوستانت را دعوت کن', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5)),
                    Text('آن‌ها تخفیف می‌گیرند، تو سکه و جایزه!',
                        style: TextStyle(color: Brand.muted, fontSize: 12.5)),
                  ],
                ),
              ),
              Icon(Icons.send_rounded, color: Fun.mint),
            ],
          ),
        ),
      ),
    );
  }
}
