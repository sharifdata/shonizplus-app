import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../data/stores.dart';
import '../widgets/common.dart';

/// Login / sign-up with an SMS one-time code. Returns `true` on success.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.reason});

  final String? reason;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  bool _codeStep = false;
  bool _busy = false;
  String? _error;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  String get _cleanPhone {
    var p = en(_phone.text).replaceAll(RegExp(r'[^0-9]'), '');
    if (p.startsWith('98') && p.length == 12) p = '0${p.substring(2)}';
    if (p.length == 10 && p.startsWith('9')) p = '0$p';
    return p;
  }

  void _startCooldown(int seconds) {
    _timer?.cancel();
    setState(() => _cooldown = seconds > 0 ? seconds : 120);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  Future<void> _requestCode({bool resend = false}) async {
    final phone = _cleanPhone;
    if (!RegExp(r'^09\d{9}$').hasMatch(phone)) {
      setState(() => _error = 'شماره موبایل معتبر نیست (مثال: ۰۹۱۲۱۲۳۴۵۶۷)');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final cd = resend ? await auth.resendOtp(phone) : await auth.requestOtp(phone);
      if (!mounted) return;
      setState(() => _codeStep = true);
      _startCooldown(cd);
      if (resend) toast(context, 'کد جدید ارسال شد');
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (_busy) return;
    final code = en(_code.text).trim();
    if (code.length < 4) {
      setState(() => _error = 'کد تایید را کامل وارد کنید');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await auth.verify(_cleanPhone, code);
      if (!mounted) return;
      toast(context, 'خوش آمدید!');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ورود / ثبت‌نام')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 12),
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Image.asset('assets/images/mark.png', width: 88, height: 88),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _codeStep ? 'کد تایید را وارد کنید' : 'به شونیز پلاس خوش آمدید',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              _codeStep
                  ? 'کد ارسال‌شده به ${fa(_cleanPhone)} را وارد کنید.'
                  : (widget.reason ?? 'برای ورود یا ثبت‌نام، شماره موبایل خود را وارد کنید.'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Brand.muted, height: 1.7),
            ),
            const SizedBox(height: 28),
            if (!_codeStep)
              TextField(
                controller: _phone,
                autofocus: true,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                maxLength: 13,
                style: const TextStyle(fontSize: 20, letterSpacing: 2, fontWeight: FontWeight.w700),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩+]'))],
                decoration: const InputDecoration(
                  hintText: '09xxxxxxxxx',
                  counterText: '',
                  prefixIcon: Icon(Icons.phone_iphone_rounded),
                ),
                onSubmitted: (_) => _requestCode(),
              )
            else
              TextField(
                controller: _code,
                autofocus: true,
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                maxLength: 5,
                autofillHints: const [AutofillHints.oneTimeCode],
                style: const TextStyle(fontSize: 26, letterSpacing: 10, fontWeight: FontWeight.w800),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩]'))],
                decoration: const InputDecoration(hintText: '- - - - -', counterText: ''),
                onChanged: (v) {
                  if (en(v).length >= 5) _verify();
                },
                onSubmitted: (_) => _verify(),
              ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Brand.red)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : (_codeStep ? _verify : _requestCode),
              child: _busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                  : Text(_codeStep ? 'تایید و ورود' : 'دریافت کد تایید'),
            ),
            if (_codeStep) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: () => setState(() {
                      _codeStep = false;
                      _code.clear();
                      _error = null;
                    }),
                    child: const Text('ویرایش شماره'),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: _cooldown > 0 || _busy ? null : () => _requestCode(resend: true),
                    child: Text(_cooldown > 0 ? 'ارسال مجدد تا ${fa(_cooldown)} ثانیه' : 'ارسال مجدد کد'),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 24),
            const Text(
              'ورود شما به معنای پذیرش قوانین و حریم خصوصی شونیز پلاس است.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: Brand.muted),
            ),
          ],
        ),
      ),
    );
  }
}
