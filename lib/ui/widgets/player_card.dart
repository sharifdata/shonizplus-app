import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/storage.dart';
import '../../data/stores.dart';
import '../../play/progress.dart';
import '../screens/player_screen.dart';
import 'common.dart';
import 'fun.dart';

String playerAvatar() => Prefs.str('avatar') ?? '🍫';

String playerName() {
  final nick = Prefs.str('nickname');
  if (nick != null && nick.isNotEmpty) return nick;
  if (auth.loggedIn) {
    final first = asStr(auth.user['first_name']);
    if (first.isNotEmpty) return first;
  }
  return 'شکلات‌باز';
}

/// Big gradient "player" card: avatar, name, level + XP bar, coins, streak, daily chest.
class PlayerCard extends StatelessWidget {
  const PlayerCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Progress.I, auth]),
      builder: (context, _) {
        final p = Progress.I;
        return Bouncy(
          onTap: () => push(context, const PlayerScreen()),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            decoration: BoxDecoration(
              gradient: Fun.heroGradient,
              borderRadius: BorderRadius.circular(26),
              boxShadow: [BoxShadow(color: Brand.red.withValues(alpha: 0.35), blurRadius: 20, offset: const Offset(0, 10))],
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const Positioned(left: 70, top: -8, child: Opacity(opacity: 0.25, child: Text('🍬', style: TextStyle(fontSize: 30)))),
                const Positioned(left: -4, bottom: 18, child: Opacity(opacity: 0.2, child: Text('🍫', style: TextStyle(fontSize: 40)))),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        PlayerAvatar(playerAvatar(), size: 54),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('سلام ${playerName()}! 👋',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                              Text('سطح ${fa(p.level)} • ${p.levelTitle}',
                                  style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                        const DailyChestButton(),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(child: XpBar(value: p.levelProgress)),
                        const SizedBox(width: 8),
                        Text('${fa(p.xp - p.levelStartXp)}/${fa(p.nextLevelXp - p.levelStartXp)} XP',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        CoinChip(p.coins, dark: true),
                        const SizedBox(width: 8),
                        _Chip('🔥', '${fa(p.streak)} روز پشت‌سرهم'),
                        const SizedBox(width: 8),
                        _Chip('🏅', '${fa(p.unlocked.length)} نشان'),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.emoji, this.text);

  final String emoji;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(20)),
        child: Text('$emoji $text',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5)),
      ),
    );
  }
}

/// Glowing chest when today's reward is ready.
class DailyChestButton extends StatelessWidget {
  const DailyChestButton({super.key});

  @override
  Widget build(BuildContext context) {
    final ready = Progress.I.chestReady;
    return Pulse(
      active: ready,
      child: Bouncy(
        onTap: () => openDailyChest(context),
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: ready ? Brand.gold : Colors.white.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(18),
            boxShadow: ready ? [BoxShadow(color: Brand.gold.withValues(alpha: 0.7), blurRadius: 16)] : null,
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(ready ? '🎁' : '✅', style: const TextStyle(fontSize: 24)),
              Text(ready ? 'جایزه' : 'فردا',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: ready ? Brand.ink : Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> openDailyChest(BuildContext context) async {
  if (!Progress.I.chestReady) {
    toast(context, 'جایزه امروز را گرفتی! فردا دوباره سر بزن 🔥');
    return;
  }
  final coins = await Progress.I.openChest();
  if (!context.mounted) return;
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'chest',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 450),
    transitionBuilder: (_, a, __, child) => ScaleTransition(
      scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
      child: child,
    ),
    pageBuilder: (dialog, _, __) => Stack(
      children: [
        const Positioned.fill(child: ConfettiBurst()),
        Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              margin: const EdgeInsets.all(32),
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🎁', style: TextStyle(fontSize: 76)),
                  const Text('جایزه روزانه!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Text('روز ${fa(Progress.I.streak)} پشت سر هم 🔥', style: const TextStyle(color: Brand.muted)),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CoinIcon(size: 34),
                      const SizedBox(width: 8),
                      Text('+${fa(coins)}', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Brand.ink)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text('هر روز بیا تا جایزه‌ات بزرگ‌تر شود!', style: TextStyle(color: Brand.muted, fontSize: 12.5)),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(onPressed: () => Navigator.of(dialog).pop(), child: const Text('ممنون! 😍')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Horizontal strip of today's / this week's missions with progress.
class MissionsStrip extends StatelessWidget {
  const MissionsStrip({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Progress.I,
      builder: (context, _) {
        final p = Progress.I;
        final list = [...missions]..sort((a, b) {
            final ad = p.missionComplete(a.id) ? 1 : 0;
            final bd = p.missionComplete(b.id) ? 1 : 0;
            return ad - bd;
          });
        return SizedBox(
          height: 128,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final m = list[i];
              final done = p.missionComplete(m.id);
              final count = p.missionCount(m.id).clamp(0, m.goal);
              return Container(
                width: 168,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: done ? const Color(0xFFE8F8F1) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: done ? Fun.mint : const Color(0xFFF0E4DF), width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(m.emoji, style: const TextStyle(fontSize: 24)),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: m.weekly ? Fun.purple.withValues(alpha: 0.12) : Fun.sky.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(m.weekly ? 'هفتگی' : 'امروز',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: m.weekly ? Fun.purple : Fun.sky)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: Text(m.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.5)),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: done ? 1 : count / m.goal,
                              minHeight: 6,
                              color: done ? Fun.mint : Brand.red,
                              backgroundColor: const Color(0xFFF3ECEA),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        done
                            ? const Icon(Icons.check_circle_rounded, color: Fun.mint, size: 18)
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const CoinIcon(size: 14),
                                  const SizedBox(width: 2),
                                  Text(fa(m.rewardCoins), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                                ],
                              ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
