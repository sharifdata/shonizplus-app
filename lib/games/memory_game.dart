import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/config.dart';
import '../core/format.dart';
import '../data/stores.dart';
import '../ui/widgets/common.dart';
import 'game_stats.dart';

/// «حافظه شونیز»: find the pairs. Uses cached product photos when available,
/// otherwise snack icons, so it always works offline.
class MemoryGameScreen extends StatefulWidget {
  const MemoryGameScreen({super.key});

  @override
  State<MemoryGameScreen> createState() => _MemoryGameScreenState();
}

class _Card {
  _Card(this.pairId, this.image, this.icon, this.color);

  final int pairId;
  final String image;
  final IconData icon;
  final Color color;
  bool open = false;
  bool done = false;
}

class _MemoryGameScreenState extends State<MemoryGameScreen> {
  static const _icons = [
    Icons.cookie_rounded,
    Icons.icecream_rounded,
    Icons.cake_rounded,
    Icons.bakery_dining_rounded,
    Icons.local_cafe_rounded,
    Icons.emoji_food_beverage_rounded,
    Icons.card_giftcard_rounded,
    Icons.breakfast_dining_rounded,
  ];
  static const _colors = [
    Color(0xFFA6192E),
    Color(0xFF6D4C41),
    Color(0xFFE91E63),
    Color(0xFFEF8F00),
    Color(0xFF2E7D32),
    Color(0xFF1565C0),
    Color(0xFF6A1B9A),
    Color(0xFF00838F),
  ];

  final _rng = Random();
  List<_Card> _cards = [];
  final List<int> _openIdx = [];
  int _moves = 0;
  int _seconds = 0;
  Timer? _timer;
  bool _locked = false;
  bool _won = false;

  @override
  void initState() {
    super.initState();
    _newGame();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _newGame() {
    final photos = catalog.products.where((p) => p.imageUrl.isNotEmpty).toList()..shuffle(_rng);
    final cards = <_Card>[];
    for (var i = 0; i < 8; i++) {
      final img = i < photos.length ? photos[i].imageUrl : '';
      cards.add(_Card(i, img, _icons[i], _colors[i]));
      cards.add(_Card(i, img, _icons[i], _colors[i]));
    }
    cards.shuffle(_rng);
    _timer?.cancel();
    setState(() {
      _cards = cards;
      _openIdx.clear();
      _moves = 0;
      _seconds = 0;
      _won = false;
      _locked = false;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_won) setState(() => _seconds++);
    });
  }

  Future<void> _tap(int i) async {
    final c = _cards[i];
    if (_locked || c.open || c.done) return;
    HapticFeedback.selectionClick();
    setState(() {
      c.open = true;
      _openIdx.add(i);
    });
    if (_openIdx.length < 2) return;
    _moves++;
    final a = _cards[_openIdx[0]];
    final b = _cards[_openIdx[1]];
    if (a.pairId == b.pairId) {
      setState(() {
        a.done = true;
        b.done = true;
        _openIdx.clear();
      });
      if (_cards.every((x) => x.done)) await _finish();
    } else {
      _locked = true;
      await Future<void>.delayed(const Duration(milliseconds: 750));
      if (!mounted) return;
      setState(() {
        a.open = false;
        b.open = false;
        _openIdx.clear();
        _locked = false;
      });
    }
  }

  Future<void> _finish() async {
    _timer?.cancel();
    setState(() => _won = true);
    final record = await GameStats.submit('memory', _moves, lowerIsBetter: true);
    final coins = max(5, 40 - _moves);
    await GameStats.addCoins(coins);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(record ? 'رکورد جدید! 🏆' : 'آفرین! 🎉'),
        content: Text(
          'همه جفت‌ها را در ${fa(_moves)} حرکت و ${fa(_seconds)} ثانیه پیدا کردید.\n+${fa(coins)} سکه',
          style: const TextStyle(height: 1.8),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('بستن')),
          FilledButton(
            onPressed: () {
              Navigator.pop(c);
              _newGame();
            },
            child: const Text('بازی جدید'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final best = GameStats.best('memory');
    return Scaffold(
      appBar: AppBar(
        title: const Text('حافظه شونیز'),
        actions: [IconButton(onPressed: _newGame, icon: const Icon(Icons.refresh_rounded))],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _Pill(Icons.touch_app_rounded, 'حرکت: ${fa(_moves)}'),
                const SizedBox(width: 8),
                _Pill(Icons.timer_outlined, '${fa(_seconds)} ثانیه'),
                const Spacer(),
                if (best > 0) _Pill(Icons.emoji_events_outlined, 'رکورد: ${fa(best)}'),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.8,
                ),
                itemCount: _cards.length,
                itemBuilder: (context, i) {
                  final c = _cards[i];
                  final shown = c.open || c.done;
                  return GestureDetector(
                    onTap: () => _tap(i),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                      child: Container(
                        key: ValueKey(shown),
                        decoration: BoxDecoration(
                          color: shown ? Colors.white : Brand.red,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: c.done ? Brand.success : (shown ? c.color : Brand.redDark),
                            width: c.done ? 2.5 : 1.5,
                          ),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 6)],
                        ),
                        padding: const EdgeInsets.all(6),
                        child: shown
                            ? (c.image.isNotEmpty
                                ? Stack(
                                    children: [
                                      Positioned.fill(child: NetImage(c.image, radius: 8)),
                                      Positioned(
                                        bottom: 0,
                                        left: 0,
                                        child: Icon(c.icon, size: 16, color: c.color),
                                      ),
                                    ],
                                  )
                                : Icon(c.icon, size: 36, color: c.color))
                            : Center(
                                child: Opacity(
                                  opacity: 0.9,
                                  child: Text('S+',
                                      style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.9),
                                          fontWeight: FontWeight.w900,
                                          fontSize: 22)),
                                ),
                              ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Brand.red),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
