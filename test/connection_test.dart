import 'package:flutter_test/flutter_test.dart';
import 'package:mazaya_app/connection.dart';

void main() {
  test('builds the URL from its parts', () {
    const c = ServerConnection(enabled: true, host: '192.168.1.3', port: 8085);
    expect(c.url, 'http://192.168.1.3:8085');
    expect(
      ServerConnection(scheme: 'https', host: 'a.example', basePath: ServerConnection.normalizePath('mazaya/')).url,
      'https://a.example/mazaya',
    );
    expect(const ServerConnection(host: '::1', port: 8085).url, 'http://[::1]:8085');
  });

  test('is active only when switched on and valid', () {
    expect(const ServerConnection(enabled: true, host: 'a').active, isTrue);
    expect(const ServerConnection(host: 'a').active, isFalse);
    for (final host in ['', 'http://a', 'a b', 'a/b', 'user@a']) {
      expect(ServerConnection(enabled: true, host: host).active, isFalse, reason: host);
    }
    expect(const ServerConnection(enabled: true, host: 'a', port: 70000).active, isFalse);
  });

  test('survives saving, and unreadable data means the app default', () {
    const c = ServerConnection(enabled: true, scheme: 'https', host: 'a', port: 1, basePath: '/x');
    expect(ServerConnection.decode(c.encode()).url, c.url);
    expect(ServerConnection.decode(c.encode()).active, isTrue);
    expect(ServerConnection.decode('nonsense').active, isFalse);
    expect(ServerConnection.decode(null).active, isFalse);
  });
}
