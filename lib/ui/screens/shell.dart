import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/storage.dart';
import '../../data/stores.dart';
import '../../services/notifications.dart';
import '../widgets/common.dart';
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
          builder: (context, _) => NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (i) => shellTab.value = i,
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.storefront_outlined),
                selectedIcon: Icon(Icons.storefront_rounded),
                label: 'خانه',
              ),
              const NavigationDestination(
                icon: Icon(Icons.grid_view_outlined),
                selectedIcon: Icon(Icons.grid_view_rounded),
                label: 'دسته‌بندی',
              ),
              const NavigationDestination(
                icon: Icon(Icons.sports_esports_outlined),
                selectedIcon: Icon(Icons.sports_esports_rounded),
                label: 'بازی',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: cart.count > 0,
                  label: Text(fa(cart.count)),
                  child: const Icon(Icons.shopping_bag_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: cart.count > 0,
                  label: Text(fa(cart.count)),
                  child: const Icon(Icons.shopping_bag_rounded),
                ),
                label: 'سبد خرید',
              ),
              const NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'پروفایل',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
