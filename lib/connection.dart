import 'dart:convert';

/// A server address typed on the device, kept in parts so the form can edit each one.
class ServerConnection {
  const ServerConnection({this.enabled = false, this.scheme = 'http', this.host = '', this.port, this.basePath = ''});

  final bool enabled;
  final String scheme; // 'http' | 'https'
  final String host;
  final int? port;
  final String basePath; // '' or '/something', no trailing slash

  bool get isValid =>
      (scheme == 'http' || scheme == 'https') &&
      host.isNotEmpty &&
      !host.contains(RegExp(r'[/\s?#@]')) &&
      (port == null || (port! >= 1 && port! <= 65535));

  /// Switched on and usable.
  bool get active => enabled && isValid;

  /// `scheme://host[:port][basePath]`; empty while the host is blank.
  String get url {
    if (host.isEmpty) return '';
    final shown = host.contains(':') && !host.startsWith('[') ? '[$host]' : host; // IPv6
    return '$scheme://$shown${port == null ? '' : ':$port'}$basePath';
  }

  static String normalizePath(String raw) {
    final p = raw.trim().replaceAll(RegExp(r'^/+|/+$'), '');
    return p.isEmpty ? '' : '/$p';
  }

  ServerConnection copyWith({bool? enabled}) =>
      ServerConnection(enabled: enabled ?? this.enabled, scheme: scheme, host: host, port: port, basePath: basePath);

  String encode() =>
      jsonEncode({'enabled': enabled, 'scheme': scheme, 'host': host, 'port': port, 'basePath': basePath});

  static ServerConnection decode(String? saved) {
    if (saved == null) return const ServerConnection();
    try {
      final m = jsonDecode(saved) as Map;
      return ServerConnection(
        enabled: m['enabled'] == true,
        scheme: m['scheme'] as String,
        host: m['host'] as String,
        port: m['port'] as int?,
        basePath: m['basePath'] as String,
      );
    } catch (_) {
      return const ServerConnection();
    }
  }
}
