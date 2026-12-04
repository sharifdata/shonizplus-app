import 'package:flutter/foundation.dart';

import '../core/storage.dart';
import '../play/progress.dart';

/// Offline best scores. Coins live in [Progress]; [coins] mirrors them for game screens.
class GameStats {
  static final coins = ValueNotifier<int>(0);

  static void load() {
    coins.value = Progress.I.coins;
    Progress.I.addListener(() => coins.value = Progress.I.coins);
  }

  static int best(String game) => Prefs.integer('best_$game');

  /// Returns true when this is a new record.
  static Future<bool> submit(String game, int score, {bool lowerIsBetter = false}) async {
    final old = best(game);
    final record = old == 0 || (lowerIsBetter ? score < old : score > old);
    if (record) await Prefs.setInt('best_$game', score);
    return record;
  }

  static Future<void> addCoins(int n) => Progress.I.addGameCoins(n);
}
