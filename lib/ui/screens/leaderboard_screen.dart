import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../data/stores.dart';
import '../../games/game_stats.dart';
import '../../play/play_api.dart';
import '../../play/share.dart';
import '../widgets/common.dart';
import '../widgets/fun.dart';
import '../widgets/player_card.dart';
import 'login_screen.dart';
import 'player_screen.dart';

const _games = ['choco_tower', 'snack_catch', 'quick_tap'];
const _gameEmoji = {'choco_tower': '🍫', 'snack_catch': '🧺', 'quick_tap': '👆'};

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key, this.initialGame = 'choco_tower'});

  final String initialGame;

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  late String _game = _games.contains(widget.initialGame) ? widget.initialGame : _games.first;
  String _period = 'week';
  Leaderboard? _board;
  bool _loading = true;
  bool _unavailable = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    auth.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    auth.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final game = _game;
    final period = _period;
    final cached = await PlayApi.cachedLeaderboard(game, period: period);
    if (!mounted || game != _game || period != _period) return;
    setState(() {
      _board = cached;
      _loading = true;
      _error = null;
    });
    try {
      final b = await PlayApi.leaderboard(game, period: period);
      if (!mounted || game != _game || period != _period) return;
      setState(() {
        _board = b;
        _unavailable = false;
      });
    } catch (e) {
      final ex = toApiException(e);
      if (!mounted) return;
      setState(() {
        if (ex.status == 404) _unavailable = true;
        _error = ex.offline ? 'آفلاین هستی؛ آخرین جدول ذخیره‌شده نمایش داده می‌شود.' : null;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _select({String? game, String? period}) {
    setState(() {
      _game = game ?? _game;
      _period = period ?? _period;
      _board = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF2A0A12),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF7B1427), Color(0xFF3A0B17), Color(0xFF1E060C)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _header(context),
              _gameTabs(),
              const SizedBox(height: 10),
              _periodToggle(),
              Expanded(child: _body()),
              _myBar(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          const Expanded(
            child: Text('🏆 جدول قهرمانان',
                style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
          ),
          IconButton(
            tooltip: 'دعوت دوستان',
            onPressed: () => shareInvite(context),
            icon: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _gameTabs() {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final g in _games)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Bouncy(
                onTap: () => _select(game: g),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: g == _game ? Brand.gold : Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Text('${_gameEmoji[g]} ${gameNames[g]}',
                      style: TextStyle(
                        color: g == _game ? Brand.ink : Colors.white,
                        fontWeight: FontWeight.w800,
                      )),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _periodToggle() {
    Widget item(String id, String label) => Expanded(
          child: GestureDetector(
            onTap: () => _select(period: id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _period == id ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(label,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: _period == id ? Brand.red : Colors.white70,
                  )),
            ),
          ),
        );
    return Container(
      height: 38,
      margin: const EdgeInsets.symmetric(horizontal: 60),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
      child: Row(children: [item('week', 'این هفته'), item('all', 'همیشه')]),
    );
  }

  Widget _body() {
    if (_unavailable && _board == null) {
      return _Message(
        emoji: '🚧',
        title: 'جدول آنلاین به‌زودی فعال می‌شود',
        text: 'رکوردهایت ذخیره شده‌اند و بعد از فعال شدن جدول، خودکار ثبت می‌شوند.\n'
            'رکورد فعلی تو: ${fa(GameStats.best(_game))}',
      );
    }
    final b = _board;
    if (b == null) {
      if (_loading) return const Center(child: CircularProgressIndicator(color: Colors.white));
      return _Message(
        emoji: '📡',
        title: 'جدول بارگذاری نشد',
        text: _error ?? 'اتصال اینترنت را بررسی کن.',
        action: 'تلاش دوباره',
        onAction: _load,
      );
    }
    if (b.entries.isEmpty) {
      return _Message(
        emoji: '🥇',
        title: 'هنوز کسی رکورد ثبت نکرده!',
        text: 'اولین نفر باش و اسمت را بالای جدول بنویس.',
        action: 'بزن بریم',
        onAction: () => Navigator.of(context).maybePop(),
      );
    }
    final top = b.entries.take(3).toList();
    final rest = b.entries.skip(3).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 12)),
            ),
          _Podium(top),
          const SizedBox(height: 10),
          Text('${fa(b.players)} بازیکن ${_period == 'week' ? 'این هفته' : ''}',
              textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 12)),
          const SizedBox(height: 10),
          for (final e in rest) _Row(e),
        ],
      ),
    );
  }

  Widget _myBar(BuildContext context) {
    final b = _board;
    String text;
    VoidCallback? onTap;
    if (!auth.loggedIn) {
      text = 'وارد شو تا اسمت در جدول ثبت شود';
      onTap = () => push(context, const LoginScreen());
    } else if (b?.myRank != null) {
      text = 'رتبه تو: ${fa(b!.myRank!)}  •  ${fa(b.myScore ?? 0)} امتیاز';
      onTap = () => push(context, const PlayerScreen());
    } else {
      text = 'هنوز در این جدول نیستی؛ یک دست بازی کن!';
      onTap = () => push(context, const PlayerScreen());
    }
    return Bouncy(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Fun.purple, Fun.pink]),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            PlayerAvatar(playerAvatar(), size: 40),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            ),
            const Icon(Icons.chevron_left_rounded, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium(this.top);

  final List<LeaderEntry> top;

  @override
  Widget build(BuildContext context) {
    LeaderEntry? at(int i) => i < top.length ? top[i] : null;
    // RTL row: first child is on the right. Order 2nd, 1st, 3rd visually.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: _Step(at(1), height: 92, medal: '🥈', color: const Color(0xFFB9C3CF))),
        Expanded(child: _Step(at(0), height: 124, medal: '🥇', color: Brand.gold, crown: true)),
        Expanded(child: _Step(at(2), height: 72, medal: '🥉', color: const Color(0xFFD08A57))),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.e, {required this.height, required this.medal, required this.color, this.crown = false});

  final LeaderEntry? e;
  final double height;
  final String medal;
  final Color color;
  final bool crown;

  @override
  Widget build(BuildContext context) {
    final e = this.e;
    return Column(
      children: [
        if (crown) const Text('👑', style: TextStyle(fontSize: 26)),
        if (e != null) ...[
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 16)],
            ),
            child: PlayerAvatar(e.avatar, size: crown ? 70 : 56),
          ),
          const SizedBox(height: 6),
          Text(e.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: e.isMe ? Brand.gold : Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
          Text(fa(e.score), style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12)),
        ],
        const SizedBox(height: 6),
        Container(
          height: height,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [color, color.withValues(alpha: 0.35)],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          alignment: Alignment.topCenter,
          padding: const EdgeInsets.only(top: 8),
          child: Text(medal, style: const TextStyle(fontSize: 30)),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.e);

  final LeaderEntry e;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: e.isMe ? Brand.gold.withValues(alpha: 0.22) : Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: e.isMe ? Border.all(color: Brand.gold, width: 1.5) : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(fa(e.rank),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w900)),
          ),
          const SizedBox(width: 6),
          PlayerAvatar(e.avatar, size: 38, ring: false),
          const SizedBox(width: 10),
          Expanded(
            child: Text(e.isMe ? '${e.name} (تو)' : e.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
          Text(fa(e.score), style: const TextStyle(color: Brand.gold, fontWeight: FontWeight.w900, fontSize: 16)),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.emoji, required this.title, required this.text, this.action, this.onAction});

  final String emoji;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 64)),
            const SizedBox(height: 10),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, height: 1.8)),
            if (action != null) ...[
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Brand.gold, foregroundColor: Brand.ink),
                onPressed: onAction,
                child: Text(action!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
