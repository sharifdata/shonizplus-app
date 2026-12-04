import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/storage.dart';
import '../../core/config.dart';
import '../../data/stores.dart';
import '../../play/progress.dart';
import '../../services/notifications.dart';
import '../widgets/common.dart';
import '../widgets/fun.dart';
import 'cart_screen.dart';
import 'categories_screen.dart';
import 'city_picker_screen.dart';
import 'games_screen.dart';
import 'home_screen.dart';
import 'inbox_screen.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    shellTab.addListener(_onTab);
    Notifications.tapped.addListener(_onNotificationTap);
    WidgetsBinding.instance.addPostFrameCallback((_) => _afterFirstFrame());
    _timer = Timer.periodic(const Duration(minutes: 5), (_) => Notifications.checkOrders());
  }

  Future<void> _afterFirstFrame() async {
    unawaited(cart.refresh());
    unawaited(auth.refreshProfile());
    unawaited(Notifications.checkOrders());
    _onNotificationTap();
    if (Prefs.warehouseCode == null && !Prefs.flag('city_prompted') && mounted) {
      await Prefs.setFlag('city_prompted', true);
      if (!mounted) return;
      await push(context, const CityPickerScreen(firstRun: true));
    }
    await Notifications.requestPermission();
  }

  void _onTab() => setState(() {});

  void _onNotificationTap() {
    final payload = Notifications.tapped.value;
    if (payload == null || !mounted) return;
    Notifications.tapped.value = null;
    if (payload.startsWith('order:')) {
      final id = asInt(payload.substring(6));
      push(context, OrderDetailScreen(orderId: id));
    } else {
      push(context, const InboxScreen());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(catalog.syncIfStale());
      unawaited(cart.refresh());
      unawaited(Notifications.checkOrders());
      unawaited(Progress.I.dailyVisit());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    shellTab.removeListener(_onTab);
    Notifications.tapped.removeListener(_onNotificationTap);
    super.dispose();
  }

  static const _pages = [
    HomeScreen(),
    CategoriesScreen(),
    GamesScreen(),
    CartScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final index = shellTab.value;
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) shellTab.value = 0;
      },
      child: Scaffold(
        body: IndexedStack(index: index, children: _pages),
        bottomNavigationBar: ListenableBuilder(
          listenable: cart,
          builder: (context, _) => _FunNavBar(
            index: index,
            cartCount: cart.count,
            onTap: (i) => shellTab.value = i,
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.icon, this.activeIcon, this.label);

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// Rounded bottom bar with a raised, glowing game button in the middle.
class _FunNavBar extends StatelessWidget {
  const _FunNavBar({required this.index, required this.cartCount, required this.onTap});

  final int index;
  final int cartCount;
  final ValueChanged<int> onTap;

  static const _items = [
    _NavItem(Icons.home_outlined, Icons.home_rounded, 'خانه'),
    _NavItem(Icons.grid_view_outlined, Icons.grid_view_rounded, 'خوراکی‌ها'),
    _NavItem(Icons.sports_esports_outlined, Icons.sports_esports_rounded, 'بازی'),
    _NavItem(Icons.shopping_bag_outlined, Icons.shopping_bag_rounded, 'سبد'),
    _NavItem(Icons.person_outline_rounded, Icons.person_rounded, 'من'),
  ];

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return SizedBox(
      height: 94 + bottom,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Container(
            height: 66 + bottom,
            padding: EdgeInsets.only(bottom: bottom),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
              boxShadow: [BoxShadow(color: Brand.red.withValues(alpha: 0.10), blurRadius: 20, offset: const Offset(0, -4))],
            ),
            child: Row(
              children: [
                for (var i = 0; i < _items.length; i++)
                  Expanded(
                    child: i == 2
                        ? GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onTap(2),
                            child: Align(
                              alignment: const Alignment(0, 0.75),
                              child: Text(_items[2].label,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w900,
                                    color: index == 2 ? Brand.red : Brand.muted,
                                  )),
                            ),
                          )
                        : _tab(i),
                  ),
              ],
            ),
          ),
          Positioned(
            bottom: 30 + bottom,
            child: Bouncy(
              onTap: () => onTap(2),
              child: Pulse(
                active: index != 2,
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFFF6B81), Brand.red],
                    ),
                    border: Border.all(color: Colors.white, width: 4),
                    boxShadow: [BoxShadow(color: Brand.red.withValues(alpha: 0.45), blurRadius: 14, offset: const Offset(0, 6))],
                  ),
                  child: const Icon(Icons.sports_esports_rounded, color: Colors.white, size: 30),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tab(int i) {
    final item = _items[i];
    final active = index == i;
    Widget icon = Icon(active ? item.activeIcon : item.icon, color: active ? Brand.red : Brand.muted, size: 25);
    if (i == 3 && cartCount > 0) {
      icon = Badge(label: Text(fa(cartCount)), child: icon);
    }
    return Bouncy(
      onTap: () => onTap(i),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
            decoration: BoxDecoration(
              color: active ? Brand.red.withValues(alpha: 0.10) : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: icon,
          ),
          const SizedBox(height: 2),
          Text(item.label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: active ? FontWeight.w900 : FontWeight.w600,
                color: active ? Brand.red : Brand.muted,
              )),
        ],
      ),
    );
  }
}
