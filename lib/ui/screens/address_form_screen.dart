import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/stores.dart';
import '../widgets/common.dart';

/// Same province names as the backend (accounts/data.py).
const iranProvinces = [
  'آذربایجان شرقی', 'آذربایجان غربی', 'اردبیل', 'اصفهان', 'البرز', 'ایلام', 'بوشهر', 'تهران',
  'چهارمحال و بختیاری', 'خراسان جنوبی', 'خراسان رضوی', 'خراسان شمالی', 'خوزستان', 'زنجان',
  'سمنان', 'سیستان و بلوچستان', 'فارس', 'قزوین', 'قم', 'کردستان', 'کرمان', 'کرمانشاه',
  'کهگیلویه و بویراحمد', 'گلستان', 'گیلان', 'لرستان', 'مازندران', 'مرکزی', 'هرمزگان', 'همدان', 'یزد',
];

/// Create or edit an address. Pops with the saved [Address].
class AddressFormScreen extends StatefulWidget {
  const AddressFormScreen({super.key, this.address});

  final Address? address;

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _recipient = TextEditingController();
  final _street = TextEditingController();
  final _details = TextEditingController();
  final _postal = TextEditingController();
  final _phone = TextEditingController();
  final _cityText = TextEditingController();
  String? _province;
  String? _city;
  List<String> _cities = [];
  bool _loadingCities = false;
  bool _default = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final a = widget.address;
    if (a != null) {
      _name.text = a.name;
      _recipient.text = a.recipient;
      _street.text = a.street;
      _details.text = a.details;
      _postal.text = a.postalCode;
      _phone.text = a.phone;
      _province = iranProvinces.contains(a.state) ? a.state : null;
      _city = a.city;
      _cityText.text = a.city;
      _default = a.isDefault;
      if (_province != null) _loadCities(_province!, keepCity: true);
    } else {
      _recipient.text = '${asStr(auth.user['first_name'])} ${asStr(auth.user['last_name'])}'.trim();
      _phone.text = auth.phone;
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _recipient, _street, _details, _postal, _phone, _cityText]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCities(String province, {bool keepCity = false}) async {
    setState(() {
      _loadingCities = true;
      _cities = [];
      if (!keepCity) {
        _city = null;
        _cityText.clear();
      }
    });
    try {
      final data = asMap(await Api.I.get('cities/', query: {'province': province}));
      final list = (data['cities'] is List) ? (data['cities'] as List).map((e) => e.toString()).toList() : <String>[];
      if (mounted) setState(() => _cities = list);
    } catch (_) {
      // offline: the city can be typed by hand
    } finally {
      if (mounted) setState(() => _loadingCities = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final city = _cities.isNotEmpty ? _city : _cityText.text.trim();
    if (_province == null || city == null || city.isEmpty) {
      toast(context, 'استان و شهر را انتخاب کنید', error: true);
      return;
    }
    setState(() => _saving = true);
    final body = {
      'name': _name.text.trim(),
      'recipient_name': _recipient.text.trim(),
      'state': _province,
      'city': city,
      'street': _street.text.trim(),
      'address_details': _details.text.trim(),
      'postal_code': en(_postal.text).trim(),
      'phone_number': en(_phone.text).trim(),
      'is_default': _default,
    };
    try {
      final saved = widget.address == null
          ? await Api.I.post('addresses/', body)
          : await Api.I.patch('addresses/${widget.address!.id}/', body);
      if (!mounted) return;
      Navigator.of(context).pop(Address(asMap(saved)));
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.address == null ? 'آدرس جدید' : 'ویرایش آدرس')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'عنوان آدرس (مثلاً خانه، محل کار)'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _province,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'استان'),
              items: [for (final p in iranProvinces) DropdownMenuItem(value: p, child: Text(p))],
              onChanged: (v) {
                if (v == null) return;
                setState(() => _province = v);
                _loadCities(v);
              },
              validator: (v) => v == null ? 'استان را انتخاب کنید' : null,
            ),
            const SizedBox(height: 12),
            if (_loadingCities)
              const LinearProgressIndicator()
            else if (_cities.isNotEmpty)
              DropdownButtonFormField<String>(
                value: _cities.contains(_city) ? _city : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'شهر'),
                items: [for (final c in _cities) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (v) => setState(() => _city = v),
                validator: (v) => v == null ? 'شهر را انتخاب کنید' : null,
              )
            else
              TextFormField(
                controller: _cityText,
                enabled: _province != null,
                decoration: const InputDecoration(labelText: 'شهر'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'شهر را وارد کنید' : null,
              ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _street,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'آدرس پستی (خیابان، کوچه)'),
              validator: (v) => (v ?? '').trim().length < 5 ? 'آدرس را کامل وارد کنید' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _details,
              decoration: const InputDecoration(labelText: 'پلاک، واحد و جزئیات'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _postal,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              maxLength: 10,
              decoration: const InputDecoration(labelText: 'کد پستی ۱۰ رقمی', counterText: ''),
              validator: (v) => RegExp(r'^\d{10}$').hasMatch(en(v ?? '').trim()) ? null : 'کد پستی باید ۱۰ رقم باشد',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _recipient,
              decoration: const InputDecoration(labelText: 'نام تحویل‌گیرنده'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              maxLength: 11,
              decoration: const InputDecoration(labelText: 'شماره تماس تحویل‌گیرنده', counterText: ''),
              validator: (v) => RegExp(r'^0\d{10}$').hasMatch(en(v ?? '').trim()) ? null : 'شماره تماس ۱۱ رقمی وارد کنید',
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _default,
              onChanged: (v) => setState(() => _default = v ?? false),
              title: const Text('آدرس پیش‌فرض من باشد'),
              activeColor: Brand.red,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                  : const Text('ذخیره آدرس'),
            ),
          ],
        ),
      ),
    );
  }
}
