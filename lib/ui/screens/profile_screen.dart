import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/storage.dart';
import '../../data/models.dart';
import '../../data/stores.dart';
import '../../games/game_stats.dart';
import '../../play/share.dart';
import '../widgets/common.dart';
import '../widgets/player_card.dart';
import 'address_form_screen.dart';
import 'city_picker_screen.dart';
import 'inbox_screen.dart';
import 'leaderboard_screen.dart';
import 'player_screen.dart';
import 'login_screen.dart';
import 'orders_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('حساب کاربری')),
      body: ListenableBuilder(
        listenable: auth,
        builder: (context, _) => auth.loggedIn ? const _LoggedIn() : const _Guest(),
      ),
    );
  }
}

class _Guest extends StatelessWidget {
  const _Guest();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Icon(Icons.account_circle_outlined, size: 64, color: Brand.red),
                const SizedBox(height: 10),
                const Text('وارد حساب کاربری شوید', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                const Text(
                  'برای ثبت سفارش، پیگیری سفارش‌ها، کیف پول و امتیازهای باشگاه مشتریان وارد شوید.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Brand.muted, height: 1.7),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => push(context, const LoginScreen()),
                  child: const Text('ورود / ثبت‌نام'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const _CommonMenu(),
      ],
    );
  }
}

class _LoggedIn extends StatefulWidget {
  const _LoggedIn();

  @override
  State<_LoggedIn> createState() => _LoggedInState();
}

class _LoggedInState extends State<_LoggedIn> {
  Map<String, dynamic>? _club;
  int? _wallet;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = await LocalStore.get('user:club');
    final w = await LocalStore.get('user:wallet');
    if (mounted) {
      setState(() {
        if (c is Map) _club = asMap(c);
        if (w != null) _wallet = asInt(w);
      });
    }
    try {
      final club = asMap(await Api.I.get('club/membership/'));
      await LocalStore.put('user:club', club);
      if (mounted) setState(() => _club = club);
    } catch (_) {}
    try {
      final wallet = asInt(asMap(await Api.I.get('wallet/'))['balance']);
      await LocalStore.put('user:wallet', wallet);
      if (mounted) setState(() => _wallet = wallet);
    } catch (_) {}
    await auth.refreshProfile();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(colors: [Brand.red, Color(0xFFC8354B)]),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 26,
                      backgroundColor: Colors.white24,
                      child: Icon(Icons.person_rounded, color: Colors.white, size: 30),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(auth.displayName,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
                          Text(fa(auth.phone), style: const TextStyle(color: Colors.white70)),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () async {
                        await push(context, const EditProfileScreen());
                        if (mounted) setState(() {});
                      },
                      icon: const Icon(Icons.edit_outlined, color: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _Stat(
                        icon: Icons.workspace_premium_rounded,
                        label: 'سطح باشگاه',
                        value: _club == null ? '—' : (asStr(_club!['level']).isEmpty ? 'عضو' : asStr(_club!['level'])),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _Stat(
                        icon: Icons.stars_rounded,
                        label: 'امتیاز قابل استفاده',
                        value: _club == null ? '—' : fa(groupThousands(asInt(_club!['available_points']))),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: InkWell(
                        onTap: () => push(context, const WalletScreen()),
                        child: _Stat(
                          icon: Icons.account_balance_wallet_rounded,
                          label: 'کیف پول',
                          value: _wallet == null ? '—' : money(_wallet!),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                _Item(Icons.receipt_long_outlined, 'سفارش‌های من', () => push(context, const OrdersScreen())),
                _Item(Icons.location_on_outlined, 'آدرس‌های من', () => push(context, const AddressesScreen())),
                _Item(Icons.account_balance_wallet_outlined, 'کیف پول و تراکنش‌ها', () => push(context, const WalletScreen())),
                _Item(Icons.person_outline, 'ویرایش اطلاعات حساب', () => push(context, const EditProfileScreen())),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const _CommonMenu(),
          const SizedBox(height: 12),
          Card(
            child: _Item(Icons.logout_rounded, 'خروج از حساب', () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('خروج از حساب'),
                  content: const Text('از حساب کاربری خارج می‌شوید؟'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف')),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('خروج')),
                  ],
                ),
              );
              if (ok == true) await auth.logout();
            }, color: Brand.red),
          ),
        ],
      ),
    );
  }
}

class _CommonMenu extends StatelessWidget {
  const _CommonMenu();

  @override
  Widget build(BuildContext context) {
    final phones = asMapList(catalog.siteInfo['phones']);
    return Column(
      children: [
        const PlayerCard(),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              _Item(Icons.emoji_events_outlined, 'جدول قهرمانان', () => push(context, const LeaderboardScreen())),
              _Item(Icons.military_tech_outlined, 'نشان‌ها و مأموریت‌ها', () => push(context, const PlayerScreen())),
              _Item(Icons.person_add_alt_1_outlined, 'دعوت دوستان', () => shareInvite(context)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _commonCard(context, phones),
      ],
    );
  }

  Widget _commonCard(BuildContext context, List<Map<String, dynamic>> phones) {
    return Card(
      child: Column(
        children: [
          _Item(
            Icons.location_city_outlined,
            Prefs.city == null ? 'انتخاب شهر' : 'شهر: ${Prefs.city}',
            () => push(context, const CityPickerScreen()),
          ),
          _Item(Icons.notifications_none_rounded, 'اعلان‌ها', () => push(context, const InboxScreen())),
          ValueListenableBuilder(
            valueListenable: GameStats.coins,
            builder: (context, coins, _) => _Item(
              Icons.sports_esports_outlined,
              'سکه‌های بازی: ${fa(coins)}',
              () {
                shellTab.value = 2;
                Navigator.of(context).popUntil((r) => r.isFirst);
              },
            ),
          ),
          for (final p in phones)
            _Item(
              Icons.support_agent_rounded,
              'تماس با ${asStr(p['display']).isNotEmpty ? asStr(p['display']) : 'پشتیبانی'}: ${fa(asStr(p['number']))}',
              () => launchUrl(Uri.parse('tel:${asStr(p['number'])}')),
            ),
          _Item(
            Icons.language_rounded,
            'وب‌سایت شونیز پلاس',
            () => launchUrl(Uri.parse(AppConfig.siteUrl), mode: LaunchMode.externalApplication),
          ),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('شونیز پلاس • نسخه ۱.۰.۰', style: TextStyle(color: Brand.muted, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item(this.icon, this.title, this.onTap, {this.color});

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: color ?? Brand.ink),
      title: Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w500)),
      trailing: const Icon(Icons.chevron_left, color: Brand.muted),
      onTap: onTap,
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white, size: 20),
          const SizedBox(height: 6),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _first = TextEditingController(text: asStr(auth.user['first_name']));
  final _last = TextEditingController(text: asStr(auth.user['last_name']));
  final _email = TextEditingController(text: asStr(auth.user['email']));
  final _national = TextEditingController(text: asStr(auth.user['national_code']));
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_first, _last, _email, _national]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await auth.updateProfile({
        'first_name': _first.text.trim(),
        'last_name': _last.text.trim(),
        'email': _email.text.trim().isEmpty ? null : _email.text.trim(),
        'national_code': en(_national.text).trim().isEmpty ? null : en(_national.text).trim(),
      });
      if (!mounted) return;
      toast(context, 'اطلاعات ذخیره شد');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('اطلاعات حساب')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _first, decoration: const InputDecoration(labelText: 'نام')),
          const SizedBox(height: 12),
          TextField(controller: _last, decoration: const InputDecoration(labelText: 'نام خانوادگی')),
          const SizedBox(height: 12),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'ایمیل (اختیاری)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _national,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            maxLength: 10,
            decoration: const InputDecoration(labelText: 'کد ملی (اختیاری)', counterText: ''),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                : const Text('ذخیره'),
          ),
        ],
      ),
    );
  }
}

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  int? _balance;
  List<Map<String, dynamic>>? _tx;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final b = asInt(asMap(await Api.I.get('wallet/'))['balance']);
      final t = await Api.I.get('wallet/transactions/');
      if (!mounted) return;
      setState(() {
        _balance = b;
        _tx = t is List ? asMapList(t) : asMapList(asMap(t)['results']);
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('کیف پول')),
      body: _balance == null
          ? (_error == null
              ? const Center(child: CircularProgressIndicator())
              : EmptyState(icon: Icons.error_outline, title: 'خطا', message: _error, action: 'تلاش مجدد', onAction: _load))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(colors: [Brand.ink, Color(0xFF4A4A4A)]),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('موجودی کیف پول', style: TextStyle(color: Colors.white70)),
                        const SizedBox(height: 6),
                        Text(toman(_balance!),
                            style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        const Text('هنگام پرداخت سفارش می‌توانید از این موجودی استفاده کنید.',
                            style: TextStyle(color: Colors.white70, fontSize: 12)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('تراکنش‌ها', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 8),
                  if ((_tx ?? []).isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: Text('تراکنشی ثبت نشده است', style: TextStyle(color: Brand.muted))),
                    ),
                  for (final t in _tx ?? <Map<String, dynamic>>[])
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Icon(
                          asInt(t['amount']) >= 0 ? Icons.south_west_rounded : Icons.north_east_rounded,
                          color: asInt(t['amount']) >= 0 ? Brand.success : Brand.red,
                        ),
                        title: Text(asStr(t['reason']).isNotEmpty ? asStr(t['reason']) : asStr(t['kind'])),
                        subtitle: Text(fa(asStr(t['created_at']).split('T').first)),
                        trailing: Text(toman(asInt(t['amount'])), style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  List<Address>? _list;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await Api.I.get('addresses/');
      final list = data is List ? asMapList(data) : asMapList(asMap(data)['results']);
      if (mounted) setState(() => _list = list.map(Address.new).toList());
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _delete(Address a) async {
    try {
      await Api.I.delete('addresses/${a.id}/');
      await _load();
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    return Scaffold(
      appBar: AppBar(title: const Text('آدرس‌های من')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final a = await push<Address>(context, const AddressFormScreen());
          if (a != null) await _load();
        },
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('آدرس جدید'),
      ),
      body: list == null
          ? (_error == null
              ? const Center(child: CircularProgressIndicator())
              : EmptyState(icon: Icons.error_outline, title: 'خطا', message: _error, action: 'تلاش مجدد', onAction: _load))
          : list.isEmpty
              ? const EmptyState(icon: Icons.location_off_outlined, title: 'آدرسی ثبت نشده است')
              : ListView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                  children: [
                    for (final a in list)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: Icon(a.isDefault ? Icons.home_rounded : Icons.location_on_outlined, color: Brand.red),
                          title: Text(a.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(fa('${a.full}\nکد پستی: ${a.postalCode}'), style: const TextStyle(height: 1.7)),
                          isThreeLine: true,
                          onTap: () async {
                            final r = await push<Address>(context, AddressFormScreen(address: a));
                            if (r != null) await _load();
                          },
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _delete(a),
                          ),
                        ),
                      ),
                  ],
                ),
    );
  }
}
