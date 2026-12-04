import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../games/choco_tower.dart';
import '../../games/game_stats.dart';
import '../../games/memory_game.dart';
import '../../games/quick_tap.dart';
import '../../games/snack_catch.dart';
import '../widgets/common.dart';

class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('بازی‌های شونیز')),
      // Rebuilt after each game (coins change) so best scores stay current.
      body: ValueListenableBuilder(
        valueListenable: GameStats.coins,
        builder: (context, _, __) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ValueListenableBuilder(
            valueListenable: GameStats.coins,
            builder: (context, coins, _) => Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(colors: [Color(0xFFF2B33D), Color(0xFFE08A1E)]),
              ),
              child: Row(
                children: [
                  const Icon(Icons.monetization_on_rounded, color: Colors.white, size: 46),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('سکه‌های شما', style: TextStyle(color: Colors.white, fontSize: 13)),
                        Text(fa(coins),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 28)),
                      ],
                    ),
                  ),
                  const Icon(Icons.wifi_off_rounded, color: Colors.white70, size: 18),
                  const SizedBox(width: 4),
                  const Text('آفلاین هم کار می‌کند', style: TextStyle(color: Colors.white, fontSize: 11.5)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _GameCard(
            title: 'برج شکلات',
            subtitle: 'با یک ضربه شکلات‌ها را روی هم بچین؛ دقیق بنداز تا برج بلندتر شود!',
            icon: Icons.layers_rounded,
            colors: const [Color(0xFF4A2511), Color(0xFF8B4A22)],
            best: GameStats.best('choco_tower'),
            bestLabel: 'بلندترین برج',
            isNew: true,
            onTap: () => push(context, const ChocoTowerScreen()),
          ),
          _GameCard(
            title: 'شکار خوراکی',
            subtitle: 'خوراکی‌های شونیز را با سبد بگیر، از بمب‌ها فرار کن!',
            icon: Icons.shopping_basket_rounded,
            colors: const [Brand.red, Color(0xFFD6455A)],
            best: GameStats.best('snack_catch'),
            bestLabel: 'بهترین امتیاز',
            onTap: () => push(context, const SnackCatchScreen()),
          ),
          _GameCard(
            title: 'حافظه شونیز',
            subtitle: 'جفت محصولات را پیدا کن؛ هرچه کمتر حرکت کنی، سکه بیشتر!',
            icon: Icons.grid_view_rounded,
            colors: const [Color(0xFF6D4C41), Color(0xFF8D6E63)],
            best: GameStats.best('memory'),
            bestLabel: 'کمترین حرکت',
            onTap: () => push(context, const MemoryGameScreen()),
          ),
          _GameCard(
            title: 'ضربه سریع',
            subtitle: '۳۰ ثانیه وقت داری تا بیشترین خوراکی را بزنی!',
            icon: Icons.touch_app_rounded,
            colors: const [Color(0xFF1565C0), Color(0xFF42A5F5)],
            best: GameStats.best('quick_tap'),
            bestLabel: 'بهترین امتیاز',
            onTap: () => push(context, const QuickTapScreen()),
          ),
          const SizedBox(height: 4),
          const Card(
            child: ListTile(
              leading: Icon(Icons.auto_awesome_rounded, color: Brand.red),
              title: Text('بازی‌های جدید به‌زودی…'),
              subtitle: Text('سکه‌ها روی همین گوشی ذخیره می‌شوند.'),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colors,
    required this.best,
    required this.bestLabel,
    required this.onTap,
    this.isNew = false,
  });

  final bool isNew;

  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> colors;
  final int best;
  final String bestLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(colors: colors),
          ),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(18)),
                child: Icon(icon, color: Colors.white, size: 36),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
                        if (isNew) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                            decoration: BoxDecoration(color: Brand.gold, borderRadius: BorderRadius.circular(10)),
                            child: const Text('جدید',
                                style: TextStyle(color: Brand.ink, fontSize: 11, fontWeight: FontWeight.w800)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(subtitle, style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.6)),
                    if (best > 0) ...[
                      const SizedBox(height: 6),
                      Text('$bestLabel: ${fa(best)}',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 40),
            ],
          ),
        ),
      ),
    );
  }
}
