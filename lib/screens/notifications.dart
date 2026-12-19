import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';

String _requestName(Object? type, Object? subject) => switch (type) {
  'MERCHANT_REGISTRATION' => tr('تسجيل محل «$subject»', 'registration of "$subject"'),
  'NEW_OFFER' => tr('عرض «$subject»', 'offer "$subject"'),
  'OFFER_EDIT' => tr('تعديل عرض «$subject»', 'change to "$subject"'),
  'FAMILY_ADD' => tr('إضافة $subject للعائلة', 'adding $subject to your family'),
  'FAMILY_REMOVE' => tr('إزالة $subject من العائلة', 'removing $subject from your family'),
  'PHONE_CHANGE' => tr('تغيير رقم الهاتف', 'phone number change'),
  _ => tr('الانضمام', 'join request'),
};

/// The server sends what happened; the wording is chosen here, in the user's language.
(IconData, String) _message(Map n) {
  final p = n['params'] as Map;
  final season = '${p[isArabic ? 'nameAr' : 'nameEn']}';
  return switch (n['type']) {
    'NEW_OFFER' => (
      Icons.local_offer,
      tr('عرض جديد من ${p['shop']}: ${p['title']}', 'New offer from ${p['shop']}: ${p['title']}'),
    ),
    'OFFER_ENDING' => (
      Icons.hourglass_bottom,
      tr(
        'عرض ${p['shop']} «${p['title']}» ينتهي ${formatDate(p['endsOn'])}',
        '"${p['title']}" at ${p['shop']} ends ${formatDate(p['endsOn'])}',
      ),
    ),
    'SEASON_OPEN' => (Icons.celebration, tr('فتحت تبويبة «$season»', '"$season" is now open')),
    'SEASON_ADD_OFFER' => (
      Icons.add_business,
      tr('فتحت تبويبة «$season»، أضف عرضك', '"$season" is open: add your offer'),
    ),
    'REQUEST_RESULT' =>
      p['approved'] == true
          ? (
              Icons.check_circle,
              tr(
                'تمت الموافقة على ${_requestName(p['request'], p['subject'])}',
                'Approved: ${_requestName(p['request'], p['subject'])}',
              ),
            )
          : (
              Icons.cancel,
              tr(
                'لم تتم الموافقة على ${_requestName(p['request'], p['subject'])}',
                'Not approved: ${_requestName(p['request'], p['subject'])}',
              ),
            ),
    'REPORT_HANDLED' => (
      Icons.flag,
      tr('تم التعامل مع بلاغك على ${p['shop']}', 'Your report on ${p['shop']} was handled'),
    ),
    _ => (Icons.notifications, '${n['type']}'),
  };
}

/// The bell with the number of unread notifications, checked every minute and when the app comes back.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> with WidgetsBindingObserver {
  int _unread = 0;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _check());
    _check();
  }

  @override
  void dispose() {
    _timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    try {
      final inbox = await Api.get('/api/notifications') as Map;
      if (mounted) setState(() => _unread = inbox['unread']);
    } catch (_) {
      // the badge is not worth an error dialog; the list itself reports failures
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tr('الإشعارات', 'Notifications'),
    icon: Badge(isLabelVisible: _unread > 0, label: Text('$_unread'), child: const Icon(Icons.notifications)),
    onPressed: () async {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
      await _check();
    },
  );
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  /// Opening the list marks what it shows as read.
  Future<Map> _load() async {
    final inbox = await Api.get('/api/notifications') as Map;
    final items = inbox['items'] as List;
    if (items.isNotEmpty) await Api.post('/api/notifications/read', {'upTo': items.first['id']});
    return inbox;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('الإشعارات', 'Notifications'))),
    body: Loader<Map>(
      load: _load,
      builder: (context, inbox, _) {
        final items = inbox['items'] as List;
        if (items.isEmpty) return empty(tr('لا توجد إشعارات', 'No notifications'));
        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: items.length,
          itemBuilder: (context, i) {
            final n = items[i] as Map;
            final (icon, text) = _message(n);
            final date = DateTime.parse(n['createdAt']).toLocal().toString().substring(0, 10);
            final unread = n['unread'] == true;
            return Card(
              child: ListTile(
                leading: Icon(icon, color: navy),
                title: Text(text, style: unread ? const TextStyle(fontWeight: FontWeight.w700) : null),
                subtitle: Text(formatDate(date)),
                trailing: unread ? const Icon(Icons.circle, size: 10, color: gold) : null,
              ),
            );
          },
        );
      },
    ),
  );
}
