import 'dart:convert';

import 'package:path/path.dart' as pathlib;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

/// Small settings (tokens, selected city, game stats).
class Prefs {
  static late SharedPreferences _p;

  static Future<void> init() async {
    _p = await SharedPreferences.getInstance();
  }

  static String? str(String k) => _p.getString(k);
  static Future<void> setStr(String k, String? v) async {
    if (v == null || v.isEmpty) {
      await _p.remove(k);
    } else {
      await _p.setString(k, v);
    }
  }

  static int integer(String k, [int def = 0]) => _p.getInt(k) ?? def;
  static Future<void> setInt(String k, int v) => _p.setInt(k, v);
  static bool flag(String k) => _p.getBool(k) ?? false;
  static Future<void> setFlag(String k, bool v) => _p.setBool(k, v);
  static Future<void> remove(String k) => _p.remove(k);

  static String? get access => str('access');
  static String? get refresh => str('refresh');
  static String? get cartKey => str('cart_key');
  static String? get city => str('city');
  static String? get warehouseCode => str('warehouse_code');
  static String? get warehouseName => str('warehouse_name');
}

/// Offline cache: JSON documents in SQLite (catalog, product details, cart, orders...).
class LocalStore {
  static Database? _db;

  static Future<void> init() async {
    final dir = await getDatabasesPath();
    _db = await openDatabase(
      pathlib.join(dir, 'shonizplus.db'),
      version: 1,
      onCreate: (db, v) async {
        await db.execute(
          'CREATE TABLE kv (k TEXT PRIMARY KEY, v TEXT NOT NULL, t INTEGER NOT NULL)',
        );
      },
    );
  }

  static Future<void> put(String key, Object? value) async {
    await _db!.insert(
      'kv',
      {'k': key, 'v': jsonEncode(value), 't': DateTime.now().millisecondsSinceEpoch},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<dynamic> get(String key) async {
    final rows = await _db!.query('kv', where: 'k = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    try {
      return jsonDecode(rows.first['v'] as String);
    } catch (_) {
      return null;
    }
  }

  static Future<DateTime?> savedAt(String key) async {
    final rows = await _db!.query('kv', columns: ['t'], where: 'k = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return DateTime.fromMillisecondsSinceEpoch(rows.first['t'] as int);
  }

  static Future<void> remove(String key) async {
    await _db!.delete('kv', where: 'k = ?', whereArgs: [key]);
  }

  static Future<void> removePrefix(String prefix) async {
    await _db!.delete('kv', where: 'k LIKE ?', whereArgs: ['$prefix%']);
  }
}
