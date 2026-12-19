import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import 'server.dart';
import 'shop_register.dart';

enum _Step { phone, code, choose, join, pending, suspended }

/// Phone, then the code. An unknown number can ask to join, or register a shop.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.onSignedIn});
  final VoidCallback onSignedIn;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  var _step = _Step.phone;
  bool _wantsShop = false;
  String _sentTo = '', _joinToken = '';
  String? _devCode;
  final _phone = TextEditingController(), _code = TextEditingController();
  final _name = TextEditingController(), _department = TextEditingController();

  @override
  void dispose() {
    for (final c in [_phone, _code, _name, _department]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send({required bool shop}) async {
    final r = await Api.post('/api/auth/otp/request', {'phone': _phone.text});
    setState(() {
      _wantsShop = shop;
      _sentTo = r['phone'];
      _devCode = r['devCode'];
      _code.clear();
      _step = _Step.code;
    });
  }

  Future<void> _verify() async {
    final r = await Api.post('/api/auth/otp/verify', {'phone': _sentTo, 'code': _code.text});
    switch (r['status']) {
      case 'SIGNED_IN':
        await Api.signedIn(r['token']);
        widget.onSignedIn();
      case 'JOIN_REQUIRED':
        _joinToken = r['joinToken'];
        setState(() => _step = _Step.choose);
        if (_wantsShop) _openShopForm();
      case 'PENDING':
        setState(() => _step = _Step.pending);
      case 'SUSPENDED':
        setState(() => _step = _Step.suspended);
    }
  }

  Future<void> _openShopForm() async {
    final sent = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => ShopRegisterScreen(joinToken: _joinToken)),
    );
    if (sent == true && mounted) setState(() => _step = _Step.pending);
  }

  List<Widget> get _content => switch (_step) {
    _Step.phone => [
      Text(tr('هلا بك في مزايا', 'Welcome to Mazaya'), style: Theme.of(context).textTheme.titleLarge),
      Text(tr('عروض وخصومات لك ولأهلك، في مكان واحد.', 'Offers for you and your family, in one place.')),
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        textDirection: TextDirection.ltr,
        decoration: InputDecoration(labelText: tr('رقم الهاتف', 'Phone number'), hintText: '05XXXXXXXX'),
      ),
      BusyButton(tr('أرسل رمز التحقق', 'Send the code'), () => _send(shop: false)),
      OutlinedButton.icon(
        onPressed: () => attempt(context, () => _send(shop: true)),
        icon: const Icon(Icons.storefront),
        label: Text(tr('سجّل كتاجر', 'Register as a merchant')),
      ),
      TextButton(
        onPressed: () => language.value = isArabic ? 'en' : 'ar',
        child: Text(isArabic ? 'English' : 'العربية'),
      ),
    ],
    _Step.code => [
      Text(tr('رمز التحقق', 'Verification code'), style: Theme.of(context).textTheme.titleLarge),
      Text('${tr('أرسلنا رمزاً من 4 أرقام إلى', 'We sent a 4-digit code to')} ${iso(_sentTo)}'),
      if (_devCode != null) Pill('${tr('وضع التطوير، الرمز', 'Development mode, code')}: $_devCode', amber),
      TextField(
        controller: _code,
        autofocus: true,
        maxLength: 4,
        keyboardType: TextInputType.number,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 28, letterSpacing: 12),
      ),
      BusyButton(tr('دخول', 'Sign in'), _verify),
    ],
    _Step.choose => [
      Text(tr('رقمك غير مسجل عندنا', 'Your number is not on the list'), style: Theme.of(context).textTheme.titleLarge),
      FilledButton(
        onPressed: () => setState(() => _step = _Step.join),
        child: Text(tr('أنا موظف، أرسل طلب انضمام', 'I am an employee, ask to join')),
      ),
      OutlinedButton(
        onPressed: _openShopForm,
        child: Text(tr('أنا تاجر، سجّل محلي', 'I am a merchant, register my shop')),
      ),
    ],
    _Step.join => [
      Text(tr('طلب انضمام', 'Join request'), style: Theme.of(context).textTheme.titleLarge),
      TextField(
        controller: _name,
        decoration: InputDecoration(labelText: tr('الاسم الكامل', 'Full name')),
      ),
      TextField(
        controller: _department,
        decoration: InputDecoration(labelText: tr('جهة العمل أو القسم', 'Employer or department')),
      ),
      BusyButton(tr('إرسال الطلب', 'Send'), () async {
        await Api.post('/api/auth/join', {'joinToken': _joinToken, 'name': _name.text, 'department': _department.text});
        setState(() => _step = _Step.pending);
      }),
    ],
    _Step.pending => [
      const Icon(Icons.hourglass_top, size: 56, color: gold),
      Text(
        tr('طلبك عند الإدارة', 'Your request is with the admin'),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      Text(
        tr('بعد الموافقة تقدر تدخل برقمك مباشرة.', 'Once approved, sign in with your number.'),
        textAlign: TextAlign.center,
      ),
    ],
    _Step.suspended => [
      const Icon(Icons.block, size: 56, color: red),
      Text(
        tr('الحساب موقوف. تواصل مع الإدارة.', 'This account is suspended. Contact the admin.'),
        textAlign: TextAlign.center,
      ),
    ],
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListView(
      padding: EdgeInsets.zero,
      children: [
        ServerTaps(
          child: Container(
            height: 220,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF1F6670), navy],
              ),
            ),
            child: const Text(
              'مزايا',
              style: TextStyle(color: sand, fontSize: 56, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final w in _content) Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: w),
              if (_step != _Step.phone)
                TextButton(
                  onPressed: () => setState(() => _step = _Step.phone),
                  child: Text(tr('تغيير الرقم', 'Use another number')),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
