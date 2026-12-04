import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/config.dart';
import '../core/format.dart';
import 'game_stats.dart';

/// «برج شکلات»: one-tap stacking game.
///
/// A Shoniz chocolate bar slides left and right; tap to drop it on the tower.
/// The overhang is cut off and falls, so the tower narrows. Three "perfect"
/// drops in a row widen the bar again. Speed rises with height.
/// Everything is drawn in code, so the game works fully offline.

enum TowerState { ready, playing, over }

class _Palette {
  const _Palette(this.name, this.choco, this.dark, this.light, this.wrap, this.wrapText);

  final String name;
  final Color choco;
  final Color dark;
  final Color light;
  final Color wrap;
  final Color wrapText;
}

const _palettes = [
  _Palette('تلخ', Color(0xFF4A2511), Color(0xFF331707), Color(0xFF6B3A1E), Brand.red, Colors.white),
  _Palette('شیری', Color(0xFF7B4A2A), Color(0xFF5E361C), Color(0xFF9C6640), Color(0xFFF2B33D), Color(0xFF5E361C)),
  _Palette('سفید', Color(0xFFF3E3C3), Color(0xFFD9C29A), Color(0xFFFFF6E3), Color(0xFF6B3A1E), Colors.white),
  _Palette('توت‌فرنگی', Color(0xFFE07A93), Color(0xFFC25472), Color(0xFFF3A5B8), Colors.white, Brand.red),
  _Palette('کاراملی', Color(0xFFC07A2C), Color(0xFF9A5A18), Color(0xFFDDA05A), Color(0xFF331707), Color(0xFFF2B33D)),
];

_Palette _paletteFor(int layer) => _palettes[(layer ~/ 8) % _palettes.length];

class _Bar {
  _Bar(this.x, this.w, this.layer);

  double x;
  double w;
  final int layer;
}

class _Debris {
  _Debris(this.x, this.y, this.w, this.layer, this.vx);

  double x;
  double y;
  final double w;
  final int layer;
  double vx;
  double vy = 0;
  double rot = 0;
  late final double vr = (vx >= 0 ? 1 : -1) * (1.5 + Random().nextDouble() * 2);
}

class _Ring {
  _Ring(this.center, this.width);

  final Offset center;
  final double width;
  double t = 0;
}

class _FloatText {
  _FloatText(this.text, this.pos, this.color);

  final String text;
  Offset pos;
  final Color color;
  double t = 0;
}

class ChocoTowerGame extends FlameGame {
  static const barH = 30.0;

  final score = ValueNotifier<int>(0);
  final combo = ValueNotifier<int>(0);
  final state = ValueNotifier<TowerState>(TowerState.ready);

  final _rng = Random();
  final List<_Bar> bars = [];
  final List<_Debris> debris = [];
  final List<_Ring> rings = [];
  final List<_FloatText> texts = [];

  _Bar? moving;
  double _dir = 1;
  double _speed = 0;
  double camY = 0;
  double groundY = 0;
  double baseW = 0;
  double _overAt = 0;
  double _clock = 0;

  @override
  Color backgroundColor() => const Color(0xFFFFF3EE);

  @override
  Future<void> onLoad() async {
    add(_TowerRenderer(this));
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (bars.isEmpty && size.x > 0) _reset();
  }

  double barTop(int layer) => groundY - (layer + 1) * barH;

  void _reset() {
    groundY = size.y - 110;
    baseW = min(size.x * 0.62, 280);
    bars
      ..clear()
      ..add(_Bar((size.x - baseW) / 2, baseW, 0));
    debris.clear();
    rings.clear();
    texts.clear();
    camY = 0;
    score.value = 0;
    combo.value = 0;
    _spawnMoving();
  }

  void _spawnMoving() {
    final prev = bars.last;
    final layer = bars.length;
    final fromLeft = layer.isOdd;
    _dir = fromLeft ? 1 : -1;
    final x = fromLeft ? -prev.w * 0.2 : size.x - prev.w * 0.8;
    moving = _Bar(x, prev.w, layer);
    final widthScale = (size.x / 400).clamp(0.8, 1.6);
    _speed = min(150 + layer * 7.0, 480) * widthScale;
  }

  /// Single input for the whole game.
  void tap() {
    switch (state.value) {
      case TowerState.ready:
        state.value = TowerState.playing;
        HapticFeedback.selectionClick();
      case TowerState.playing:
        _place();
      case TowerState.over:
        if (_clock - _overAt > 0.6) {
          _reset();
          state.value = TowerState.playing;
        }
    }
  }

  void _place() {
    final m = moving;
    if (m == null) return;
    final prev = bars.last;
    final left = max(m.x, prev.x);
    final right = min(m.x + m.w, prev.x + prev.w);
    final overlap = right - left;
    final y = barTop(m.layer);

    if (overlap <= 2) {
      debris.add(_Debris(m.x, y, m.w, m.layer, _dir * 60));
      moving = null;
      _gameOver();
      return;
    }

    final tolerance = max(4.0, prev.w * 0.035);
    if ((m.x - prev.x).abs() <= tolerance) {
      // Perfect drop.
      m.x = prev.x;
      m.w = prev.w;
      combo.value += 1;
      var label = 'عالی!';
      if (combo.value >= 3 && m.w < baseW) {
        final grown = min(baseW, m.w + 14);
        m.x = (m.x - (grown - m.w) / 2).clamp(0.0, size.x - grown);
        m.w = grown;
        label = 'عالی! بزرگ‌تر شد';
      }
      score.value += combo.value >= 2 ? 2 : 1;
      rings.add(_Ring(Offset(m.x + m.w / 2, y + barH / 2), m.w));
      texts.add(_FloatText(combo.value > 1 ? '$label ×${fa(combo.value)}' : label, Offset(m.x + m.w / 2, y - 6), Brand.gold));
      HapticFeedback.mediumImpact();
    } else {
      // Cut the overhang.
      if (m.x < prev.x) {
        debris.add(_Debris(m.x, y, prev.x - m.x, m.layer, -40));
      } else {
        debris.add(_Debris(prev.x + prev.w, y, (m.x + m.w) - (prev.x + prev.w), m.layer, 40));
      }
      m.x = left;
      m.w = overlap;
      combo.value = 0;
      score.value += 1;
      HapticFeedback.lightImpact();
    }
    bars.add(m);
    if (bars.length % 8 == 1 && bars.length > 1) {
      texts.add(_FloatText('شکلات ${_paletteFor(bars.length).name}!', Offset(size.x / 2, y - 40), Colors.white));
    }
    _spawnMoving();
  }

  Future<void> _gameOver() async {
    state.value = TowerState.over;
    _overAt = _clock;
    HapticFeedback.heavyImpact();
    await GameStats.submit('choco_tower', score.value);
    await GameStats.addCoins(score.value ~/ 3);
  }

  int get coinsEarned => score.value ~/ 3;

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    if (size.x <= 0) return;

    final m = moving;
    if (m != null && state.value == TowerState.playing) {
      m.x += _dir * _speed * dt;
      if (m.x <= -m.w * 0.25) {
        m.x = -m.w * 0.25;
        _dir = 1;
      } else if (m.x + m.w >= size.x + m.w * 0.25) {
        m.x = size.x + m.w * 0.25 - m.w;
        _dir = -1;
      }
    }

    // Camera follows the top of the tower.
    final topLayer = moving?.layer ?? bars.length;
    final target = max(0.0, size.y * 0.42 - barTop(topLayer));
    camY += (target - camY) * min(1.0, dt * 5);

    for (final d in debris) {
      d.vy += 1400 * dt;
      d.y += d.vy * dt;
      d.x += d.vx * dt;
      d.rot += d.vr * dt;
    }
    debris.removeWhere((d) => d.y + camY > size.y + 200);
    for (final r in rings) {
      r.t += dt * 2.2;
    }
    rings.removeWhere((r) => r.t >= 1);
    for (final t in texts) {
      t.t += dt * 0.9;
      t.pos = t.pos.translate(0, -40 * dt);
    }
    texts.removeWhere((t) => t.t >= 1);
  }
}

class _TowerRenderer extends Component {
  _TowerRenderer(this.owner);

  final ChocoTowerGame owner;
  final Map<String, TextPainter> _textCache = {};

  TextPainter _text(String s, double size, Color color, {FontWeight weight = FontWeight.w900}) {
    final key = '$s|$size|$color|${weight.index}';
    return _textCache.putIfAbsent(key, () {
      return TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(fontFamily: 'Vazirmatn', fontSize: size, color: color, fontWeight: weight),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
    });
  }

  @override
  void render(Canvas canvas) {
    final g = owner;
    final s = g.size;
    if (s.x <= 0) return;

    // Sky gets darker as the tower grows.
    final h = (g.score.value / 60).clamp(0.0, 1.0);
    final top = Color.lerp(const Color(0xFFFFE9E1), const Color(0xFF2A1240), h)!;
    final bottom = Color.lerp(const Color(0xFFFFF7F3), const Color(0xFF6B2D5C), h)!;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, s.x, s.y),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(Rect.fromLTWH(0, 0, s.x, s.y)),
    );
    if (h > 0.4) {
      final star = Paint()..color = Colors.white.withValues(alpha: (h - 0.4) * 1.2);
      for (var i = 0; i < 40; i++) {
        final x = (i * 97.0) % s.x;
        final y = ((i * 53.0) + g.camY * 0.15) % s.y;
        canvas.drawCircle(Offset(x, y), (i % 3) * 0.6 + 0.8, star);
      }
    }

    canvas.save();
    canvas.translate(0, g.camY);

    // Table / plate.
    final plate = RRect.fromRectAndRadius(
      Rect.fromLTWH(s.x * 0.08, g.groundY, s.x * 0.84, 18),
      const Radius.circular(9),
    );
    canvas.drawRRect(plate, Paint()..color = Brand.red);
    canvas.drawRect(Rect.fromLTWH(0, g.groundY + 18, s.x, 600), Paint()..color = const Color(0xFF7E1121));
    final logo = _text('شونیز پلاس', 15, Colors.white);
    logo.paint(canvas, Offset(s.x / 2 - logo.width / 2, g.groundY + 30));

    for (final b in g.bars.skip(1)) {
      _drawBar(canvas, b.x, g.barTop(b.layer), b.w, b.layer);
    }
    // Base bar (layer 0) is drawn last so it overlaps the plate nicely.
    if (g.bars.isNotEmpty) {
      final b = g.bars.first;
      _drawBar(canvas, b.x, g.barTop(0), b.w, 0);
    }
    final m = g.moving;
    if (m != null && g.state.value != TowerState.over) {
      _drawBar(canvas, m.x, g.barTop(m.layer), m.w, m.layer, shadow: true);
    }
    for (final d in g.debris) {
      canvas.save();
      canvas.translate(d.x + d.w / 2, d.y + ChocoTowerGame.barH / 2);
      canvas.rotate(d.rot);
      _drawBar(canvas, -d.w / 2, -ChocoTowerGame.barH / 2, d.w, d.layer);
      canvas.restore();
    }
    for (final r in g.rings) {
      final a = 1 - r.t;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: r.center,
            width: r.width + 40 * r.t,
            height: ChocoTowerGame.barH + 24 * r.t,
          ),
          const Radius.circular(10),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Brand.gold.withValues(alpha: a),
      );
    }
    for (final t in g.texts) {
      final tp = TextPainter(
        text: TextSpan(
          text: t.text,
          style: TextStyle(
            fontFamily: 'Vazirmatn',
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: t.color.withValues(alpha: 1 - t.t),
            shadows: [Shadow(color: Colors.black.withValues(alpha: 0.35 * (1 - t.t)), blurRadius: 4)],
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas, Offset(t.pos.dx - tp.width / 2, t.pos.dy - tp.height));
    }
    canvas.restore();
  }

  void _drawBar(Canvas canvas, double x, double y, double w, int layer, {bool shadow = false}) {
    if (w <= 0.5) return;
    final p = _paletteFor(layer);
    const h = ChocoTowerGame.barH;
    final rect = Rect.fromLTWH(x, y, w, h);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    if (shadow) {
      canvas.drawRRect(rr.shift(const Offset(0, 5)), Paint()..color = Colors.black.withValues(alpha: 0.12));
    }
    canvas.drawRRect(rr, Paint()..color = p.choco);
    canvas.save();
    canvas.clipRRect(rr);
    // Chocolate squares.
    final groove = Paint()
      ..color = p.dark
      ..strokeWidth = 2;
    final start = x - (x % 24);
    for (var gx = start; gx < x + w; gx += 24) {
      canvas.drawLine(Offset(gx, y), Offset(gx, y + h), groove);
    }
    canvas.drawLine(Offset(x, y + h / 2), Offset(x + w, y + h / 2), groove);
    canvas.drawRect(Rect.fromLTWH(x, y, w, 3), Paint()..color = p.light);
    // Shoniz wrapper band in the middle.
    final bandW = min(64.0, w * 0.42);
    if (bandW > 14) {
      final bx = x + w / 2 - bandW / 2;
      canvas.drawRect(Rect.fromLTWH(bx, y, bandW, h), Paint()..color = p.wrap);
      canvas.drawRect(Rect.fromLTWH(bx, y, bandW, 2), Paint()..color = Colors.white.withValues(alpha: 0.35));
      if (bandW >= 34) {
        final t = _text('S+', 14, p.wrapText);
        t.paint(canvas, Offset(bx + bandW / 2 - t.width / 2, y + h / 2 - t.height / 2));
      }
    }
    canvas.restore();
  }
}

class ChocoTowerScreen extends StatefulWidget {
  const ChocoTowerScreen({super.key});

  @override
  State<ChocoTowerScreen> createState() => _ChocoTowerScreenState();
}

class _ChocoTowerScreenState extends State<ChocoTowerScreen> {
  final _game = ChocoTowerGame();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFE9E1),
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => _game.tap(),
              child: GameWidget(game: _game),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton.filledTonal(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  Expanded(
                    child: IgnorePointer(
                      child: ValueListenableBuilder(
                      valueListenable: _game.score,
                      builder: (_, s, __) => Column(
                        children: [
                          Text(
                            fa(s),
                            style: TextStyle(
                              fontSize: 54,
                              fontWeight: FontWeight.w900,
                              color: s > 30 ? Colors.white : Brand.ink,
                              height: 1.1,
                            ),
                          ),
                          ValueListenableBuilder(
                            valueListenable: _game.combo,
                            builder: (_, c, __) => AnimatedOpacity(
                              opacity: c >= 2 ? 1 : 0,
                              duration: const Duration(milliseconds: 200),
                              child: Text(
                                'دقیق پشت سر هم ×${fa(c)}',
                                style: const TextStyle(color: Brand.gold, fontWeight: FontWeight.w900),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.emoji_events_rounded, size: 16, color: Brand.gold),
                        const SizedBox(width: 4),
                        ValueListenableBuilder(
                          valueListenable: _game.state,
                          builder: (_, __, ___) => Text(
                            fa(GameStats.best('choco_tower')),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          ValueListenableBuilder(
            valueListenable: _game.state,
            builder: (context, state, _) {
              if (state == TowerState.ready) {
                return IgnorePointer(
                  child: Align(
                    alignment: const Alignment(0, 0.25),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.touch_app_rounded, size: 56, color: Brand.red),
                        const SizedBox(height: 8),
                        const Text(
                          'برای شروع ضربه بزن',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Brand.ink),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'شکلات را دقیقاً روی قبلی بنداز تا برج بلندتر شود',
                          style: TextStyle(color: Brand.ink.withValues(alpha: 0.7)),
                        ),
                      ],
                    ),
                  ),
                );
              }
              if (state != TowerState.over) return const SizedBox.shrink();
              final best = GameStats.best('choco_tower');
              final record = _game.score.value > 0 && _game.score.value >= best;
              return IgnorePointer(
                child: Container(
                  color: Colors.black.withValues(alpha: 0.35),
                  alignment: Alignment.center,
                  child: Card(
                    margin: const EdgeInsets.all(36),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            record ? 'رکورد جدید! 🏆' : 'برج ریخت! 🍫',
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 12),
                          Text('${fa(_game.score.value)} طبقه',
                              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Brand.red)),
                          Text('بهترین: ${fa(best)}', style: const TextStyle(color: Brand.muted)),
                          const SizedBox(height: 8),
                          Text('+${fa(_game.coinsEarned)} سکه',
                              style: const TextStyle(color: Brand.gold, fontWeight: FontWeight.w800, fontSize: 16)),
                          const SizedBox(height: 18),
                          const Text('برای بازی دوباره ضربه بزن',
                              style: TextStyle(fontWeight: FontWeight.w700, color: Brand.ink)),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
