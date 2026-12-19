import 'package:flutter/material.dart';

import '../api.dart';
import '../labels.dart';
import '../ui.dart';

class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context) => Loader<Map>(
    load: () async => await Api.get('/api/family') as Map,
    builder: (context, data, reload) {
      final members = data['members'] as List;
      final limit = data['directLimit'] as int;
      final direct = members.length < limit;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            tr(
              'تضيف $limit يدخلون مباشرة، وأي إضافة بعدها تحتاج موافقة الإدارة.',
              '$limit members join at once; more need the admin\'s approval.',
            ),
          ),
          const SizedBox(height: 10),
          for (final m in members)
            Card(
              child: ListTile(
                title: Text('${m['name']} · ${relationName(m['relation'])}'),
                subtitle: Text(iso(m['phone'])),
                trailing: m['status'] == 'ACTIVE'
                    ? Pill(tr('نشط', 'Active'), green)
                    : Pill(tr('بانتظار الموافقة', 'Pending'), amber),
                onTap: m['status'] == 'ACTIVE' ? () => _remove(context, m) : null,
              ),
            ),
          if (members.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Center(child: Text(tr('ما أضفت أحد للحين', 'No members yet'))),
            ),
          if (members.length < (data['max'] as int))
            FilledButton.icon(
              onPressed: () => _add(context, direct, reload),
              icon: const Icon(Icons.person_add),
              label: Text(direct ? tr('إضافة فرد', 'Add a member') : tr('إضافة بموافقة الإدارة', 'Add, with approval')),
            ),
          const SizedBox(height: 10),
          Text(
            tr(
              'لا يمكن الاستبدال من التطبيق. للحالات الخاصة اضغط على الفرد لرفع طلب استثنائي.',
              'Members cannot be swapped here. In special cases tap a member to ask the admin.',
            ),
          ),
        ],
      );
    },
  );

  Future<void> _add(BuildContext context, bool direct, Future<void> Function() reload) async {
    final name = TextEditingController(), phone = TextEditingController();
    var relation = relations.first;
    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('إضافة فرد', 'Add a member')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: InputDecoration(labelText: tr('الاسم', 'Name')),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: relation,
                decoration: InputDecoration(labelText: tr('صلة القرابة', 'Relation')),
                items: [for (final r in relations) DropdownMenuItem(value: r, child: Text(relationName(r)))],
                onChanged: (v) => relation = v!,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: tr('رقم الهاتف', 'Phone')),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء', 'Cancel'))),
          BusyButton(direct ? tr('إضافة', 'Add') : tr('إرسال للموافقة', 'Send'), () async {
            await Api.post('/api/family', {'name': name.text, 'relation': relation, 'phone': phone.text});
            if (ctx.mounted) Navigator.pop(ctx, true);
          }),
        ],
      ),
    );
    if (sent == true) await reload();
  }

  Future<void> _remove(BuildContext context, Map m) async {
    var reason = removalReasons.first;
    final send = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('طلب استثنائي لإزالة ${m['name']}', 'Ask to remove ${m['name']}')),
        content: DropdownButtonFormField<String>(
          initialValue: reason,
          decoration: InputDecoration(labelText: tr('السبب', 'Reason')),
          items: [for (final r in removalReasons) DropdownMenuItem(value: r, child: Text(removalReason(r)))],
          onChanged: (v) => reason = v!,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('إرسال للإدارة', 'Send'))),
        ],
      ),
    );
    if (send != true || !context.mounted) return;
    if (await attempt(context, () => Api.post('/api/family/${m['id']}/removal-request', {'reason': reason})) && context.mounted) {
      showDone(context, tr('وصل طلبك للإدارة', 'Sent to the admin'));
    }
  }
}
