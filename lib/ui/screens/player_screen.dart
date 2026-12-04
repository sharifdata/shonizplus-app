import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/storage.dart';
import '../../data/stores.dart';
import '../../play/play_api.dart';
import '../../play/progress.dart';
import '../../play/share.dart';
import '../widgets/common.dart';
import '../widgets/fun.dart';
import '../widgets/player_card.dart';
import 'leaderboard_screen.dart';
import 'login_screen.dart';

/// Pulls nickname/avatar from the server once (if the device has none yet).
Future<void> syncPlayerProfile() async {
  if (!auth.loggedIn) return;
  try {
    final me = await PlayApi.me();
    final nick = asStr(me['nickname']);
    final avatar = asStr(me['avatar']);
    if ((Prefs.str('nickname') ?? '').isEmpty && nick.isNotEmpty) await Prefs.setStr('nickname', nick);
    if ((Prefs.str('avatar') ?? '').isEmpty && avatar.isNotEmpty) await Prefs.setStr('avatar', avatar);
    final localNick = Prefs.str('nickname') ?? '';
    final localAvatar = Prefs.str('avatar') ?? '';
    if ((localNick.isNotEmpty && localNick != nick) || (localAvatar.isNotEmpty && localAvatar != avatar)) {
      await PlayApi.updateMe(
        nickname: localNick.isEmpty ? null : localNick,
        avatar: localAvatar.isEmpty ? null : localAvatar,
      );
    }
  } catch (_) {
    // Server without /api/play yet, or offline.
  }
}

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  InviteInfo? _invite;

  @override
  void initState() {
    super.initState();
    _loadInvite();
  }

  Future<void> _loadInvite() async {
    if (!auth.loggedIn) return;
    final cached = await PlayApi.cachedMe();
    if (cached != null && mounted) setState(() => _invite = InviteInfo(asMap(cached['invite'])));
    try {
      final me = await PlayApi.me();
      if (mounted) setState(() => _invite = InviteInfo(asMap(me['invite'])));
    } catch (_) {}
  }

  Future<void> _editProfile() async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ProfileSheet(),
    );
    if (changed == true && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Fun.bg,
      appBar: AppBar(
        title: const Text('پروفایل بازیکن'),
        backgroundColor: Fun.bg,
        actions: [
          IconButton(
            tooltip: 'جدول قهرمانان',
            onPressed: () => push(context, const LeaderboardScreen()),
            icon: const Text('🏆', style: TextStyle(fontSize: 22)),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Progress.I,
        builder: (context, _) {
          final p = Progress.I;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              Center(
                child: Bouncy(
                  onTap: _editProfile,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      PlayerAvatar(playerAvatar(), size: 104),
                      const Positioned(
                        bottom: 0,
                        left: 0,
                        child: CircleAvatar(
                          radius: 16,
                          backgroundColor: Brand.red,
                          child: Icon(Icons.edit_rounded, color: Colors.white, size: 16),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(playerName(),
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              Text('سطح ${fa(p.level)} • ${p.levelTitle}',
                  textAlign: TextAlign.center, style: const TextStyle(color: Brand.muted, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: XpBar(value: p.levelProgress, light: false, height: 12)),
                  const SizedBox(width: 8),
                  Text('${fa(p.nextLevelXp - p.xp)} XP تا سطح بعد',
                      style: const TextStyle(fontSize: 11.5, color: Brand.muted, fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _Stat('🪙', fa(p.coins), 'سکه'),
                  _Stat('🔥', fa(p.streak), 'روز پشت‌سرهم'),
                  _Stat('🏅', '${fa(p.unlocked.length)}/${fa(achievements.length)}', 'نشان'),
                ],
              ),
              const SizedBox(height: 18),
              _InviteCard(invite: _invite),
              const SizedBox(height: 22),
              const Text('🎯 مأموریت‌ها', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              for (final m in missions) _MissionTile(m),
              const SizedBox(height: 22),
              const Text('🏅 نشان‌ها', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.78,
                children: [for (final a in achievements) _Badge(a, unlocked: p.unlocked.contains(a.id))],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.emoji, this.value, this.label);

  final String emoji;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 22)),
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            Text(label, style: const TextStyle(fontSize: 11.5, color: Brand.muted)),
          ],
        ),
      ),
    );
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard({this.invite});

  final InviteInfo? invite;

  @override
  Widget build(BuildContext context) {
    final i = invite;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Fun.purple, Fun.pink]),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Text('💌', style: TextStyle(fontSize: 30)),
              SizedBox(width: 10),
              Expanded(
                child: Text('دوستانت را دعوت کن، با هم بازی کنید!',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15.5)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            i != null && i.code.isNotEmpty
                ? 'دوستت با کد تو ${fa(i.discountPercent)}٪ تخفیف اولین خرید می‌گیرد و تو هم سکه شوکو جایزه می‌گیری.'
                : 'لینک اپ را برای دوستانت بفرست و آن‌ها را به چالش بکش.',
            style: const TextStyle(color: Colors.white, height: 1.7, fontSize: 12.5),
          ),
          if (i != null && i.code.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: i.code));
                    toast(context, 'کد دعوت کپی شد');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(i.code,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(color: Fun.purple, fontWeight: FontWeight.w900, letterSpacing: 2)),
                      const SizedBox(width: 6),
                      const Icon(Icons.copy_rounded, size: 16, color: Fun.purple),
                    ]),
                  ),
                ),
                const Spacer(),
                Text('${fa(i.friendsJoined)} دوست خرید کردند',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
              ],
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Fun.purple),
              onPressed: () => auth.loggedIn || i != null
                  ? shareInvite(context)
                  : push(context, const LoginScreen(reason: 'برای گرفتن کد دعوت وارد شوید')),
              icon: const Icon(Icons.send_rounded),
              label: const Text('ارسال دعوت‌نامه', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ),
        ],
      ),
    );
  }
}

class _MissionTile extends StatelessWidget {
  const _MissionTile(this.m);

  final Mission m;

  @override
  Widget build(BuildContext context) {
    final p = Progress.I;
    final done = p.missionComplete(m.id);
    final count = p.missionCount(m.id).clamp(0, m.goal);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: done ? const Color(0xFFE8F8F1) : Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Text(m.emoji, style: const TextStyle(fontSize: 28)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: done ? 1 : count / m.goal,
                    minHeight: 6,
                    color: done ? Fun.mint : Brand.red,
                    backgroundColor: const Color(0xFFF3ECEA),
                  ),
                ),
                const SizedBox(height: 4),
                Text('${m.weekly ? 'هفتگی' : 'روزانه'} • ${fa(count)}/${fa(m.goal)} • +${fa(m.rewardXp)} XP',
                    style: const TextStyle(fontSize: 11, color: Brand.muted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          done ? const Icon(Icons.check_circle_rounded, color: Fun.mint, size: 28) : CoinChip(m.rewardCoins, plus: true),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.a, {required this.unlocked});

  final Achievement a;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: a.description,
      triggerMode: TooltipTriggerMode.tap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: unlocked ? Colors.white : const Color(0xFFF1E9E6),
          borderRadius: BorderRadius.circular(18),
          border: unlocked ? Border.all(color: Brand.gold, width: 2) : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Opacity(opacity: unlocked ? 1 : 0.3, child: Text(unlocked ? a.emoji : '🔒', style: const TextStyle(fontSize: 30))),
            const SizedBox(height: 4),
            Text(a.title,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: unlocked ? Brand.ink : Brand.muted)),
          ],
        ),
      ),
    );
  }
}

class _ProfileSheet extends StatefulWidget {
  const _ProfileSheet();

  @override
  State<_ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<_ProfileSheet> {
  late final _nick = TextEditingController(text: Prefs.str('nickname') ?? '');
  late String _avatar = playerAvatar();
  bool _saving = false;

  @override
  void dispose() {
    _nick.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final nick = _nick.text.trim();
    if (nick.isNotEmpty && nick.length < 2) {
      toast(context, 'نام بازیکن حداقل ۲ حرف باشد', error: true);
      return;
    }
    setState(() => _saving = true);
    await Prefs.setStr('nickname', nick);
    await Prefs.setStr('avatar', _avatar);
    if (auth.loggedIn) {
      try {
        await PlayApi.updateMe(nickname: nick, avatar: _avatar);
      } catch (e) {
        final ex = toApiException(e);
        if (ex.status == 400 && mounted) {
          setState(() => _saving = false);
          toast(context, ex.message, error: true);
          return;
        }
      }
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('آواتار و نام بازیکن', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              for (final a in avatarChoices)
                Bouncy(
                  onTap: () => setState(() => _avatar = a),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: a == _avatar ? Brand.red : Colors.transparent, width: 3),
                    ),
                    child: PlayerAvatar(a, size: 50, ring: false),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nick,
            maxLength: 24,
            decoration: const InputDecoration(
              labelText: 'نام بازیکن (در جدول قهرمانان نمایش داده می‌شود)',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('ذخیره'),
          ),
        ],
      ),
    );
  }
}
