import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/format.dart';
import '../core/storage.dart';
import '../ui/widgets/fun.dart';
import 'progress.dart';

class GiftTheme {
  const GiftTheme(this.id, this.emoji, this.title, this.colors);

  final String id;
  final String emoji;
  final String title;
  final List<Color> colors;
}

const giftThemes = [
  GiftTheme('birthday', '🎂', 'تولدت مبارک', [Color(0xFFFF5C8A), Color(0xFFFF9F1C)]),
  GiftTheme('love', '❤️', 'دوستت دارم', [Color(0xFFE8354F), Color(0xFFA6192E)]),
  GiftTheme('thanks', '🙏', 'ممنونم ازت', [Color(0xFF2EC4A6), Color(0xFF3FA9F5)]),
  GiftTheme('congrats', '🎉', 'تبریک می‌گم', [Color(0xFF7B3FE4), Color(0xFFFF5C8A)]),
  GiftTheme('yalda', '🍉', 'یلدات مبارک', [Color(0xFFC0392B), Color(0xFF6A0F24)]),
  GiftTheme('just', '😊', 'همین‌طوری، برای لبخندت', [Color(0xFFFF9F1C), Color(0xFFF2B33D)]),
];

/// The "send as a gift" draft for the current cart (kept on the device).
/// It is attached to the order as a note so the shop can add a gift card.
class Gift extends ChangeNotifier {
  Gift._();
  static final Gift I = Gift._();

  bool enabled = false;
  String recipient = '';
  String message = '';
  String themeId = giftThemes.first.id;

  GiftTheme get theme => giftThemes.firstWhere((t) => t.id == themeId, orElse: () => giftThemes.first);

  void load() {
    final raw = Prefs.str('gift_draft');
    if (raw == null) return;
    try {
      final j = asMap(jsonDecode(raw));
      enabled = asBool(j['enabled']);
      recipient = asStr(j['recipient']);
      message = asStr(j['message']);
      themeId = asStr(j['theme']).isEmpty ? giftThemes.first.id : asStr(j['theme']);
    } catch (_) {}
  }

  Future<void> update({bool? enabled, String? recipient, String? message, String? themeId}) async {
    this.enabled = enabled ?? this.enabled;
    this.recipient = recipient ?? this.recipient;
    this.message = message ?? this.message;
    this.themeId = themeId ?? this.themeId;
    await Prefs.setStr(
      'gift_draft',
      jsonEncode({'enabled': this.enabled, 'recipient': this.recipient, 'message': this.message, 'theme': this.themeId}),
    );
    notifyListeners();
  }

  Future<void> clear() async {
    enabled = false;
    recipient = '';
    message = '';
    await Prefs.setStr('gift_draft', null);
    notifyListeners();
  }

  /// Order note text for the shop (gift card + recipient), followed by the user's own note.
  String orderNotes(String userNotes) {
    if (!enabled) return userNotes;
    final parts = <String>[
      '🎁 سفارش هدیه (از اپ)',
      'کارت هدیه: ${theme.emoji} ${theme.title}',
      if (recipient.trim().isNotEmpty) 'گیرنده: ${recipient.trim()}',
      if (message.trim().isNotEmpty) 'پیام کارت: ${message.trim()}',
      'لطفاً فاکتور قیمت داخل بسته قرار نگیرد.',
    ];
    final gift = parts.join('\n');
    return userNotes.trim().isEmpty ? gift : '$gift\n---\n${userNotes.trim()}';
  }

  // ---------------------------------------------------------------- orders

  static List<int> _ids(String key) =>
      ((jsonDecode(Prefs.str(key) ?? '[]') as List?) ?? const []).map((e) => asInt(e)).toList();

  static Future<void> _addId(String key, int id) async {
    final l = _ids(key)..add(id);
    await Prefs.setStr(key, jsonEncode(l.length > 200 ? l.sublist(l.length - 200) : l));
  }

  /// Call right after an order is created.
  Future<void> orderPlaced(int orderId) async {
    if (enabled) await _addId('gift_orders', orderId);
    await clear();
  }

  static bool isGiftOrder(int orderId) => _ids('gift_orders').contains(orderId);

  /// Rewards a successful order once (XP, missions, badges, celebration).
  static Future<void> rewardOrder(int orderId) async {
    if (_ids('rewarded_orders').contains(orderId)) return;
    await _addId('rewarded_orders', orderId);
    final gift = isGiftOrder(orderId);
    Progress.I.celebrations.value = Celebration(
      gift ? 'هدیه‌ات در راه است! 🎁' : 'سفارشت ثبت شد!',
      gift ? 'یک نفر قرار است حسابی خوشحال شود' : 'خوراکی‌های خوشمزه در راه است',
      emoji: gift ? '💝' : '🛍️',
      big: true,
    );
    await Progress.I.ordered(gift: gift);
  }
}

/// Card shown in the cart: turn "send as a gift" on and personalise the card.
class GiftCardEditor extends StatefulWidget {
  const GiftCardEditor({super.key});

  @override
  State<GiftCardEditor> createState() => _GiftCardEditorState();
}

class _GiftCardEditorState extends State<GiftCardEditor> {
  late final _recipient = TextEditingController(text: Gift.I.recipient);
  late final _message = TextEditingController(text: Gift.I.message);

  @override
  void dispose() {
    _recipient.dispose();
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Gift.I,
      builder: (context, _) {
        final g = Gift.I;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: g.enabled ? LinearGradient(colors: g.theme.colors) : null,
            color: g.enabled ? null : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: g.enabled ? null : Border.all(color: const Color(0xFFF3E6E0), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(g.enabled ? g.theme.emoji : '🎁', style: const TextStyle(fontSize: 30)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('ارسال به‌عنوان هدیه',
                            style: TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 15.5, color: g.enabled ? Colors.white : Brand.ink)),
                        Text('با کارت تبریک و بدون فاکتور قیمت',
                            style: TextStyle(fontSize: 12, color: g.enabled ? Colors.white70 : Brand.muted)),
                      ],
                    ),
                  ),
                  Switch(
                    value: g.enabled,
                    activeColor: Colors.white,
                    activeTrackColor: Colors.white38,
                    onChanged: (v) => g.update(enabled: v),
                  ),
                ],
              ),
              if (g.enabled) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final t in giftThemes)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: Bouncy(
                            onTap: () => g.update(themeId: t.id),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: t.id == g.themeId ? Colors.white : Colors.white24,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text('${t.emoji} ${t.title}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                    color: t.id == g.themeId ? g.theme.colors.last : Colors.white,
                                  )),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _recipient,
                  maxLength: 40,
                  onChanged: (v) => g.update(recipient: v),
                  decoration: const InputDecoration(
                    hintText: 'اسم گیرنده (مثلاً: مامان، سارا)',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _message,
                  maxLength: 160,
                  maxLines: 2,
                  onChanged: (v) => g.update(message: v),
                  decoration: const InputDecoration(
                    hintText: 'پیامت روی کارت هدیه…',
                    prefixIcon: Icon(Icons.edit_note_rounded),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 8),
                const Text('📍 در مرحله بعد، آدرس گیرنده را انتخاب یا اضافه کن.',
                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ],
          ),
        );
      },
    );
  }
}
