import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/storage.dart';

/// Something worth celebrating on screen (level up, badge, mission, record).
class Celebration {
  Celebration(this.title, this.subtitle, {this.emoji = '🎉', this.coins = 0, this.big = false});

  final String title;
  final String subtitle;
  final String emoji;
  final int coins;
  final bool big;
}

class Mission {
  const Mission(this.id, this.title, this.emoji, this.goal, this.rewardCoins, this.rewardXp, {this.weekly = false});

  final String id;
  final String title;
  final String emoji;
  final int goal;
  final int rewardCoins;
  final int rewardXp;
  final bool weekly;
}

class Achievement {
  const Achievement(this.id, this.title, this.description, this.emoji);

  final String id;
  final String title;
  final String description;
  final String emoji;
}

const missions = [
  Mission('play2', 'دو بار بازی کن', '🎮', 2, 15, 20),
  Mission('tower20', 'در برج شکلات به طبقه ۲۰ برس', '🍫', 1, 25, 30),
  Mission('cart', 'یک خوراکی به سبد اضافه کن', '🛒', 1, 10, 15),
  Mission('share', 'نتیجه یا دعوتت را به اشتراک بگذار', '📣', 1, 20, 25),
  Mission('gift', 'برای یک نفر هدیه بفرست', '🎁', 1, 80, 120, weekly: true),
  Mission('invite', 'سه بار دوستانت را دعوت کن', '💌', 3, 60, 80, weekly: true),
];

const achievements = [
  Achievement('first_game', 'اولین بازی', 'اولین بازی‌ات را انجام دادی', '🕹️'),
  Achievement('tower25', 'برج‌ساز', '۲۵ طبقه در برج شکلات', '🏗️'),
  Achievement('tower50', 'آسمان‌خراش شکلاتی', '۵۰ طبقه در برج شکلات', '🏙️'),
  Achievement('first_order', 'اولین خرید', 'اولین سفارشت را ثبت کردی', '🛍️'),
  Achievement('first_gift', 'خوشحال‌کننده', 'اولین هدیه‌ات را فرستادی', '💝'),
  Achievement('streak7', 'وفادار', '۷ روز پشت سر هم به شونیز سر زدی', '🔥'),
  Achievement('level5', 'حرفه‌ای', 'به سطح ۵ رسیدی', '⭐'),
  Achievement('sharer', 'سفیر شونیز', '۵ بار به اشتراک گذاشتی', '📢'),
];

const levelTitles = [
  'تازه‌وارد',
  'شکلات‌خور',
  'خوش‌سلیقه',
  'شیرین‌کام',
  'هدیه‌دهنده',
  'استاد شیرینی',
  'قهرمان شونیز',
  'افسانه شکلات',
];

/// Local player progress: XP/levels, coins, daily streak, daily chest,
/// missions and achievements. Works offline; stored on the device.
class Progress extends ChangeNotifier {
  Progress._();
  static final Progress I = Progress._();

  final celebrations = ValueNotifier<Celebration?>(null);

  int xp = 0;
  int coins = 0;
  int streak = 0;
  String lastVisit = '';
  String lastChest = '';
  int shares = 0;
  Set<String> unlocked = {};
  Map<String, int> missionCounts = {};
  Set<String> missionDone = {};
  String missionDay = '';
  String missionWeek = '';

  static String _day(DateTime d) => '${d.year}-${d.month}-${d.day}';
  static String _week(DateTime d) {
    // Iranian week starts on Saturday.
    final sat = d.subtract(Duration(days: (d.weekday - DateTime.saturday) % 7));
    return _day(sat);
  }

  void load() {
    final raw = Prefs.str('progress');
    if (raw != null) {
      try {
        final j = asMap(jsonDecode(raw));
        xp = asInt(j['xp']);
        coins = asInt(j['coins']);
        streak = asInt(j['streak']);
        lastVisit = asStr(j['lastVisit']);
        lastChest = asStr(j['lastChest']);
        shares = asInt(j['shares']);
        unlocked = ((j['unlocked'] as List?) ?? const []).map((e) => e.toString()).toSet();
        missionCounts = asMap(j['missionCounts']).map((k, v) => MapEntry(k, asInt(v)));
        missionDone = ((j['missionDone'] as List?) ?? const []).map((e) => e.toString()).toSet();
        missionDay = asStr(j['missionDay']);
        missionWeek = asStr(j['missionWeek']);
      } catch (_) {}
    } else {
      // Coins earned before the progress system existed.
      coins = Prefs.integer('game_coins');
    }
    _rollMissions();
  }

  Future<void> _save() async {
    await Prefs.setStr(
      'progress',
      jsonEncode({
        'xp': xp,
        'coins': coins,
        'streak': streak,
        'lastVisit': lastVisit,
        'lastChest': lastChest,
        'shares': shares,
        'unlocked': unlocked.toList(),
        'missionCounts': missionCounts,
        'missionDone': missionDone.toList(),
        'missionDay': missionDay,
        'missionWeek': missionWeek,
      }),
    );
    notifyListeners();
  }

  void _rollMissions() {
    final now = DateTime.now();
    final day = _day(now);
    final week = _week(now);
    if (missionDay != day) {
      for (final m in missions.where((m) => !m.weekly)) {
        missionCounts.remove(m.id);
        missionDone.remove(m.id);
      }
      missionDay = day;
    }
    if (missionWeek != week) {
      for (final m in missions.where((m) => m.weekly)) {
        missionCounts.remove(m.id);
        missionDone.remove(m.id);
      }
      missionWeek = week;
    }
  }

  // ------------------------------------------------------------------ levels

  static int xpForLevel(int level) => 60 * (level - 1) * level; // 1:0, 2:120, 3:360, 4:720...

  int get level {
    var l = 1;
    while (xp >= xpForLevel(l + 1)) {
      l++;
    }
    return l;
  }

  String get levelTitle => levelTitles[(level - 1).clamp(0, levelTitles.length - 1)];
  int get levelStartXp => xpForLevel(level);
  int get nextLevelXp => xpForLevel(level + 1);
  double get levelProgress => ((xp - levelStartXp) / (nextLevelXp - levelStartXp)).clamp(0.0, 1.0);

  void _addXp(int amount) {
    final before = level;
    xp += amount;
    if (level > before) {
      celebrations.value = Celebration(
        'سطح ${fa(level)}: $levelTitle',
        'تبریک! یک سطح بالاتر رفتی',
        emoji: '🆙',
        coins: 20 * level,
        big: true,
      );
      coins += 20 * level;
      if (level >= 5) _unlock('level5');
    }
  }

  void _unlock(String id) {
    if (unlocked.contains(id)) return;
    unlocked.add(id);
    final a = achievements.firstWhere((x) => x.id == id);
    coins += 30;
    celebrations.value = Celebration('نشان جدید: ${a.title}', a.description, emoji: a.emoji, coins: 30, big: true);
  }

  // ------------------------------------------------------------------ daily

  /// Call once at app start. Updates the visit streak (+XP).
  Future<void> dailyVisit() async {
    _rollMissions();
    final today = _day(DateTime.now());
    if (lastVisit == today) return;
    final yesterday = _day(DateTime.now().subtract(const Duration(days: 1)));
    streak = lastVisit == yesterday ? streak + 1 : 1;
    lastVisit = today;
    _addXp(10);
    if (streak >= 7) _unlock('streak7');
    await _save();
  }

  bool get chestReady => lastChest != _day(DateTime.now());
  int get chestCoins => 10 + 5 * streak.clamp(1, 7);

  Future<int> openChest() async {
    if (!chestReady) return 0;
    final amount = chestCoins;
    lastChest = _day(DateTime.now());
    coins += amount;
    _addXp(15);
    await _save();
    return amount;
  }

  // ------------------------------------------------------------------ missions

  int missionCount(String id) => missionCounts[id] ?? 0;
  bool missionComplete(String id) => missionDone.contains(id);

  void _bumpMission(String id, [int by = 1]) {
    _rollMissions();
    if (missionDone.contains(id)) return;
    final m = missions.firstWhere((x) => x.id == id);
    final n = (missionCounts[id] ?? 0) + by;
    missionCounts[id] = n;
    if (n >= m.goal) {
      missionDone.add(id);
      coins += m.rewardCoins;
      _addXp(m.rewardXp);
      celebrations.value ??= Celebration(
        'مأموریت انجام شد!',
        m.title,
        emoji: m.emoji,
        coins: m.rewardCoins,
      );
    }
  }

  // ------------------------------------------------------------------ events

  Future<void> gamePlayed(String game, int score) async {
    _bumpMission('play2');
    _addXp(8 + (score ~/ 10).clamp(0, 40));
    _unlock('first_game');
    if (game == 'choco_tower') {
      if (score >= 20) _bumpMission('tower20');
      if (score >= 25) _unlock('tower25');
      if (score >= 50) _unlock('tower50');
    }
    await _save();
  }

  Future<void> addGameCoins(int n) async {
    if (n <= 0) return;
    coins += n;
    await _save();
  }

  Future<void> addedToCart() async {
    _bumpMission('cart');
    await _save();
  }

  Future<void> shared({bool invite = false}) async {
    shares++;
    _bumpMission('share');
    if (invite) _bumpMission('invite');
    _addXp(10);
    if (shares >= 5) _unlock('sharer');
    await _save();
  }

  Future<void> ordered({required bool gift}) async {
    _addXp(gift ? 150 : 100);
    _unlock('first_order');
    if (gift) {
      _bumpMission('gift');
      _unlock('first_gift');
    }
    await _save();
  }
}
