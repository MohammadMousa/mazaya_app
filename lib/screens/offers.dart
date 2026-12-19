import 'package:flutter/material.dart';

import '../api.dart';
import '../labels.dart';
import '../ui.dart';

class OffersScreen extends StatefulWidget {
  const OffersScreen({super.key, required this.me, required this.currency, required this.onCard});
  final Map me;
  final String currency;
  final VoidCallback onCard;

  @override
  State<OffersScreen> createState() => _OffersScreenState();
}

class _OffersScreenState extends State<OffersScreen> {
  int? _tab, _sub;
  String _query = '', _sort = 'trend';

  Future<(List, List)> _load() async {
    final r = await Future.wait([Api.get('/api/offers'), Api.get('/api/categories')]);
    return (r[0] as List, r[1] as List);
  }

  String _badge(Map o) => o['isNew'] ? tr('جديد', 'New') : tr('استفاد منه ${o['uses']} شخص', 'Used ${o['uses']} times');

  /// "Highest discount" compares percentages first; other kinds follow.
  num _discountRank(Map o) => o['discountType'] == 'PERCENT' ? o['discountValue'] : 0;

  @override
  Widget build(BuildContext context) => Loader<(List, List)>(
    load: _load,
    builder: (context, data, _) {
      final (offers, categories) = data;
      // scheduled seasonal tabs are for merchants preparing offers
      final tabs = categories.where((c) => c['parentId'] == null && c['state'] == 'VISIBLE').toList();
      final tab = tabs.any((c) => c['id'] == _tab) ? _tab : null;
      final subs = categories.where((c) => c['parentId'] == tab && tab != null && c['state'] == 'VISIBLE').toList();
      final q = _query.trim().toLowerCase();
      final list =
          offers
              .where(
                (o) =>
                    (tab == null || (o['categoryIds'] as List).contains(tab)) &&
                    (_sub == null || tab == null || o['subcategoryId'] == _sub) &&
                    (q.isEmpty || '${o['title']} ${o['shop']['name']}'.toLowerCase().contains(q)),
              )
              .toList()
            ..sort(
              (a, b) => switch (_sort) {
                'new' => '${b['publishedAt']}'.compareTo('${a['publishedAt']}'),
                'discount' => _discountRank(b).compareTo(_discountRank(a)),
                _ => (b['weekUses'] as int).compareTo(a['weekUses'] as int),
              },
            );
      final trending = offers.where((o) => o['weekUses'] > 0).toList()
        ..sort((a, b) => (b['weekUses'] as int).compareTo(a['weekUses'] as int));

      return ListView(
        padding: const EdgeInsets.all(14),
        children: [
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: tr('دوّر على محل أو عرض', 'Search shops and offers'),
              prefixIcon: const Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 10),
          _chips(
            [(null, tr('الكل', 'All')), for (final c in tabs) (c['id'] as int, categoryName(c))],
            tab,
            (id) => setState(() {
              _tab = id;
              _sub = null;
            }),
          ),
          if (subs.isNotEmpty)
            _chips(
              [for (final c in subs) (c['id'] as int, categoryName(c))],
              _sub,
              (id) => setState(() => _sub = _sub == id ? null : id),
            ),
          if (tab == null && q.isEmpty && trending.isNotEmpty) ...[
            _heading(tr('الرائج هالأسبوع', 'Trending this week')),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              // equal heights, taken from the content so larger text still fits
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (final o in trending.take(4)) _trendingCard(o)],
                ),
              ),
            ),
          ],
          Row(
            children: [
              Expanded(child: _heading(tr('العروض', 'Offers'))),
              DropdownButton<String>(
                value: _sort,
                items: [
                  DropdownMenuItem(value: 'trend', child: Text(tr('الرائج', 'Trending'))),
                  DropdownMenuItem(value: 'new', child: Text(tr('الأحدث', 'Newest'))),
                  DropdownMenuItem(value: 'discount', child: Text(tr('الأعلى خصم', 'Biggest discount'))),
                ],
                onChanged: (v) => setState(() => _sort = v!),
              ),
            ],
          ),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.all(30),
              child: Center(child: Text(tr('لا توجد عروض حالياً', 'No offers right now'))),
            ),
          for (final o in list)
            Card(
              child: ListTile(
                onTap: () => _open(o),
                leading: shopLogo(o['shop']),
                title: Text('${o['shop']['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${o['title']}'),
                    Text(_badge(o), style: const TextStyle(color: gold, fontSize: 12)),
                  ],
                ),
                trailing: Text(
                  discountText(o['discountType'], o['discountValue'], widget.currency),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: navy),
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _trendingCard(Map o) => SizedBox(
    width: 210,
    child: Card(
      color: navy,
      margin: const EdgeInsetsDirectional.only(end: 8),
      child: InkWell(
        onTap: () => _open(o),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    shopLogo(o['shop'], background: sand, foreground: navy),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${o['shop']['name']}',
                        maxLines: 2,
                        style: const TextStyle(color: sand, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  discountText(o['discountType'], o['discountValue'], widget.currency),
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700),
                ),
                Text('${o['title']}'),
                Text(
                  tr('${o['weekUses']} استخدام هالأسبوع', '${o['weekUses']} uses this week'),
                  style: const TextStyle(fontSize: 12, color: sand),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
  );

  Widget _chips(List<(int?, String)> items, int? selected, ValueChanged<int?> pick) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final (id, name) in items)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: ChoiceChip(label: Text(name), selected: id == selected, onSelected: (_) => pick(id)),
          ),
      ],
    ),
  );

  void _open(Map o) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              shopLogo(o['shop']),
              const SizedBox(width: 12),
              Expanded(
                child: Text('${o['shop']['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              Text(
                discountText(o['discountType'], o['discountValue'], widget.currency),
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: gold),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text('${o['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(_badge(o)),
          const Divider(),
          Text('${tr('الشروط', 'Terms')}: ${o['terms']}'),
          Text('${tr('ساري لين', 'Valid until')} ${formatDate(o['endsOn'])}'),
          Text('${tr('الموقع', 'Location')}: ${o['shop']['location']}'),
          if ((o['shop']['branches'] as List).isNotEmpty)
            Text('${tr('الفروع', 'Branches')}: ${(o['shop']['branches'] as List).map((b) => b['name']).join('، ')}'),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              widget.onCard();
            },
            child: Text(tr('استخدم العرض · اعرض بطاقتي', 'Use it · show my card')),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: red),
            onPressed: () {
              Navigator.pop(ctx);
              _report(o);
            },
            child: Text(tr('بلّغ عن مشكلة', 'Report a problem')),
          ),
        ],
      ),
    ),
  );

  Future<void> _report(Map o) async {
    var reason = reportReasons.first;
    final details = TextEditingController();
    final send = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('بلّغ عن مشكلة', 'Report a problem')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr('البلاغ يصل للإدارة فقط، ولا يظهر للتاجر.', 'Only the admin sees it, never the merchant.')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: reason,
                isExpanded: true,
                items: [for (final r in reportReasons) DropdownMenuItem(value: r, child: Text(reportReason(r)))],
                onChanged: (v) => reason = v!,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: details,
                maxLines: 3,
                decoration: InputDecoration(labelText: tr('التفاصيل (اختياري)', 'Details (optional)')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('إرسال', 'Send'))),
        ],
      ),
    );
    if (send != true || !mounted) return;
    if (await attempt(
          context,
          () => Api.post('/api/reports', {'offerId': o['id'], 'reason': reason, 'details': details.text}),
        ) &&
        mounted) {
      showDone(context, tr('وصل بلاغك للإدارة', 'Your report was sent'));
    }
  }
}

Widget shopLogo(Map shop, {Color background = navy, Color foreground = sand}) {
  final letter = CircleAvatar(
    backgroundColor: background,
    foregroundColor: foreground,
    child: Text('${shop['name']}'.characters.first),
  );
  if (shop['hasLogo'] != true) return letter;
  return ClipOval(
    child: Image.network(
      '${Api.baseUrl}/resource/logos/${shop['id']}',
      width: 40,
      height: 40,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => letter,
    ),
  );
}
