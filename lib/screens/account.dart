import 'package:flutter/material.dart';

import '../api.dart';
import '../labels.dart';
import '../ui.dart';
import 'server.dart';
import 'shop_register.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key, required this.me});
  final Map me;

  /// The new number proves itself with a code, then the admin approves.
  Future<void> _changePhone(BuildContext context) async {
    final phone = TextEditingController(), code = TextEditingController();
    String? sentTo, devCode;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(tr('تغيير رقم الهاتف', 'Change phone number')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (sentTo == null)
                  TextField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(labelText: tr('الرقم الجديد', 'New number')),
                  )
                else ...[
                  Text('${tr('أدخل الرمز المرسل إلى', 'Enter the code sent to')} ${iso(sentTo)}'),
                  if (devCode != null) Pill('${tr('وضع التطوير', 'Development')}: $devCode', amber),
                  TextField(controller: code, keyboardType: TextInputType.number, maxLength: 4),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء', 'Cancel'))),
            BusyButton(
              sentTo == null ? tr('أرسل الرمز', 'Send code') : tr('إرسال للموافقة', 'Send for approval'),
              () async {
                if (sentTo == null) {
                  final r = await Api.post('/api/auth/otp/request', {'phone': phone.text});
                  setState(() {
                    sentTo = r['phone'];
                    devCode = r['devCode'];
                  });
                } else {
                  await Api.post('/api/me/phone-change', {'newPhone': sentTo, 'code': code.text});
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) showDone(context, tr('وصل طلبك للإدارة', 'Sent to the admin'));
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('حسابي', 'Account'))),
    body: ListView(
      children: [
        ServerTaps(child: _Header(me)),
        ListTile(
          leading: const Icon(Icons.phone),
          title: Text(tr('تغيير رقم الهاتف', 'Change phone number')),
          onTap: () => _changePhone(context),
        ),
        if (me['merchant'] != true && me['cashier'] != true)
          ListTile(
            leading: const Icon(Icons.storefront),
            title: Text(tr('سجّل كتاجر', 'Register as a merchant')),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopRegisterScreen())),
          ),
        ListTile(
          leading: const Icon(Icons.language),
          title: Text(isArabic ? 'English' : 'العربية'),
          onTap: () {
            Navigator.pop(context);
            language.value = isArabic ? 'en' : 'ar';
          },
        ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: Text(tr('خروج', 'Sign out')),
          onTap: () async {
            try {
              await Api.post('/api/auth/logout');
            } catch (_) {}
            await Api.clear();
          },
        ),
        const Padding(padding: EdgeInsets.all(16), child: VersionLabel()),
      ],
    ),
  );
}

/// Initial, name, what this person is here (and their shop), phone.
class _Header extends StatelessWidget {
  const _Header(this.me);
  final Map me;

  String get _role {
    if (me['employee'] == true) return tr('موظف', 'Employee');
    if (me['family'] == true) {
      final of = me['familyOf'];
      return '${tr('فرد عائلة', 'Family member')} · ${relationName(of?['relation'])}';
    }
    if (me['merchant'] == true) return tr('تاجر', 'Merchant');
    return me['cashier'] == true ? tr('موظف محل', 'Cashier') : '';
  }

  /// The shop's name, which only its owner may read; the header works without it.
  Future<String?> _shop() async {
    if (me['merchant'] != true) return null;
    try {
      return (await Api.get('/api/merchant'))['merchant']['name'] as String;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: navy,
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
    child: Column(
      children: [
        CircleAvatar(
          radius: 40,
          backgroundColor: sand,
          foregroundColor: navy,
          child: Text(
            '${me['name']}'.characters.first,
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '${me['name']}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
        ),
        FutureBuilder<String?>(
          future: _shop(),
          builder: (context, shop) => Text(
            [_role, if (shop.data != null) shop.data!].where((s) => s.isNotEmpty).join(' · '),
            textAlign: TextAlign.center,
            style: const TextStyle(color: sand),
          ),
        ),
        Text(iso(me['phone']), style: const TextStyle(color: Colors.white70)),
      ],
    ),
  );
}

class MyReportsScreen extends StatelessWidget {
  const MyReportsScreen({super.key});

  @override
  Widget build(BuildContext context) => Loader<List>(
    load: () async => await Api.get('/api/reports/mine') as List,
    builder: (context, items, _) => items.isEmpty
        ? empty(tr('ما عندك بلاغات', 'No reports'))
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final r in items)
                Card(
                  child: ListTile(
                    title: Text('${r['shop']} · ${r['title']}'),
                    subtitle: Text('${reportReason(r['reason'])} · ${formatDate(r['date'])}'),
                    trailing: r['status'] == 'HANDLED'
                        ? Pill(tr('تم التعامل معه', 'Handled'), green)
                        : Pill(tr('قيد المراجعة', 'Under review'), amber),
                  ),
                ),
            ],
          ),
  );
}
