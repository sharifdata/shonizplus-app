import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/format.dart';
import '../data/stores.dart';
import '../ui/screens/leaderboard_screen.dart';
import '../ui/screens/login_screen.dart';
import '../ui/widgets/common.dart';
import '../ui/widgets/fun.dart';
import 'play_api.dart';
import 'progress.dart';
import 'share.dart';

/// Records a finished play (XP, missions, leaderboard). Returns the server result when online.
Future<SubmitResult?> reportGame(String game, int score) async {
  await Progress.I.gamePlayed(game, score);
  return PlayApi.submit(game, score);
}

/// The end-of-game card shared by all games: score, coins, weekly rank,
/// replay, share-to-challenge and leaderboard buttons.
class GameOverPanel extends StatefulWidget {
  const GameOverPanel({
    super.key,
    required this.game,
    required this.score,
    required this.unit,
    required this.best,
    required this.coins,
    required this.record,
    required this.onReplay,
    this.title,
  });

  final String game;
  final int score;
  final String unit;
  final int best;
  final int coins;
  final bool record;
  final VoidCallback onReplay;
  final String? title;

  @override
  State<GameOverPanel> createState() => _GameOverPanelState();
}

class _GameOverPanelState extends State<GameOverPanel> {
  SubmitResult? _result;
  bool _sending = true;

  bool get _ranked => PlayApi.leaderboardGames.contains(widget.game);

  @override
  void initState() {
    super.initState();
    _report();
  }

  Future<void> _report() async {
    final r = await reportGame(widget.game, widget.score);
    if (!mounted) return;
    setState(() {
      _result = r;
      _sending = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final rank = _result?.weekRank;
    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 30, offset: const Offset(0, 14))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              decoration: const BoxDecoration(gradient: Fun.heroGradient),
              child: Column(
                children: [
                  Text(widget.record ? '🏆' : '🍫', style: const TextStyle(fontSize: 46)),
                  Text(widget.title ?? (widget.record ? 'رکورد جدید!' : 'آفرین!'),
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Text('${fa(widget.score)} ${widget.unit}',
                      style: const TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.w900, height: 1.2)),
                  Text('بهترین رکورد: ${fa(widget.best)}', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.coins > 0) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(color: const Color(0xFFFFF4DC), borderRadius: BorderRadius.circular(20)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const CoinIcon(size: 18),
                            const SizedBox(width: 4),
                            Text('+${fa(widget.coins)}', style: const TextStyle(fontWeight: FontWeight.w900)),
                          ]),
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (_ranked) _rankChip(rank),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: widget.onReplay,
                      icon: const Icon(Icons.replay_rounded),
                      label: const Text('دوباره!', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => shareGameResult(context, game: widget.game, score: widget.score, rank: rank),
                          icon: const Text('😏'),
                          label: const Text('چالش دوستان'),
                        ),
                      ),
                      if (_ranked) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => push(context, LeaderboardScreen(initialGame: widget.game)),
                            icon: const Text('🏆'),
                            label: const Text('جدول'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rankChip(int? rank) {
    Widget chip(String text, Color color, {VoidCallback? onTap}) => GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
            child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12.5)),
          ),
        );
    if (_sending) return chip('در حال ثبت…', Brand.muted);
    if (rank != null) return chip('🏅 رتبه ${fa(rank)} این هفته', Fun.purple);
    if (!auth.loggedIn) {
      return chip('ورود برای ثبت در جدول ←', Brand.red, onTap: () => push(context, const LoginScreen()));
    }
    return chip('بعداً ثبت می‌شود', Brand.muted);
  }
}

/// Shows [GameOverPanel] as a dialog (for widget-based games).
Future<void> showGameOver(
  BuildContext context, {
  required String game,
  required int score,
  required String unit,
  required int best,
  required int coins,
  required bool record,
  required VoidCallback onReplay,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'game-over',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 420),
    transitionBuilder: (_, a, __, child) =>
        ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: child),
    pageBuilder: (dialog, _, __) => Stack(
      children: [
        if (record) const Positioned.fill(child: ConfettiBurst()),
        Center(
          child: GameOverPanel(
            game: game,
            score: score,
            unit: unit,
            best: best,
            coins: coins,
            record: record,
            onReplay: () {
              Navigator.of(dialog).pop();
              onReplay();
            },
          ),
        ),
      ],
    ),
  );
}
