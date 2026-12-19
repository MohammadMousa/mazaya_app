import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import 'account.dart';
import 'card.dart';
import 'family.dart';
import 'merchant.dart';
import 'notifications.dart';
import 'offers.dart';
import 'server.dart';

/// Which screens show depends on who signed in. Someone with a shop and a card can switch.
class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  Map? _me;
  String _currency = '';
  Object? _error;
  int _index = 0;
  bool _shop = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final me = await Api.get('/api/me') as Map;
      final config = await Api.get('/api/app-config') as Map;
      if (!mounted) return;
      setState(() {
        _me = me;
        _currency = config['currency'];
        if (!(me['employee'] || me['family'])) _shop = true;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = _me;
    if (me == null) {
      return Scaffold(
        body: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ServerTaps(child: Padding(padding: const EdgeInsets.all(16), child: Text('$_error'))),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: _load, child: Text(tr('إعادة المحاولة', 'Try again'))),
                  ],
                ),
        ),
      );
    }
    final beneficiary = me['employee'] == true || me['family'] == true;
    final business = me['merchant'] == true || me['cashier'] == true;
    final shop = business && _shop;
    final currency = _currency == 'SAR' && isArabic ? 'ر.س' : _currency;

    final pages = <(IconData, String, Widget)>[
      if (shop) ...[
        (Icons.qr_code_scanner, tr('المسح', 'Scan'), ScanScreen(currency: currency)),
        if (me['merchant'] == true) ...[
          (Icons.local_offer, tr('عروضي', 'My offers'), MyOffersScreen(currency: currency)),
          (Icons.bar_chart, tr('إحصائياتي', 'Stats'), const StatsScreen()),
          (Icons.store, tr('محلي', 'My shop'), const ShopScreen()),
        ],
      ] else ...[
        (Icons.home, tr('الرئيسية', 'Home'), OffersScreen(me: me, currency: currency, onCard: () => setState(() => _index = 1))),
        (Icons.qr_code_2, tr('بطاقتي', 'My card'), CardScreen(me: me)),
        if (me['employee'] == true) (Icons.family_restroom, tr('عائلتي', 'Family'), const FamilyScreen()),
        (Icons.flag, tr('بلاغاتي', 'Reports'), const MyReportsScreen()),
      ],
    ];
    final index = _index < pages.length ? _index : 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(shop ? pages[index].$2 : '${tr('مرحبا', 'Hello')} ${'${me['name']}'.split(' ').first}'),
        actions: [
          if (beneficiary && business)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: sand),
              onPressed: () => setState(() {
                _shop = !shop;
                _index = 0;
              }),
              icon: const Icon(Icons.swap_horiz),
              label: Text(shop ? tr('بطاقتي', 'My card') : tr('محلي', 'My shop')),
            ),
          const NotificationBell(),
          IconButton(
            icon: const Icon(Icons.account_circle),
            tooltip: tr('حسابي', 'Account'),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => AccountScreen(me: me)));
              _load();
            },
          ),
        ],
      ),
      body: KeyedSubtree(key: ValueKey('$shop$index${language.value}'), child: pages[index].$3),
      bottomNavigationBar: pages.length < 2
          ? null
          : NavigationBar(
              selectedIndex: index,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: [for (final p in pages) NavigationDestination(icon: Icon(p.$1), label: p.$2)],
            ),
    );
  }
}
