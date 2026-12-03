import 'package:flutter/foundation.dart';

import '../core/storage.dart';

/// Offline game progress: best scores and earned coins (stored on the device).
class GameStats {
  static final coins = ValueNotifier<int>(0);

  static void load() => coins.value = Prefs.integer('game_coins');

  static int best(String game) => Prefs.integer('best_$game');

  /// Returns true when this is a new record.
  static Future<bool> submit(String game, int score, {bool lowerIsBetter = false}) async {
    final old = best(game);
    final record = old == 0 || (lowerIsBetter ? score < old : score > old);
    if (record) await Prefs.setInt('best_$game', score);
    return record;
  }

  static Future<void> addCoins(int n) async {
    if (n <= 0) return;
    coins.value += n;
    await Prefs.setInt('game_coins', coins.value);
  }
}
