const _en = '0123456789';
const _fa = '۰۱۲۳۴۵۶۷۸۹';
const _ar = '٠١٢٣٤٥٦٧٨٩';

/// Latin digits -> Persian digits.
String fa(Object? value) {
  final s = value?.toString() ?? '';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = _en.indexOf(ch);
    b.write(i >= 0 ? _fa[i] : ch);
  }
  return b.toString();
}

/// Persian/Arabic digits -> Latin digits (for anything sent to the API).
String en(String s) {
  final b = StringBuffer();
  for (final ch in s.split('')) {
    var i = _fa.indexOf(ch);
    if (i < 0) i = _ar.indexOf(ch);
    b.write(i >= 0 ? _en[i] : ch);
  }
  return b.toString();
}

String groupThousands(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('٬');
    b.write(s[i]);
  }
  return '${n < 0 ? '-' : ''}$b';
}

/// 720000 -> "۷۲۰٬۰۰۰"
String money(int n) => fa(groupThousands(n));

/// 720000 -> "۷۲۰٬۰۰۰ تومان"
String toman(int n) => '${money(n)} تومان';

String normalizeFa(String s) => en(s)
    .replaceAll('ي', 'ی')
    .replaceAll('ك', 'ک')
    .replaceAll('ة', 'ه')
    .replaceAll('‌', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .toLowerCase()
    .trim();

String stripHtml(String? s) => (s ?? '')
    .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'<[^>]*>'), '')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&zwnj;', '‌')
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll(RegExp(r'[ \t]+'), ' ')
    .replaceAll(RegExp(r'\n\s*\n+'), '\n')
    .trim();

int asInt(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? double.tryParse(v)?.toInt() ?? 0;
  return 0;
}

int? asIntOrNull(dynamic v) => v == null ? null : asInt(v);

double asDouble(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? 0;
  return 0;
}

String asStr(dynamic v) => v == null ? '' : v.toString();

bool asBool(dynamic v) => v == true || v == 1 || v == 'true';

List<Map<String, dynamic>> asMapList(dynamic v) {
  if (v is! List) return const [];
  return v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
}

Map<String, dynamic> asMap(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
