import 'dart:math';

import '../core/api.dart';
import '../core/format.dart';
import '../core/storage.dart';
import '../data/stores.dart';

class LeaderEntry {
  LeaderEntry(Map<String, dynamic> j)
      : rank = asInt(j['rank']),
        name = asStr(j['name']),
        avatar = asStr(j['avatar']),
        score = asInt(j['score']),
        isMe = asBool(j['is_me']);

  final int rank;
  final String name;
  final String avatar;
  final int score;
  final bool isMe;
}

class Leaderboard {
  Leaderboard(Map<String, dynamic> j)
      : entries = asMapList(j['entries']).map(LeaderEntry.new).toList(),
        players = asInt(j['players']),
        myRank = asIntOrNull(asMap(j['me'])['rank']),
        myScore = asIntOrNull(asMap(j['me'])['score']);

  final List<LeaderEntry> entries;
  final int players;
  final int? myRank;
  final int? myScore;
}

class SubmitResult {
  SubmitResult(Map<String, dynamic> j)
      : best = asInt(j['best']),
        weekRank = asIntOrNull(j['week_rank']),
        allRank = asIntOrNull(j['all_rank']);

  final int best;
  final int? weekRank;
  final int? allRank;
}

class InviteInfo {
  InviteInfo(Map<String, dynamic> j)
      : code = asStr(j['code']),
        discountPercent = asInt(j['discount_percent']),
        minimumAmount = asInt(j['minimum_amount']),
        friendsJoined = asInt(j['friends_joined']);

  final String code;
  final int discountPercent;
  final int minimumAmount;
  final int friendsJoined;
}

/// `/api/play/*` on the Shoniz Plus server (leaderboards, scores, invite code).
///
/// When the server does not have these endpoints yet (404), the app keeps
/// working with local records only.
class PlayApi {
  static const leaderboardGames = {'choco_tower', 'snack_catch', 'quick_tap'};
  static final _rng = Random();

  static Future<Leaderboard> leaderboard(String game, {String period = 'week'}) async {
    final data = asMap(await Api.I.get('play/leaderboard/', query: {'game': game, 'period': period, 'limit': 50}));
    await LocalStore.put('play:lb:$game:$period', data);
    return Leaderboard(data);
  }

  static Future<Leaderboard?> cachedLeaderboard(String game, {String period = 'week'}) async {
    final c = await LocalStore.get('play:lb:$game:$period');
    return c is Map ? Leaderboard(asMap(c)) : null;
  }

  /// Submits a finished play. Offline plays are queued and sent later.
  static Future<SubmitResult?> submit(String game, int score) async {
    if (!leaderboardGames.contains(game) || score <= 0) return null;
    final playId = '${DateTime.now().microsecondsSinceEpoch}-${_rng.nextInt(1 << 30)}';
    final item = {'game': game, 'score': score, 'play_id': playId};
    if (!auth.loggedIn) {
      await _enqueue(item);
      return null;
    }
    try {
      final r = SubmitResult(asMap(await Api.I.post('play/scores/', item)));
      flushQueue();
      return r;
    } catch (e) {
      final ex = toApiException(e);
      if (ex.offline || (ex.status ?? 0) >= 500 || ex.status == 401) await _enqueue(item);
      return null;
    }
  }

  static Future<void> _enqueue(Map<String, dynamic> item) async {
    final q = asMapList(await LocalStore.get('play:queue'));
    q.add(item);
    // Keep only the best 30 pending plays.
    q.sort((a, b) => asInt(b['score']).compareTo(asInt(a['score'])));
    await LocalStore.put('play:queue', q.take(30).toList());
  }

  static bool _flushing = false;

  static Future<void> flushQueue() async {
    if (_flushing || !auth.loggedIn) return;
    _flushing = true;
    try {
      final q = asMapList(await LocalStore.get('play:queue'));
      final rest = <Map<String, dynamic>>[];
      for (final item in q) {
        try {
          await Api.I.post('play/scores/', item);
        } catch (e) {
          final ex = toApiException(e);
          if (ex.offline || (ex.status ?? 0) >= 500) rest.add(item);
        }
      }
      await LocalStore.put('play:queue', rest);
    } finally {
      _flushing = false;
    }
  }

  static Future<Map<String, dynamic>> me() async {
    final data = asMap(await Api.I.get('play/me/'));
    await LocalStore.put('user:play_me', data);
    return data;
  }

  static Future<Map<String, dynamic>?> cachedMe() async {
    final c = await LocalStore.get('user:play_me');
    return c is Map ? asMap(c) : null;
  }

  static Future<Map<String, dynamic>> updateMe({String? nickname, String? avatar}) async {
    final data = asMap(await Api.I.patch('play/me/', {
      if (nickname != null) 'nickname': nickname,
      if (avatar != null) 'avatar': avatar,
    }));
    await LocalStore.put('user:play_me', data);
    return data;
  }
}
