import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../play/progress.dart';

/// Playful palette used across the app.
class Fun {
  static const pink = Color(0xFFFF5C8A);
  static const purple = Color(0xFF7B3FE4);
  static const mint = Color(0xFF2EC4A6);
  static const sky = Color(0xFF3FA9F5);
  static const orange = Color(0xFFFF9F1C);
  static const choco = Color(0xFF5D3A1A);
  static const bg = Color(0xFFFFF5F0);

  static const heroGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFFFF4D6D), Brand.red, Color(0xFF6A0F24)],
  );

  static const confettiColors = [Brand.red, Brand.gold, pink, purple, mint, sky, orange];
}

// ----------------------------------------------------------------- confetti

class _Piece {
  _Piece(Random r, Size s)
      : x = r.nextDouble() * s.width,
        y = -20 - r.nextDouble() * s.height * 0.3,
        vx = (r.nextDouble() - 0.5) * 160,
        vy = 180 + r.nextDouble() * 260,
        rot = r.nextDouble() * pi,
        vr = (r.nextDouble() - 0.5) * 10,
        w = 6 + r.nextDouble() * 7,
        h = 8 + r.nextDouble() * 10,
        color = Fun.confettiColors[r.nextInt(Fun.confettiColors.length)],
        circle = r.nextDouble() < 0.3;

  double x, y, vx, vy, rot, vr;
  final double w, h;
  final Color color;
  final bool circle;
}

/// Full-screen confetti burst (does not block touches).
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key, this.count = 90, this.duration = const Duration(milliseconds: 2600)});

  final int count;
  final Duration duration;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration)..forward();
  List<_Piece>? _pieces;
  Duration _last = Duration.zero;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) {
          final size = Size(box.maxWidth, box.maxHeight);
          _pieces ??= List.generate(widget.count, (_) => _Piece(Random(), size));
          return AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final now = widget.duration * _c.value;
              final dt = (now - _last).inMicroseconds / 1e6;
              _last = now;
              for (final p in _pieces!) {
                p.vy += 260 * dt;
                p.x += p.vx * dt;
                p.y += p.vy * dt;
                p.rot += p.vr * dt;
              }
              return CustomPaint(
                size: size,
                painter: _ConfettiPainter(_pieces!, 1 - Curves.easeIn.transform(_c.value)),
              );
            },
          );
        },
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.opacity);

  final List<_Piece> pieces;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in pieces) {
      final paint = Paint()..color = p.color.withValues(alpha: opacity.clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(p.x, p.y);
      canvas.rotate(p.rot);
      if (p.circle) {
        canvas.drawCircle(Offset.zero, p.w / 2, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: p.w, height: p.h), const Radius.circular(2)),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => true;
}

/// Wraps the whole app: shows confetti + a bouncy banner for every [Celebration].
class CelebrationHost extends StatefulWidget {
  const CelebrationHost({super.key, required this.child});

  final Widget child;

  @override
  State<CelebrationHost> createState() => _CelebrationHostState();
}

class _CelebrationHostState extends State<CelebrationHost> {
  Celebration? _current;
  int _burst = 0;

  @override
  void initState() {
    super.initState();
    Progress.I.celebrations.addListener(_onCelebration);
    // Something earned during startup (e.g. a streak badge) before this host existed.
    if (Progress.I.celebrations.value != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => Future<void>.delayed(const Duration(seconds: 2), _onCelebration));
    }
  }

  @override
  void dispose() {
    Progress.I.celebrations.removeListener(_onCelebration);
    super.dispose();
  }

  Future<void> _onCelebration() async {
    final c = Progress.I.celebrations.value;
    if (c == null) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _current = c;
      _burst++;
    });
    await Future<void>.delayed(Duration(milliseconds: c.big ? 3200 : 2400));
    if (!mounted) return;
    if (identical(_current, c)) setState(() => _current = null);
    if (identical(Progress.I.celebrations.value, c)) Progress.I.celebrations.value = null;
  }

  @override
  Widget build(BuildContext context) {
    final c = _current;
    return Stack(
      children: [
        widget.child,
        if (c != null && c.big) Positioned.fill(child: ConfettiBurst(key: ValueKey(_burst))),
        Positioned(
          left: 16,
          right: 16,
          top: MediaQuery.of(context).padding.top + 10,
          child: IgnorePointer(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 380),
              transitionBuilder: (child, a) => SlideTransition(
                position: Tween(begin: const Offset(0, -1.4), end: Offset.zero)
                    .animate(CurvedAnimation(parent: a, curve: Curves.elasticOut, reverseCurve: Curves.easeIn)),
                child: child,
              ),
              child: c == null
                  ? const SizedBox.shrink()
                  : Material(
                      key: ValueKey(_burst),
                      color: Colors.transparent,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          gradient: c.big ? Fun.heroGradient : const LinearGradient(colors: [Fun.purple, Fun.pink]),
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 8))],
                        ),
                        child: Row(
                          children: [
                            Text(c.emoji, style: const TextStyle(fontSize: 34)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(c.title,
                                      style: const TextStyle(
                                          fontFamily: 'Vazirmatn', color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15.5)),
                                  Text(c.subtitle,
                                      style: const TextStyle(fontFamily: 'Vazirmatn', color: Colors.white70, fontSize: 12.5)),
                                ],
                              ),
                            ),
                            if (c.coins > 0) CoinChip(c.coins, plus: true),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------- small pieces

class CoinChip extends StatelessWidget {
  const CoinChip(this.amount, {super.key, this.plus = false, this.dark = false});

  final int amount;
  final bool plus;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: dark ? Colors.black.withValues(alpha: 0.18) : Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CoinIcon(size: 18),
          const SizedBox(width: 4),
          Text('${plus ? '+' : ''}${fa(amount)}',
              style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontWeight: FontWeight.w900,
                  color: dark ? Colors.white : Brand.ink,
                  fontSize: 13.5)),
        ],
      ),
    );
  }
}

class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(colors: [Color(0xFFFFE08A), Brand.gold, Color(0xFFD68A00)]),
        border: Border.all(color: const Color(0xFFB87400), width: size * 0.06),
      ),
      alignment: Alignment.center,
      child: Text('S',
          style: TextStyle(fontSize: size * 0.55, fontWeight: FontWeight.w900, color: const Color(0xFF8A5600), height: 1)),
    );
  }
}

/// Scales down a little on press, like a game button.
class Bouncy extends StatefulWidget {
  const Bouncy({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<Bouncy> createState() => _BouncyState();
}

class _BouncyState extends State<Bouncy> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: _down ? 0.94 : 1,
        duration: const Duration(milliseconds: 110),
        child: widget.child,
      ),
    );
  }
}

/// Avatar = emoji in a colored circle.
const avatarChoices = ['🦊', '🐻', '🐼', '🐱', '🦄', '🐯', '🐸', '🐵', '🚀', '👑', '🍫', '🍪', '🍬', '🧁', '🎮', '⭐'];

class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar(this.avatar, {super.key, this.size = 48, this.ring = true});

  final String avatar;
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final emoji = avatar.isEmpty ? '🍫' : avatar;
    final color = Fun.confettiColors[emoji.codeUnits.fold<int>(0, (a, b) => a + b) % Fun.confettiColors.length];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.2),
        border: ring ? Border.all(color: Colors.white, width: size * 0.06) : null,
      ),
      alignment: Alignment.center,
      child: Text(emoji, style: TextStyle(fontSize: size * 0.52)),
    );
  }
}

class XpBar extends StatelessWidget {
  const XpBar({super.key, required this.value, this.height = 10, this.light = true});

  final double value;
  final double height;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: light ? Colors.white.withValues(alpha: 0.25) : const Color(0xFFF1E6E2),
        borderRadius: BorderRadius.circular(height),
      ),
      alignment: AlignmentDirectional.centerStart,
      child: FractionallySizedBox(
        widthFactor: value.clamp(0.02, 1.0),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFFFE08A), Brand.gold]),
            borderRadius: BorderRadius.circular(height),
            boxShadow: [BoxShadow(color: Brand.gold.withValues(alpha: 0.6), blurRadius: 6)],
          ),
        ),
      ),
    );
  }
}

/// Pulsing glow, used for things that are ready to claim.
class Pulse extends StatefulWidget {
  const Pulse({super.key, required this.child, this.active = true});

  final Widget child;
  final bool active;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => Transform.scale(scale: 1 + 0.07 * Curves.easeInOut.transform(_c.value), child: child),
      child: widget.child,
    );
  }
}
