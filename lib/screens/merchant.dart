import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../api.dart';
import '../labels.dart';
import '../ui.dart';
import 'offer_form.dart';

/// Scan or type the card code, see who it is, record which offer was used.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, required this.currency});
  final String currency;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _code = TextEditingController();
  Map? _result;
  String? _refused;
  final _recorded = <int>{};
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _check(String code) async {
    if (_busy || code.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _result = null;
      _refused = null;
      _recorded.clear();
    });
    try {
      final r = await Api.post('/api/merchant/scan', {'code': code}) as Map;
      if (mounted) setState(() => _result = r);
      _code.clear();
    } on ApiError catch (e) {
      if (mounted) setState(() => _refused = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _camera() async {
    final code = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const _CameraPage()));
    if (code != null && mounted) await _check(code);
  }

  Future<void> _redeem(int offerId) async {
    await Api.post('/api/merchant/redeem', {'scanId': _result!['scanId'], 'offerId': offerId});
    if (mounted) setState(() => _recorded.add(offerId));
  }

  @override
  Widget build(BuildContext context) {
    final who = _result?['beneficiary'];
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: gold, padding: const EdgeInsets.all(18)),
          onPressed: _busy ? null : _camera,
          icon: const Icon(Icons.qr_code_scanner),
          label: Text(tr('امسح بطاقة المستفيد', 'Scan the card')),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _code,
                maxLength: 6,
                textDirection: TextDirection.ltr,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(labelText: tr('أو اكتب الرمز', 'Or type the code'), counterText: ''),
                onSubmitted: _check,
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: _busy ? null : () => _check(_code.text), child: Text(tr('تحقق', 'Check'))),
          ],
        ),
        const SizedBox(height: 16),
        if (_busy) const Center(child: CircularProgressIndicator()),
        if (_refused != null)
          Card(
            color: const Color(0xFFFBE9E7),
            child: ListTile(
              leading: const Icon(Icons.cancel, color: red),
              title: Text(_refused!),
            ),
          ),
        if (who != null) ...[
          Card(
            color: const Color(0xFFE6F2EE),
            child: ListTile(
              leading: const Icon(Icons.check_circle, color: green, size: 36),
              title: Text(
                '${tr('مستحق', 'Eligible')} ✓  ${who['name']}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                who['employee']
                    ? tr('موظف', 'Employee')
                    : '${tr('فرد عائلة', 'Family')} · ${relationName(who['relation'])} · ${who['employeeName']}',
              ),
            ),
          ),
          if ((_result!['offers'] as List).isEmpty)
            Text(tr('لا توجد عروض منشورة لمحلك', 'Your shop has no running offers')),
          for (final o in _result!['offers'] as List)
            Card(
              child: ListTile(
                title: Text('${o['title']}'),
                subtitle: Text(discountText(o['discountType'], o['discountValue'], widget.currency)),
                trailing: _recorded.contains(o['offerId'])
                    ? Pill(tr('انسجل', 'Recorded'), green)
                    : o['remainingToday'] == 0
                    ? Pill(tr('استُخدم اليوم', 'Used today'), amber)
                    : BusyButton(tr('تسجيل', 'Record'), () => _redeem(o['offerId'])),
              ),
            ),
        ],
      ],
    );
  }
}

/// Pops the first card code the camera reads.
class _CameraPage extends StatefulWidget {
  const _CameraPage();

  @override
  State<_CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<_CameraPage> {
  bool _done = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('وجّه الكاميرا على الرمز', 'Point at the code'))),
    body: MobileScanner(
      onDetect: (capture) {
        final value = capture.barcodes
            .map((b) => b.rawValue)
            .whereType<String>()
            .where((v) => v.startsWith('MZ|'))
            .firstOrNull;
        if (value == null || _done) return;
        _done = true;
        Navigator.pop(context, value);
      },
      errorBuilder: (context, error) => Center(
        child: Text(
          tr('تعذر فتح الكاميرا. اكتب الرمز يدوياً.', 'The camera is not available. Type the code.'),
          textAlign: TextAlign.center,
        ),
      ),
    ),
  );
}

class MyOffersScreen extends StatelessWidget {
  const MyOffersScreen({super.key, required this.currency});
  final String currency;

  @override
  Widget build(BuildContext context) => Loader<List>(
    load: () async => await Api.get('/api/merchant/offers') as List,
    builder: (context, offers, reload) => ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FilledButton.icon(
          onPressed: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => const OfferFormScreen()));
            await reload();
          },
          icon: const Icon(Icons.add),
          label: Text(tr('عرض جديد', 'New offer')),
        ),
        const SizedBox(height: 12),
        for (final o in offers)
          Card(
            child: ListTile(
              title: Text('${o['title']} · ${discountText(o['discountType'], o['discountValue'], currency)}'),
              subtitle: Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  switch (o['state']) {
                    'PUBLISHED' => Pill(tr('منشور', 'Published'), green),
                    'SCHEDULED' => Pill(tr('يبدأ لاحقاً', 'Scheduled'), amber),
                    'PENDING' => Pill(tr('بانتظار الموافقة', 'Pending'), amber),
                    'PAUSED' => Pill(tr('موقوف مؤقتاً', 'Paused'), red),
                    'EXPIRED' => Pill(tr('منتهي', 'Expired'), Colors.grey),
                    _ => Pill(tr('مرفوض', 'Rejected'), red),
                  },
                  if (o['editPending']) Pill(tr('تعديل بانتظار الموافقة', 'Change pending'), amber),
                  Text('${tr('لين', 'until')} ${formatDate(o['endsOn'])}'),
                  Text(tr('استخدامه: ${o['uses']}', 'Uses: ${o['uses']}'), style: const TextStyle(color: gold)),
                ],
              ),
              trailing: const Icon(Icons.edit),
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => OfferFormScreen(offer: o)));
                await reload();
              },
            ),
          ),
      ],
    ),
  );
}

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) => Loader<Map>(
    load: () async => await Api.get('/api/merchant/stats') as Map,
    builder: (context, data, _) {
      final offers = data['offers'] as List;
      final max = offers.fold<int>(1, (m, o) => o['total'] > m ? o['total'] : m);
      Widget kpi(String label, Object value) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text('$value', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
                Text(label),
              ],
            ),
          ),
        ),
      );
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              kpi(tr('استخدام إجمالي', 'Total uses'), data['total']),
              kpi(tr('هالأسبوع', 'This week'), data['week']),
            ],
          ),
          _DailyUses(data['days'] as List),
          for (final o in offers)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${o['title']} · ${o['total']}'),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(value: o['total'] / max, color: gold),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// Uses per day over the last week or month, today at the end of the reading direction.
class _DailyUses extends StatefulWidget {
  const _DailyUses(this.days);
  final List days;

  @override
  State<_DailyUses> createState() => _DailyUsesState();
}

class _DailyUsesState extends State<_DailyUses> {
  int _span = 30;

  @override
  Widget build(BuildContext context) {
    final days = widget.days.sublist(widget.days.length - _span);
    final max = days.fold<int>(1, (m, d) => d['uses'] > m ? d['uses'] : m);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr('الاستخدام اليومي', 'Daily uses'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                for (final (span, label) in [(7, tr('7 أيام', '7 days')), (30, tr('30 يوم', '30 days'))])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 6),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _span == span,
                      onSelected: (_) => setState(() => _span = span),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text('${tr('الأعلى في يوم', 'Busiest day')}: $max', style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 6),
            SizedBox(
              height: 130,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final d in days)
                    Expanded(
                      child: Tooltip(
                        message: '${formatDate(d['day'])}: ${d['uses']}',
                        child: Container(
                          height: 2 + 128 * (d['uses'] as int) / max,
                          margin: EdgeInsets.symmetric(horizontal: _span == 7 ? 6 : 1.5),
                          decoration: const BoxDecoration(
                            color: gold,
                            borderRadius: BorderRadius.vertical(top: Radius.circular(3)),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formatDate(days.first['day']), style: const TextStyle(fontSize: 11)),
                Text(formatDate(days.last['day']), style: const TextStyle(fontSize: 11)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context) => Loader<Map>(
    load: () async => await Api.get('/api/merchant') as Map,
    builder: (context, data, reload) {
      final m = data['merchant'] as Map;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(title: Text('${m['name']}'), subtitle: Text('${m['location']} · ${iso(m['licenseNo'])}')),
          ),
          _title(tr('الفروع', 'Branches'), () => _addBranch(context, data['branches'], reload)),
          for (final (i, b) in (data['branches'] as List).indexed)
            ListTile(
              title: Text('${b['name']}'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (!await confirm(context, tr('حذف الفرع ${b['name']}؟', 'Delete ${b['name']}?')) || !context.mounted) {
                    return;
                  }
                  await attempt(context, () => Api.put('/api/merchant/branches', [...data['branches']]..removeAt(i)));
                  await reload();
                },
              ),
            ),
          _title(tr('موظفو المحل (للمسح فقط)', 'Cashiers (scan only)'), () => _addCashier(context, reload)),
          for (final c in data['cashiers'] as List)
            ListTile(
              title: Text('${c['name']}'),
              subtitle: Text(iso(c['phone'])),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (!await confirm(context, tr('إزالة ${c['name']}؟', 'Remove ${c['name']}?')) || !context.mounted) {
                    return;
                  }
                  await attempt(context, () => Api.delete('/api/merchant/cashiers/${c['id']}'));
                  await reload();
                },
              ),
            ),
        ],
      );
    },
  );

  Widget _title(String text, VoidCallback onAdd) => Row(
    children: [
      Expanded(
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      IconButton(
        onPressed: onAdd,
        icon: const Icon(Icons.add_circle, color: navy),
      ),
    ],
  );

  Future<void> _ask(
    BuildContext context,
    String title,
    List<(TextEditingController, String)> fields,
    Future<void> Function() save,
  ) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (c, label) in fields)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: TextField(
                controller: c,
                decoration: InputDecoration(labelText: label),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء', 'Cancel'))),
        BusyButton(tr('حفظ', 'Save'), () async {
          await save();
          if (ctx.mounted) Navigator.pop(ctx);
        }),
      ],
    ),
  );

  Future<void> _addBranch(BuildContext context, List branches, Future<void> Function() reload) async {
    final name = TextEditingController(), address = TextEditingController();
    await _ask(
      context,
      tr('فرع جديد', 'New branch'),
      [(name, tr('اسم الفرع', 'Branch name')), (address, tr('العنوان', 'Address'))],
      () => Api.put('/api/merchant/branches', [
        ...branches,
        {'name': name.text, 'address': address.text},
      ]),
    );
    await reload();
  }

  Future<void> _addCashier(BuildContext context, Future<void> Function() reload) async {
    final name = TextEditingController(), phone = TextEditingController();
    await _ask(context, tr('موظف جديد', 'New cashier'), [
      (name, tr('الاسم', 'Name')),
      (phone, tr('رقم الهاتف', 'Phone')),
    ], () => Api.post('/api/merchant/cashiers', {'name': name.text, 'phone': phone.text}));
    await reload();
  }
}
