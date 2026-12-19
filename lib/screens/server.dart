import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import '../api.dart';
import '../connection.dart';
import '../ui.dart';

/// Hidden way into [ServerScreen]: 15 quick taps, each within a second of the last.
class ServerTaps extends StatefulWidget {
  const ServerTaps({super.key, required this.child});
  final Widget child;

  @override
  State<ServerTaps> createState() => _ServerTapsState();
}

class _ServerTapsState extends State<ServerTaps> {
  int _taps = 0;
  DateTime _last = DateTime(0);

  void _tap() {
    final now = DateTime.now();
    _taps = now.difference(_last) <= const Duration(seconds: 1) ? _taps + 1 : 1;
    _last = now;
    if (_taps < 15) return;
    _taps = 0;
    Navigator.push(context, MaterialPageRoute(builder: (_) => const ServerScreen()));
  }

  @override
  Widget build(BuildContext context) =>
      GestureDetector(behavior: HitTestBehavior.opaque, onTap: _tap, child: widget.child);
}

/// "1.0.1+20261211", plus the build time when the release script stamped one.
class VersionLabel extends StatelessWidget {
  const VersionLabel({super.key});

  static const _built = String.fromEnvironment('BUILD_TIME');
  static final _info = PackageInfo.fromPlatform();

  @override
  Widget build(BuildContext context) => FutureBuilder<PackageInfo>(
    future: _info,
    builder: (context, snapshot) {
      final info = snapshot.data;
      if (info == null) return const SizedBox.shrink();
      return Text(
        iso('${info.version}+${info.buildNumber}${_built.isEmpty ? '' : ' · $_built'}'),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall,
      );
    },
  );
}

/// Null when a Mazaya server answers at [url], otherwise why not.
Future<String?> probeServer(String url) async {
  try {
    final res = await http.get(Uri.parse('$url/api/health')).timeout(const Duration(seconds: 5));
    final body = res.statusCode == 200 ? jsonDecode(res.body) : null;
    if (body is Map && body['status'] == 'UP') return null;
    return '${tr('لا يوجد خادم مزايا على هذا العنوان', 'No Mazaya server at this address')} (HTTP ${res.statusCode})';
  } catch (e) {
    return '${tr('تعذر الاتصال بالخادم', 'Cannot reach the server')}\n${iso(e)}';
  }
}

class ServerScreen extends StatefulWidget {
  const ServerScreen({super.key});

  @override
  State<ServerScreen> createState() => _ServerScreenState();
}

class _ServerScreenState extends State<ServerScreen> {
  late bool _custom = Api.connection.enabled;
  late String _scheme = Api.connection.scheme;
  late final _host = TextEditingController(text: Api.connection.host);
  late final _port = TextEditingController(text: '${Api.connection.port ?? ''}');
  late final _path = TextEditingController(text: Api.connection.basePath);

  @override
  void dispose() {
    for (final c in [_host, _port, _path]) {
      c.dispose();
    }
    super.dispose();
  }

  /// What the form describes now; nothing changes until Apply.
  ServerConnection get _draft => ServerConnection(
    enabled: true,
    scheme: _scheme,
    host: _host.text.trim(),
    // text that is not a number must not silently mean "no port"
    port: _port.text.trim().isEmpty ? null : int.tryParse(_port.text.trim()) ?? 0,
    basePath: ServerConnection.normalizePath(_path.text),
  );

  Future<void> _apply() async {
    // switching off keeps the saved fields for next time
    final next = _custom ? _draft : Api.connection.copyWith(enabled: false);
    if (_custom && !next.isValid) {
      throw tr('العنوان غير صحيح', 'The address is not valid');
    }
    final target = _custom ? next.url : defaultApiBase;
    if (target != Api.baseUrl) {
      final problem = await probeServer(target);
      if (problem != null) throw problem;
      if (!mounted) return;
      if (Api.token != null &&
          !await confirm(
            context,
            tr('تغيير الخادم يسجّل خروجك. متابعة؟', 'Changing the server signs you out. Continue?'),
          )) {
        return;
      }
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final changed = target != Api.baseUrl;
    await Api.useServer(next);
    // a real switch has already returned to the first screen
    if (!changed) navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text('${tr('الخادم', 'Server')}: ${iso(target)}')));
  }

  Widget _field(TextEditingController c, String label, {String? hint, TextInputType? keyboard}) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextField(
      controller: c,
      textDirection: TextDirection.ltr,
      keyboardType: keyboard,
      autocorrect: false,
      enableSuggestions: false,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(labelText: label, hintText: hint),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('الاتصال بالخادم', 'Server connection'))),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('${tr('المستخدم الآن', 'In use')}: ${iso(Api.baseUrl)}'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr('اتصال مخصص', 'Custom connection')),
          subtitle: Text('${tr('الافتراضي', 'App default')}: ${iso(defaultApiBase)}'),
          value: _custom,
          onChanged: (v) => setState(() => _custom = v),
        ),
        if (_custom) ...[
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'http', label: Text('HTTP')),
              ButtonSegment(value: 'https', label: Text('HTTPS')),
            ],
            selected: {_scheme},
            onSelectionChanged: (v) => setState(() => _scheme = v.first),
          ),
          _field(_host, tr('العنوان أو IP', 'Host / IP'), hint: '192.168.1.x', keyboard: TextInputType.url),
          _field(_port, tr('المنفذ (اختياري)', 'Port (optional)'), hint: '8085', keyboard: TextInputType.number),
          _field(_path, tr('المسار (اختياري)', 'Base path (optional)'), hint: '/mazaya'),
          if (_draft.url.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_draft.url, textDirection: TextDirection.ltr),
            ),
        ],
        const SizedBox(height: 20),
        BusyButton(tr('احفظ وطبّق', 'Save and apply'), _apply),
        const SizedBox(height: 20),
        const VersionLabel(),
      ],
    ),
  );
}
