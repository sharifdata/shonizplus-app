import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/config.dart';
import '../core/format.dart';
import 'game_stats.dart';

/// «شکار خوراکی»: catch falling Shoniz snacks with the basket, dodge the bombs.
/// Fully offline (shapes are drawn, no network assets).
enum DropKind { chocolate, wafer, candy, cookie, star, bomb }

class SnackCatchGame extends FlameGame {
  final score = ValueNotifier<int>(0);
  final lives = ValueNotifier<int>(3);
  final combo = ValueNotifier<int>(0);
  final over = ValueNotifier<bool>(false);

  final _rng = Random();
  double _spawnIn = 0.8;
  double _time = 0;
  double basketX = 0.5;
  double _flash = 0;
  Color _flashColor = Colors.transparent;

  static const basketW = 104.0;
  static const basketH = 46.0;

  @override
  Color backgroundColor() => const Color(0xFFFFF3EE);

  @override
  Future<void> onLoad() async {
    add(_Backdrop(this));
    add(_Basket(this));
  }

  Rect get basketRect {
    final cx = basketX * size.x;
    final top = size.y - 96;
    return Rect.fromLTWH(cx - basketW / 2, top, basketW, basketH);
  }

  void moveBy(double dx) {
    if (size.x <= 0 || over.value) return;
    basketX = (basketX + dx / size.x).clamp(0.08, 0.92);
  }

  void moveTo(double x) {
    if (size.x <= 0 || over.value) return;
    basketX = (x / size.x).clamp(0.08, 0.92);
  }

  void restart() {
    for (final d in children.whereType<_Drop>().toList()) {
      d.removeFromParent();
    }
    score.value = 0;
    lives.value = 3;
    combo.value = 0;
    _time = 0;
    _spawnIn = 0.8;
    over.value = false;
    resumeEngine();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_flash > 0) _flash = max(0, _flash - dt * 2.5);
    if (over.value || size.x <= 0) return;
    _time += dt;
    _spawnIn -= dt;
    if (_spawnIn <= 0) {
      _spawnIn = max(0.32, 0.95 - _time / 75) * (0.7 + _rng.nextDouble() * 0.6);
      _spawn();
    }
    final b = basketRect;
    for (final d in children.whereType<_Drop>().toList()) {
      if (d.dead) continue;
      final r = Rect.fromLTWH(d.position.x, d.position.y, d.size.x, d.size.y);
      final caught = r.bottom >= b.top + 6 && r.top <= b.top + 20 && r.right >= b.left + 8 && r.left <= b.right - 8;
      if (caught) {
        d.dead = true;
        d.removeFromParent();
        _onCatch(d.kind);
      } else if (r.top > size.y) {
        d.dead = true;
        d.removeFromParent();
        if (d.kind != DropKind.bomb && d.kind != DropKind.star) combo.value = 0;
      }
    }
  }

  void _spawn() {
    final roll = _rng.nextDouble();
    final bombChance = min(0.32, 0.14 + _time / 300);
    final DropKind kind;
    if (roll < bombChance) {
      kind = DropKind.bomb;
    } else if (roll < bombChance + 0.05) {
      kind = DropKind.star;
    } else {
      const snacks = [DropKind.chocolate, DropKind.wafer, DropKind.candy, DropKind.cookie];
      kind = snacks[_rng.nextInt(snacks.length)];
    }
    const s = 46.0;
    final x = 8 + _rng.nextDouble() * max(1, size.x - s - 16);
    final speed = (150 + _rng.nextDouble() * 90) * (1 + _time / 45);
    add(_Drop(kind, speed, _rng.nextDouble() * 2 - 1)
      ..position = Vector2(x, -s)
      ..size = Vector2.all(s));
  }

  void _onCatch(DropKind kind) {
    switch (kind) {
      case DropKind.bomb:
        lives.value -= 1;
        combo.value = 0;
        _flash = 1;
        _flashColor = const Color(0xFFD32F2F);
        HapticFeedback.heavyImpact();
        if (lives.value <= 0) _gameOver();
      case DropKind.star:
        score.value += 50;
        if (lives.value < 5) lives.value += 1;
        _flash = 1;
        _flashColor = Brand.gold;
        HapticFeedback.mediumImpact();
      default:
        combo.value += 1;
        final base = switch (kind) {
          DropKind.chocolate => 12,
          DropKind.wafer => 10,
          DropKind.cookie => 8,
          _ => 6,
        };
        score.value += base * (1 + combo.value ~/ 5);
        HapticFeedback.selectionClick();
    }
  }

  Future<void> _gameOver() async {
    over.value = true;
    pauseEngine();
    await GameStats.submit('snack_catch', score.value);
    await GameStats.addCoins(score.value ~/ 25);
  }

  void renderFlash(Canvas canvas) {
    if (_flash <= 0) return;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.x, size.y),
      Paint()..color = _flashColor.withValues(alpha: 0.18 * _flash),
    );
  }
}

class _Backdrop extends Component {
  _Backdrop(this.owner);

  final SnackCatchGame owner;

  @override
  void render(Canvas canvas) {
    final s = owner.size;
    final paint = Paint()..color = const Color(0xFFFBE3DA);
    for (var i = 0; i < 7; i++) {
      final y = (i * 140.0) % (s.y + 140);
      canvas.drawCircle(Offset(s.x * ((i * 37) % 100) / 100, y), 30 + (i % 3) * 12.0, paint);
    }
    canvas.drawRect(
      Rect.fromLTWH(0, s.y - 46, s.x, 46),
      Paint()..color = const Color(0xFFF2CFC3),
    );
  }
}

class _Basket extends Component {
  _Basket(this.owner) : super(priority: 10);

  final SnackCatchGame owner;

  @override
  void render(Canvas canvas) {
    final r = owner.basketRect;
    final body = RRect.fromRectAndCorners(
      r,
      bottomLeft: const Radius.circular(22),
      bottomRight: const Radius.circular(22),
      topLeft: const Radius.circular(8),
      topRight: const Radius.circular(8),
    );
    canvas.drawRRect(body.shift(const Offset(0, 4)), Paint()..color = Colors.black.withValues(alpha: 0.12));
    canvas.drawRRect(body, Paint()..color = Brand.red);
    final stripe = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 3;
    canvas.drawLine(Offset(r.left + 10, r.top + 16), Offset(r.right - 10, r.top + 16), stripe);
    final tp = TextPainter(
      text: const TextSpan(
        text: 'S+',
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(r.center.dx - tp.width / 2, r.top + 20));
    owner.renderFlash(canvas);
  }
}

class _Drop extends PositionComponent {
  _Drop(this.kind, this.speed, this.spin);

  final DropKind kind;
  final double speed;
  final double spin;
  bool dead = false;
  double _angle = 0;

  @override
  void update(double dt) {
    super.update(dt);
    position.y += speed * dt;
    _angle += spin * dt * 2;
  }

  @override
  void render(Canvas canvas) {
    final w = size.x;
    final h = size.y;
    canvas.save();
    canvas.translate(w / 2, h / 2);
    canvas.rotate(_angle);
    canvas.translate(-w / 2, -h / 2);
    switch (kind) {
      case DropKind.chocolate:
        final r = RRect.fromRectAndRadius(Rect.fromLTWH(6, 2, w - 12, h - 4), const Radius.circular(6));
        canvas.drawRRect(r, Paint()..color = const Color(0xFF5D3A1A));
        final line = Paint()
          ..color = const Color(0xFF7A4E26)
          ..strokeWidth = 2;
        for (var i = 1; i < 3; i++) {
          canvas.drawLine(Offset(6, 2 + i * (h - 4) / 3), Offset(w - 6, 2 + i * (h - 4) / 3), line);
        }
        canvas.drawLine(Offset(w / 2, 2), Offset(w / 2, h - 2), line);
        canvas.drawRect(Rect.fromLTWH(6, h * 0.55, w - 12, h * 0.45 - 2), Paint()..color = Brand.red);
      case DropKind.wafer:
        final r = RRect.fromRectAndRadius(Rect.fromLTWH(2, 10, w - 4, h - 20), const Radius.circular(5));
        canvas.drawRRect(r, Paint()..color = const Color(0xFFE9B86B));
        final grid = Paint()
          ..color = const Color(0xFFC98F3E)
          ..strokeWidth = 1.5;
        for (var x = 8.0; x < w - 4; x += 8) {
          canvas.drawLine(Offset(x, 10), Offset(x, h - 10), grid);
        }
        canvas.drawRect(Rect.fromLTWH(2, h / 2 - 2, w - 4, 4), Paint()..color = const Color(0xFF6B3E1E));
      case DropKind.candy:
        final c = Offset(w / 2, h / 2);
        final wrap = Paint()..color = const Color(0xFFE91E63);
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - 12, c.dy)
            ..lineTo(0, c.dy - 10)
            ..lineTo(0, c.dy + 10)
            ..close(),
          wrap,
        );
        canvas.drawPath(
          Path()
            ..moveTo(c.dx + 12, c.dy)
            ..lineTo(w, c.dy - 10)
            ..lineTo(w, c.dy + 10)
            ..close(),
          wrap,
        );
        canvas.drawCircle(c, 15, Paint()..color = const Color(0xFFFF5C8A));
        canvas.drawCircle(c.translate(-4, -5), 4, Paint()..color = Colors.white.withValues(alpha: 0.6));
      case DropKind.cookie:
        final c = Offset(w / 2, h / 2);
        canvas.drawCircle(c, w / 2 - 2, Paint()..color = const Color(0xFFD9A05B));
        final chip = Paint()..color = const Color(0xFF4E2C12);
        for (final o in const [Offset(-8, -6), Offset(7, -9), Offset(-2, 6), Offset(10, 6), Offset(-11, 8)]) {
          canvas.drawCircle(c + o, 3, chip);
        }
      case DropKind.star:
        final c = Offset(w / 2, h / 2);
        final path = Path();
        for (var i = 0; i < 10; i++) {
          final rr = i.isEven ? w / 2 - 1 : w / 4.5;
          final a = -pi / 2 + i * pi / 5;
          final p = c + Offset(cos(a) * rr, sin(a) * rr);
          if (i == 0) {
            path.moveTo(p.dx, p.dy);
          } else {
            path.lineTo(p.dx, p.dy);
          }
        }
        path.close();
        canvas.drawPath(path, Paint()..color = Brand.gold);
      case DropKind.bomb:
        final c = Offset(w / 2, h / 2 + 3);
        canvas.drawCircle(c, w / 2 - 5, Paint()..color = const Color(0xFF2B2B2B));
        canvas.drawCircle(c.translate(-6, -6), 4, Paint()..color = Colors.white24);
        canvas.drawLine(
          Offset(w / 2 + 6, 8),
          Offset(w / 2 + 12, 1),
          Paint()
            ..color = const Color(0xFF8D6E63)
            ..strokeWidth = 3,
        );
        canvas.drawCircle(Offset(w / 2 + 13, 1), 3.5, Paint()..color = const Color(0xFFFF9800));
    }
    canvas.restore();
  }
}

class SnackCatchScreen extends StatefulWidget {
  const SnackCatchScreen({super.key});

  @override
  State<SnackCatchScreen> createState() => _SnackCatchScreenState();
}

class _SnackCatchScreenState extends State<SnackCatchScreen> {
  final _game = SnackCatchGame();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF3EE),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (d) => _game.moveBy(d.delta.dx),
                onTapDown: (d) => _game.moveTo(d.localPosition.dx),
                child: GameWidget(game: _game),
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              right: 8,
              child: Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  const Spacer(),
                  ValueListenableBuilder(
                    valueListenable: _game.lives,
                    builder: (_, lives, __) => Row(
                      children: [
                        for (var i = 0; i < 5; i++)
                          Icon(
                            i < lives ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                            color: i < lives ? Brand.red : Colors.black26,
                            size: 22,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ValueListenableBuilder(
                    valueListenable: _game.score,
                    builder: (_, s, __) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(color: Brand.red, borderRadius: BorderRadius.circular(20)),
                      child: Text('امتیاز ${fa(s)}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 62,
              left: 0,
              right: 0,
              child: ValueListenableBuilder(
                valueListenable: _game.combo,
                builder: (_, c, __) => AnimatedOpacity(
                  opacity: c >= 5 ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Center(
                    child: Text('کمبو ×${fa(1 + c ~/ 5)}',
                        style: const TextStyle(color: Brand.red, fontWeight: FontWeight.w900, fontSize: 18)),
                  ),
                ),
              ),
            ),
            ValueListenableBuilder(
              valueListenable: _game.over,
              builder: (context, over, _) {
                if (!over) return const SizedBox.shrink();
                final best = GameStats.best('snack_catch');
                return Container(
                  color: Colors.black.withValues(alpha: 0.45),
                  alignment: Alignment.center,
                  child: Card(
                    margin: const EdgeInsets.all(32),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('بازی تمام شد!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 12),
                          Text('امتیاز شما: ${fa(_game.score.value)}', style: const TextStyle(fontSize: 18)),
                          Text('بهترین رکورد: ${fa(best)}', style: const TextStyle(color: Brand.muted)),
                          const SizedBox(height: 8),
                          Text('+${fa(_game.score.value ~/ 25)} سکه',
                              style: const TextStyle(color: Brand.gold, fontWeight: FontWeight.w800, fontSize: 16)),
                          const SizedBox(height: 20),
                          FilledButton.icon(
                            onPressed: _game.restart,
                            icon: const Icon(Icons.replay_rounded),
                            label: const Text('دوباره بازی کن'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('خروج'),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
