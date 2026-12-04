import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/api.dart';
import 'core/config.dart';
import 'core/storage.dart';
import 'data/stores.dart';
import 'games/game_stats.dart';
import 'play/gift.dart';
import 'play/play_api.dart';
import 'play/progress.dart';
import 'services/notifications.dart';
import 'ui/screens/player_screen.dart';
import 'ui/screens/shell.dart';
import 'ui/theme.dart';
import 'ui/widgets/fun.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Prefs.init();
  await LocalStore.init();
  await Api.I.init();
  Progress.I.load();
  Gift.I.load();
  GameStats.load();
  await auth.load();
  await Progress.I.dailyVisit();
  _watchLogin();
  await Future.wait([catalog.loadCache(), cart.loadCache()]);
  try {
    await Notifications.init();
  } catch (_) {}
  runApp(const ShonizApp());
}

/// After login: send offline game scores and sync the player's nickname/avatar.
void _watchLogin() {
  var was = auth.loggedIn;
  void onAuth() {
    final now = auth.loggedIn;
    if (now && !was) {
      unawaited(PlayApi.flushQueue());
      unawaited(syncPlayerProfile());
    }
    was = now;
  }

  auth.addListener(onAuth);
  if (was) {
    unawaited(PlayApi.flushQueue());
    unawaited(syncPlayerProfile());
  }
}

class ShonizApp extends StatelessWidget {
  const ShonizApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: buildTheme(),
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: MediaQuery.of(context).textScaler.clamp(maxScaleFactor: 1.25),
          ),
          child: CelebrationHost(child: child ?? const SizedBox.shrink()),
        ),
      ),
      home: const SplashGate(),
    );
  }
}

/// Short branded splash; the app is usable immediately from the offline cache.
class SplashGate extends StatefulWidget {
  const SplashGate({super.key});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    // First run with an empty cache: wait for the catalog so the home page isn't empty.
    final firstRun = catalog.products.isEmpty;
    final sync = catalog.syncIfStale();
    if (firstRun) {
      await sync.timeout(const Duration(seconds: 12), onTimeout: () {});
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 700));
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (_, __, ___) => const AppShell(),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.red,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 30, offset: const Offset(0, 12))],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(30),
                child: Image.asset('assets/images/mark.png'),
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              AppConfig.appName,
              style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'بازی کن • هدیه بده • خوشحال کن',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 14),
            ),
            const SizedBox(height: 40),
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}
