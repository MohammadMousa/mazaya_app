import 'package:flutter/material.dart';

import '../api.dart';
import '../labels.dart';
import '../ui.dart';

class OfferFormScreen extends StatefulWidget {
  const OfferFormScreen({super.key, this.offer});
  final Map? offer;

  @override
  State<OfferFormScreen> createState() => _OfferFormScreenState();
}

class _OfferFormScreenState extends State<OfferFormScreen> {
  late final _title = TextEditingController(text: widget.offer?['title']);
  late final _value = TextEditingController(text: _number(widget.offer?['discountValue']));
  late final _terms = TextEditingController(text: widget.offer?['terms']);
  late final _perDay = TextEditingController(text: '${widget.offer?['perDay'] ?? ''}');
  late String _type = widget.offer?['discountType'] ?? 'PERCENT';
  late DateTime _from = _date(widget.offer?['startsOn']) ?? DateUtils.dateOnly(DateTime.now());
  late DateTime? _to = _date(widget.offer?['endsOn']);
  late final Set<int> _tabs = {...((widget.offer?['categoryIds'] as List?) ?? const []).cast<int>()};
  late int? _sub = widget.offer?['subcategoryId'];
  List? _categories;

  static String _number(Object? v) => v == null ? '' : (v is num && v == v.roundToDouble() ? '${v.toInt()}' : '$v');
  static DateTime? _date(Object? v) => v == null ? null : DateTime.parse('$v');
  static String? _day(DateTime? d) => d?.toIso8601String().substring(0, 10);

  @override
  void initState() {
    super.initState();
    Api.get('/api/categories')
        .then((all) {
          if (mounted) {
            setState(() {
              _categories = all as List;
              // a tab that ended or was hidden since cannot be sent again
              _tabs.removeWhere((id) => !_categories!.any((c) => c['id'] == id));
              if (!_categories!.any((c) => c['id'] == _sub)) _sub = null;
            });
          }
        })
        .catchError((Object e) {
          if (mounted) showError(context, e);
        });
  }

  @override
  void dispose() {
    for (final c in [_title, _value, _terms, _perDay]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final d = await showDatePicker(
      context: context,
      initialDate: (start ? _from : _to) ?? _from,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => start ? _from = d : _to = d);
  }

  Future<void> _save() async {
    final valued = _type == 'PERCENT' || _type == 'AMOUNT';
    final body = {
      'title': _title.text,
      'discountType': _type,
      'discountValue': valued ? num.tryParse(_value.text.trim()) : null,
      'terms': _terms.text,
      'startsOn': _day(_from),
      'endsOn': _day(_to),
      'categoryIds': _tabs.toList(),
      'subcategoryId': _sub,
      'perDay': _perDay.text.trim().isEmpty ? null : int.tryParse(_perDay.text.trim()) ?? 0,
    };
    final id = widget.offer?['id'];
    final saved = await (id == null ? Api.post('/api/merchant/offers', body) : Api.put('/api/merchant/offers/$id', body)) as Map;
    if (!mounted) return;
    showDone(
      context,
      saved['state'] == 'PENDING' || saved['editPending'] == true
          ? tr('وصل للإدارة للموافقة', 'Sent for approval')
          : tr('تم الحفظ', 'Saved'),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final all = _categories ?? const [];
    final tabs = all.where((c) => c['parentId'] == null).toList();
    final subs = all.where((c) => c['parentId'] != null && _tabs.contains(c['parentId'])).toList();
    final published = widget.offer != null && widget.offer!['state'] != 'PENDING' && widget.offer!['state'] != 'REJECTED';
    return Scaffold(
      appBar: AppBar(title: Text(widget.offer == null ? tr('عرض جديد', 'New offer') : tr('تعديل العرض', 'Edit offer'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          for (final w in [
            if (published)
              Text(
                tr(
                  'تمديد تاريخ الانتهاء يتطبق مباشرة. أي تعديل آخر يحتاج موافقة، ويبقى العرض الحالي ظاهراً.',
                  'A later end date applies at once. Other changes need approval; the current offer stays visible.',
                ),
              ),
            TextField(
              controller: _title,
              decoration: InputDecoration(labelText: tr('عنوان العرض', 'Title')),
            ),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: InputDecoration(labelText: tr('نوع العرض', 'Offer type')),
              items: [
                DropdownMenuItem(value: 'PERCENT', child: Text(tr('نسبة خصم', 'Percentage'))),
                DropdownMenuItem(value: 'AMOUNT', child: Text(tr('مبلغ ثابت', 'Fixed amount'))),
                const DropdownMenuItem(value: 'BOGO', child: Text('1+1')),
                DropdownMenuItem(value: 'FREE', child: Text(tr('مجاني', 'Free'))),
              ],
              onChanged: (v) => setState(() => _type = v!),
            ),
            if (_type == 'PERCENT' || _type == 'AMOUNT')
              TextField(
                controller: _value,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('قيمة الخصم', 'Value')),
              ),
            Text(tr('التبويبة', 'Tabs')),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final c in tabs)
                  FilterChip(
                    label: Text(categoryName(c)),
                    selected: _tabs.contains(c['id']),
                    onSelected: (on) => setState(() {
                      on ? _tabs.add(c['id']) : _tabs.remove(c['id']);
                      if (!all.any((s) => s['id'] == _sub && _tabs.contains(s['parentId']))) _sub = null;
                    }),
                  ),
              ],
            ),
            if (subs.isNotEmpty)
              Wrap(
                spacing: 6,
                children: [
                  for (final c in subs)
                    ChoiceChip(
                      label: Text(categoryName(c)),
                      selected: _sub == c['id'],
                      onSelected: (on) => setState(() => _sub = on ? c['id'] : null),
                    ),
                ],
              ),
            TextField(
              controller: _terms,
              maxLines: 3,
              decoration: InputDecoration(labelText: tr('الشروط', 'Terms')),
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: () => _pick(true), child: Text('${tr('من', 'From')} ${formatDate(_day(_from))}')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(onPressed: () => _pick(false), child: Text('${tr('إلى', 'To')} ${formatDate(_day(_to))}')),
                ),
              ],
            ),
            TextField(
              controller: _perDay,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: tr('مرات الاستخدام لكل مستفيد في اليوم (اختياري)', 'Uses per person per day (optional)'),
              ),
            ),
            BusyButton(published ? tr('حفظ', 'Save') : tr('إرسال للموافقة', 'Send for approval'), _save),
          ])
            Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: w),
        ],
      ),
    );
  }
}
