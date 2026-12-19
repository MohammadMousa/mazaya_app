import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../api.dart';
import '../labels.dart';
import '../ui.dart';

/// The digital card. The server issues a new code when the countdown ends.
class CardScreen extends StatefulWidget {
  const CardScreen({super.key, required this.me});
  final Map me;

  @override
  State<CardScreen> createState() => _CardScreenState();
}

class _CardScreenState extends State<CardScreen> with WidgetsBindingObserver {
  String? _code;
  DateTime _expires = DateTime.now();
  int _ttl = 60;
  bool _loading = false;
  Object? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_error == null && !_expires.isAfter(DateTime.now())) _fetch();
      setState(() {});
    });
    _fetch();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _fetch();
  }

  Future<void> _fetch() async {
    if (_loading) return;
    _loading = true;
    try {
      final r = await Api.post('/api/card/code');
      if (mounted) {
        setState(() {
          _code = r['code'];
          _ttl = r['expiresInSeconds'];
          _expires = DateTime.now().add(Duration(seconds: _ttl));
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      _loading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.me, of = me['familyOf'];
    final left = _expires.difference(DateTime.now()).inSeconds.clamp(0, _ttl);
    final role = me['employee'] == true
        ? tr('موظف', 'Employee')
        : '${tr('فرد عائلة', 'Family member')} · ${relationName(of?['relation'])} · ${tr('تابع لـ', 'of')} ${of?['employeeName']}';
    // centred when there is room, scrolling when there is not
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Card(
                  elevation: 3,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        color: navy,
                        child: Column(
                          children: [
                            Text(
                              '${me['name']}',
                              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
                            ),
                            Text(
                              role,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: sand),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: _error != null
                            ? Column(
                                children: [
                                  Text('$_error', textAlign: TextAlign.center),
                                  FilledButton(onPressed: _fetch, child: Text(tr('إعادة المحاولة', 'Try again'))),
                                ],
                              )
                            : _code == null
                            ? const CircularProgressIndicator()
                            : Column(
                                children: [
                                  QrImageView(data: 'MZ|$_code', size: 220),
                                  Text(
                                    _code!,
                                    textDirection: TextDirection.ltr,
                                    style: const TextStyle(fontSize: 32, letterSpacing: 8, fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 8),
                                  LinearProgressIndicator(value: left / _ttl, color: gold),
                                  const SizedBox(height: 6),
                                  Text(tr('يتغير بعد $left ثانية', 'Changes in $left s')),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
                Text(
                  tr(
                    'اعرض الرمز على التاجر. صورة الشاشة لا تنفع لأن الرمز يتغير.',
                    'Show this to the merchant. A screenshot will not work.',
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
