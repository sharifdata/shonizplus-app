import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/config.dart';
import '../core/format.dart';
import '../play/game_over.dart';
import 'game_stats.dart';

/// «ضربه سریع»: 30 seconds; tap the snacks that pop up, avoid the bombs.
class QuickTapScreen extends StatefulWidget {
  const QuickTapScreen({super.key});

  @override
  State<QuickTapScreen> createState() => _QuickTapScreenState();
}

class _Hole {
  bool bomb = false;
  bool up = false;
  int icon = 0;
  int token = 0;
}

class _QuickTapScreenState extends State<QuickTapScreen> {
  static const _duration = 30;
  static const _icons = [
    Icons.cookie_rounded,
    Icons.cake_rounded,
    Icons.icecream_rounded,
    Icons.bakery_dining_rounded,
  ];

  final _rng = Random();
  final _holes = List.generate(9, (_) => _Hole());
  Timer? _tick;
  Timer? _spawner;
  int _left = _duration;
  int _score = 0;
  bool _running = false;
  bool _finished = false;

  @override
  void dispose() {
    _tick?.cancel();
    _spawner?.cancel();
    super.dispose();
  }

  void _start() {
    for (final h in _holes) {
      h.up = false;
    }
    setState(() {
      _left = _duration;
      _score = 0;
      _running = true;
      _finished = false;
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) _end();
    });
    _scheduleSpawn();
  }

  void _scheduleSpawn() {
    if (!_running) return;
    final elapsed = _duration - _left;
    final delay = max(330, 800 - elapsed * 15) + _rng.nextInt(200);
    _spawner = Timer(Duration(milliseconds: delay), () {
      if (!mounted || !_running) return;
      _popUp();
      _scheduleSpawn();
    });
  }

  void _popUp() {
    final free = [for (var i = 0; i < _holes.length; i++) if (!_holes[i].up) i];
    if (free.isEmpty) return;
    final i = free[_rng.nextInt(free.length)];
    final h = _holes[i];
    final token = h.token + 1;
    setState(() {
      h
        ..up = true
        ..bomb = _rng.nextDouble() < 0.22
        ..icon = _rng.nextInt(_icons.length)
        ..token = token;
    });
    final stay = max(550, 1100 - (_duration - _left) * 18);
    Timer(Duration(milliseconds: stay), () {
      if (!mounted || h.token != token) return;
      setState(() => h.up = false);
    });
  }

  void _hit(_Hole h) {
    if (!_running || !h.up) return;
    setState(() {
      h.up = false;
      h.token++;
      if (h.bomb) {
        _score = max(0, _score - 15);
        HapticFeedback.heavyImpact();
      } else {
        _score += 10;
        HapticFeedback.selectionClick();
      }
    });
  }

  Future<void> _end() async {
    _tick?.cancel();
    _spawner?.cancel();
    setState(() {
      _running = false;
      _finished = true;
      for (final h in _holes) {
        h.up = false;
      }
    });
    final record = await GameStats.submit('quick_tap', _score);
    await GameStats.addCoins(_score ~/ 20);
    if (!mounted) return;
    setState(() {});
    await showGameOver(
      context,
      game: 'quick_tap',
      score: _score,
      unit: 'امتیاز',
      best: GameStats.best('quick_tap'),
      coins: _score ~/ 20,
      record: record && _score > 0,
      onReplay: _start,
    );
  }

  @override
  Widget build(BuildContext context) {
    final best = GameStats.best('quick_tap');
    return Scaffold(
      backgroundColor: const Color(0xFFFFF3EE),
      appBar: AppBar(title: const Text('ضربه سریع'), backgroundColor: const Color(0xFFFFF3EE)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                _Badge(Icons.timer_outlined, '${fa(_left)} ثانیه'),
                const SizedBox(width: 8),
                _Badge(Icons.star_rounded, 'امتیاز ${fa(_score)}'),
                const Spacer(),
                if (best > 0) _Badge(Icons.emoji_events_outlined, 'رکورد ${fa(best)}'),
              ],
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: _left / _duration,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              color: Brand.red,
              backgroundColor: Colors.black12,
            ),
            const SizedBox(height: 20),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: GridView.count(
                    crossAxisCount: 3,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      for (final h in _holes)
                        GestureDetector(
                          onTapDown: (_) => _hit(h),
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF2CFC3),
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFFE3B2A3), width: 3),
                            ),
                            child: AnimatedScale(
                              scale: h.up ? 1 : 0,
                              duration: const Duration(milliseconds: 140),
                              curve: Curves.easeOutBack,
                              child: Container(
                                margin: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: h.bomb ? const Color(0xFF2B2B2B) : Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 8)],
                                ),
                                child: Icon(
                                  h.bomb ? Icons.dangerous_rounded : _icons[h.icon],
                                  size: 40,
                                  color: h.bomb ? Colors.orange : Brand.red,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (!_running)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  children: [
                    if (_finished) ...[
                      Text('امتیاز نهایی: ${fa(_score)}  •  +${fa(_score ~/ 20)} سکه',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 10),
                    ] else
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: Text('روی خوراکی‌ها بزن، از بمب‌ها دوری کن!', style: TextStyle(color: Brand.muted)),
                      ),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _start,
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(_finished ? 'دوباره' : 'شروع بازی'),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.icon, this.text);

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
          Text(text, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
