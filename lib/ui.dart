import 'package:flutter/material.dart';

/// Arabic is the default language; the app rebuilds when this changes.
final language = ValueNotifier<String>('ar');
bool get isArabic => language.value == 'ar';
String tr(String ar, String en) => isArabic ? ar : en;

/// Keeps a phone number, date or percentage left to right inside an Arabic sentence.
String iso(Object? value) => '\u2066${value ?? '—'}\u2069';

const _monthsAr = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];
const _monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "31 مارس 2027" / "31 Mar 2027" from a date such as "2027-03-31"; anything else is shown as it is.
String formatDate(Object? value) {
  final d = DateTime.tryParse('${value ?? ''}');
  if (d == null) return iso(value);
  return '\u2068${d.day} ${(isArabic ? _monthsAr : _monthsEn)[d.month - 1]} ${d.year}\u2069';
}

const navy = Color(0xFF0C3A47);
const gold = Color(0xFFB98E45);
const sand = Color(0xFFE9D3A3);
const pearl = Color(0xFFF7F5F0);
const green = Color(0xFF2E6B5D);
const amber = Color(0xFF9A6B14);
const red = Color(0xFFB3382C);

/// Every error is a blocking dialog, so it cannot be missed.
Future<void> showError(BuildContext context, Object error) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (ctx) => AlertDialog(
    icon: Icon(Icons.error_outline, color: Theme.of(ctx).colorScheme.error, size: 32),
    content: Text('$error'),
    actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('حسناً', 'OK')))],
  ),
);

void showDone(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

/// Runs an action and reports its failure. True when it succeeded.
Future<bool> attempt(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
    return true;
  } catch (e) {
    if (context.mounted) await showError(context, e);
    return false;
  }
}

Future<bool> confirm(BuildContext context, String question) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('نعم', 'Yes'))),
        ],
      ),
    ) ??
    false;

/// A button that is disabled while its action runs.
class BusyButton extends StatefulWidget {
  const BusyButton(this.label, this.action, {super.key});
  final String label;
  final Future<void> Function() action;

  @override
  State<BusyButton> createState() => _BusyButtonState();
}

class _BusyButtonState extends State<BusyButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: _busy
        ? null
        : () async {
            setState(() => _busy = true);
            await attempt(context, widget.action);
            if (mounted) setState(() => _busy = false);
          },
    child: _busy
        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
        : Text(widget.label),
  );
}

class Pill extends StatelessWidget {
  const Pill(this.text, this.color, {super.key});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    decoration: BoxDecoration(color: color.withValues(alpha: .13), borderRadius: BorderRadius.circular(20)),
    child: Text(
      text,
      style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
    ),
  );
}

/// Loads data and shows it, with pull to refresh.
class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext, T, Future<void> Function() reload) builder;

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  T? _data;
  Object? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final mine = ++_request;
    try {
      final data = await widget.load();
      if (mounted && mine == _request) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted && mine == _request) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('$_error', textAlign: TextAlign.center),
            ),
            FilledButton(onPressed: _reload, child: Text(tr('إعادة المحاولة', 'Try again'))),
          ],
        ),
      );
    }
    if (_data == null) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(onRefresh: _reload, child: widget.builder(context, _data as T, _reload));
  }
}

Widget empty(String text) => ListView(
  children: [
    Padding(
      padding: const EdgeInsets.all(40),
      child: Center(child: Text(text)),
    ),
  ],
);
