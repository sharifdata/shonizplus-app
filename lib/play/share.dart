import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/config.dart';
import '../core/format.dart';
import '../data/stores.dart';
import '../ui/widgets/common.dart';
import 'play_api.dart';
import 'progress.dart';

const gameNames = {
  'choco_tower': 'برج شکلات',
  'snack_catch': 'شکار خوراکی',
  'quick_tap': 'ضربه سریع',
  'memory': 'حافظه شونیز',
};

/// The user's invite code (their referral coupon), when logged in and the server supports it.
Future<String?> myInviteCode() async {
  if (!auth.loggedIn) return null;
  try {
    final me = await PlayApi.me();
    final code = InviteInfo(asMap(me['invite'])).code;
    return code.isEmpty ? null : code;
  } catch (_) {
    final cached = await PlayApi.cachedMe();
    final code = cached == null ? '' : InviteInfo(asMap(cached['invite'])).code;
    return code.isEmpty ? null : code;
  }
}

String inviteLine(String? code) => code == null
    ? 'اپ شونیز پلاس رو نصب کن: ${AppConfig.appDownloadUrl}'
    : 'با کد «$code» روی اولین خریدت از شونیز پلاس ۱۰٪ تخفیف بگیر 🎁\nنصب اپ: ${AppConfig.appDownloadUrl}';

/// Shows a share sheet with a branded result card (as an image) + challenge text.
Future<void> shareGameResult(BuildContext context, {required String game, required int score, int? rank}) async {
  final code = await myInviteCode();
  if (!context.mounted) return;
  final name = gameNames[game] ?? 'بازی';
  final unit = game == 'choco_tower' ? 'طبقه' : (game == 'memory' ? 'حرکت' : 'امتیاز');
  final text = '🍫 من در بازی «$name» شونیز پلاس ${fa(score)} $unit گرفتم'
      '${rank != null ? ' و رتبه ${fa(rank)} هفته شدم' : ''}!\n'
      'می‌تونی رکوردم رو بزنی؟ 😏\n${inviteLine(code)}';
  await _shareCard(
    context,
    text: text,
    card: _ResultCard(game: name, score: score, unit: unit, rank: rank),
  );
}

Future<void> shareInvite(BuildContext context) async {
  final code = await myInviteCode();
  if (!context.mounted) return;
  final text = '🎁 بیا با هم تو شونیز پلاس بازی کنیم و خوراکی‌های شونیز رو هدیه بدیم!\n${inviteLine(code)}';
  await _shareCard(context, text: text, card: _InviteCard(code: code), invite: true);
}

Future<void> _shareCard(BuildContext context, {required String text, required Widget card, bool invite = false}) async {
  final key = GlobalKey();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheet) => Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(sheet).padding.bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 16),
          RepaintBoundary(key: key, child: card),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () async {
                final file = await _capture(key);
                try {
                  if (file != null) {
                    await Share.shareXFiles([XFile(file.path, mimeType: 'image/png')], text: text);
                  } else {
                    await Share.share(text);
                  }
                  await Progress.I.shared(invite: invite);
                } catch (e) {
                  if (sheet.mounted) toast(sheet, 'اشتراک‌گذاری انجام نشد', error: true);
                }
                if (sheet.mounted) Navigator.of(sheet).pop();
              },
              icon: const Icon(Icons.share_rounded),
              label: const Text('ارسال برای دوستان و شبکه‌های اجتماعی'),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<File?> _capture(GlobalKey key) async {
  try {
    final boundary = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) return null;
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/shonizplus-share-${DateTime.now().millisecondsSinceEpoch}.png');
    await f.writeAsBytes(bytes.buffer.asUint8List());
    return f;
  } catch (_) {
    return null;
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.game, required this.score, required this.unit, this.rank});

  final String game;
  final int score;
  final String unit;
  final int? rank;

  @override
  Widget build(BuildContext context) {
    return _CardFrame(
      children: [
        Text('رکورد من در «$game»', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(fa(score), style: const TextStyle(color: Colors.white, fontSize: 64, fontWeight: FontWeight.w900, height: 1.1)),
        Text(unit, style: const TextStyle(color: Colors.white70, fontSize: 16)),
        if (rank != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(color: Brand.gold, borderRadius: BorderRadius.circular(20)),
            child: Text('🏆 رتبه ${fa(rank)} این هفته',
                style: const TextStyle(color: Brand.ink, fontWeight: FontWeight.w900)),
          ),
        ],
        const SizedBox(height: 12),
        const Text('می‌تونی رکوردم رو بزنی؟', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
      ],
    );
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard({this.code});

  final String? code;

  @override
  Widget build(BuildContext context) {
    return _CardFrame(
      children: [
        const Text('🎁', style: TextStyle(fontSize: 54)),
        const Text('دعوت به دنیای شونیز', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        const Text('بازی کن، جایزه ببر، هدیه بده', style: TextStyle(color: Colors.white70)),
        if (code != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(code!,
                textDirection: TextDirection.ltr,
                style: const TextStyle(color: Brand.red, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 3)),
          ),
          const SizedBox(height: 6),
          const Text('۱۰٪ تخفیف اولین خرید', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ],
      ],
    );
  }
}

class _CardFrame extends StatelessWidget {
  const _CardFrame({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFE8354F), Brand.red, Color(0xFF5B0E1A)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned(top: -6, left: -4, child: Text('🍬', style: TextStyle(fontSize: 30))),
          const Positioned(bottom: 30, left: 6, child: Text('🍫', style: TextStyle(fontSize: 26))),
          const Positioned(top: 30, right: -2, child: Text('⭐', style: TextStyle(fontSize: 22))),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...children,
                const SizedBox(height: 16),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image.asset('assets/images/mark.png', width: 22, height: 22),
                    ),
                    const SizedBox(width: 6),
                    const Text('شونیز پلاس', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
