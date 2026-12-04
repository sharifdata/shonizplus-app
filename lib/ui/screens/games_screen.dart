import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../games/choco_tower.dart';
import '../../games/game_stats.dart';
import '../../games/memory_game.dart';
import '../../games/quick_tap.dart';
import '../../games/snack_catch.dart';
import '../../play/progress.dart';
import '../../play/share.dart';
import '../widgets/common.dart';
import '../widgets/fun.dart';
import '../widgets/player_card.dart';
import 'leaderboard_screen.dart';

class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF2A0A12),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF8C1730), Color(0xFF4A0D1C), Color(0xFF22070E)],
          ),
        ),
        child: SafeArea(
          bottom: false,
          // Rebuilt after each game (progress changes) so best scores stay current.
          child: ListenableBuilder(
            listenable: Progress.I,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _TopBar(),
                const SizedBox(height: 14),
                const Text('دنیای بازی شونیز 🎮',
                    style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                const Text('بازی کن، سکه جمع کن، رکورد دوستانت را بشکن!',
                    style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 16),
                _LeaderboardBanner(),
                const SizedBox(height: 16),
                _GameTile(
                  title: 'برج شکلات',
                  subtitle: 'با یک ضربه شکلات‌ها را روی هم بچین!',
                  emoji: '🍫',
                  colors: const [Color(0xFF6B3415), Color(0xFFB0662E)],
                  best: GameStats.best('choco_tower'),
                  bestLabel: 'بلندترین برج',
                  badge: 'محبوب‌ترین',
                  ranked: true,
                  onTap: () => push(context, const ChocoTowerScreen()),
                ),
                _GameTile(
                  title: 'شکار خوراکی',
                  subtitle: 'خوراکی‌ها را با سبد بگیر، از بمب‌ها فرار کن!',
                  emoji: '🧺',
                  colors: const [Color(0xFFE0314E), Color(0xFFFF7A59)],
                  best: GameStats.best('snack_catch'),
                  bestLabel: 'بهترین امتیاز',
                  ranked: true,
                  onTap: () => push(context, const SnackCatchScreen()),
                ),
                _GameTile(
                  title: 'ضربه سریع',
                  subtitle: '۳۰ ثانیه وقت داری؛ هرچه سریع‌تر، بهتر!',
                  emoji: '👆',
                  colors: const [Color(0xFF3A47D5), Color(0xFF00C2FF)],
                  best: GameStats.best('quick_tap'),
                  bestLabel: 'بهترین امتیاز',
                  ranked: true,
                  onTap: () => push(context, const QuickTapScreen()),
                ),
                _GameTile(
                  title: 'حافظه شونیز',
                  subtitle: 'جفت خوراکی‌ها را با کمترین حرکت پیدا کن.',
                  emoji: '🧠',
                  colors: const [Color(0xFF6A3DE8), Color(0xFFB86BFF)],
                  best: GameStats.best('memory'),
                  bestLabel: 'کمترین حرکت',
                  onTap: () => push(context, const MemoryGameScreen()),
                ),
                const SizedBox(height: 6),
                Bouncy(
                  onTap: () => shareInvite(context),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Row(
                      children: [
                        Text('💌', style: TextStyle(fontSize: 30)),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text('دوستانت را به بازی دعوت کن و با هم رقابت کنید',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                        ),
                        Icon(Icons.chevron_left_rounded, color: Colors.white),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.wifi_off_rounded, color: Colors.white38, size: 16),
                    SizedBox(width: 6),
                    Text('همه بازی‌ها بدون اینترنت هم اجرا می‌شوند',
                        style: TextStyle(color: Colors.white38, fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = Progress.I;
    return Row(
      children: [
        PlayerAvatar(playerAvatar(), size: 42),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('سطح ${fa(p.level)} • ${p.levelTitle}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
              const SizedBox(height: 4),
              XpBar(value: p.levelProgress, height: 8),
            ],
          ),
        ),
        const SizedBox(width: 12),
        CoinChip(p.coins, dark: true),
      ],
    );
  }
}

class _LeaderboardBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Bouncy(
      onTap: () => push(context, const LeaderboardScreen()),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFFFD166), Brand.gold, Color(0xFFE08A1E)]),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: Brand.gold.withValues(alpha: 0.4), blurRadius: 18, offset: const Offset(0, 8))],
        ),
        child: const Row(
          children: [
            Text('🏆', style: TextStyle(fontSize: 42)),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('جدول قهرمانان هفته',
                      style: TextStyle(color: Brand.ink, fontWeight: FontWeight.w900, fontSize: 17)),
                  Text('ببین کی از همه بهتر بازی می‌کند. هر شنبه از نو!',
                      style: TextStyle(color: Color(0xFF5A3B00), fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.chevron_left_rounded, color: Brand.ink),
          ],
        ),
      ),
    );
  }
}

class _GameTile extends StatelessWidget {
  const _GameTile({
    required this.title,
    required this.subtitle,
    required this.emoji,
    required this.colors,
    required this.best,
    required this.bestLabel,
    required this.onTap,
    this.badge,
    this.ranked = false,
  });

  final String title;
  final String subtitle;
  final String emoji;
  final List<Color> colors;
  final int best;
  final String bestLabel;
  final VoidCallback onTap;
  final String? badge;
  final bool ranked;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Bouncy(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 124),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: colors),
            boxShadow: [BoxShadow(color: colors.last.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 8))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned(
                left: -14,
                bottom: -22,
                child: Opacity(opacity: 0.22, child: Text(emoji, style: const TextStyle(fontSize: 120))),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(22)),
                      alignment: Alignment.center,
                      child: Text(emoji, style: const TextStyle(fontSize: 40)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(title,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
                              ),
                              if (badge != null) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                                  decoration: BoxDecoration(color: Brand.gold, borderRadius: BorderRadius.circular(10)),
                                  child: Text(badge!,
                                      style: const TextStyle(color: Brand.ink, fontSize: 10.5, fontWeight: FontWeight.w900)),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.5)),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              if (best > 0)
                                Text('$bestLabel: ${fa(best)}',
                                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                              if (best > 0 && ranked) const SizedBox(width: 8),
                              if (ranked)
                                const Text('🏆 رتبه‌بندی', style: TextStyle(color: Colors.white70, fontSize: 11.5)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: Icon(Icons.play_arrow_rounded, color: colors.first, size: 30),
                    ),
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
