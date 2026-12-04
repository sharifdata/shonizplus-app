import 'package:flutter/material.dart';

class AppConfig {
  static const siteUrl = 'https://shonizplus.ir';
  static const apiBase = '$siteUrl/api/';
  static const appName = 'شونیز پلاس';

  /// Public page where friends can download the app (shared in invites).
  static const appDownloadUrl = 'https://github.com/sharifdata/shonizplus-app/releases';

  /// Catalog older than this is refreshed in the background when online.
  static const catalogMaxAge = Duration(minutes: 10);
}

class Brand {
  static const red = Color(0xFFA6192E);
  static const redDark = Color(0xFF7E1121);
  static const cream = Color(0xFFFFF6F2);
  static const ink = Color(0xFF222222);
  static const muted = Color(0xFF8C8C8C);
  static const success = Color(0xFF1E9E5A);
  static const gold = Color(0xFFF2B33D);
}
