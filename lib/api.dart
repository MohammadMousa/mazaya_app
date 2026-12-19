import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'connection.dart';
import 'ui.dart';

/// The build's own server. On an Android device or emulator, `adb reverse tcp:8085 tcp:8085`
/// makes localhost reach the dev backend.
const defaultApiBase = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8085');

class ApiError implements Exception {
  ApiError(this.status, this.code, this.message);
  final int status;
  final String code;
  final String message;

  @override
  String toString() {
    final ar = _arabic[code];
    return isArabic && ar != null ? ar : message;
  }
}

const _arabic = {
  'UNAUTHORIZED': 'انتهت الجلسة، سجّل الدخول من جديد',
  'FORBIDDEN': 'ليست لديك صلاحية',
  'TOO_MANY_REQUESTS': 'محاولات كثيرة، انتظر قليلاً',
  'OTP_WRONG': 'الرمز غير صحيح',
  'OTP_EXPIRED': 'انتهت صلاحية الرمز، اطلب رمزاً جديداً',
  'OTP_UNAVAILABLE': 'خدمة الرسائل غير متاحة',
  'INVALID_PHONE': 'رقم الهاتف غير صحيح',
  'PHONE_IN_USE': 'الرقم مسجل من قبل',
  'FIELD_REQUIRED': 'يوجد حقل مطلوب فارغ',
  'FIELD_TOO_LONG': 'النص أطول من المسموح',
  'ALREADY_PENDING': 'يوجد طلب مماثل بانتظار الموافقة',
  'ALREADY_REPORTED': 'بلاغك على هذا العرض قيد المراجعة',
  'ALREADY_MERCHANT': 'لهذا الرقم محل مسجل',
  'FAMILY_FULL': 'وصلت العائلة للحد الأقصى',
  'CODE_INVALID': 'الرمز غير صحيح',
  'CODE_EXPIRED': 'الرمز منتهي',
  'NOT_ELIGIBLE': 'البطاقة لم تعد صالحة',
  'OWN_SHOP': 'لا يمكنك استخدام عروض محلك',
  'SCAN_EXPIRED': 'امسح البطاقة من جديد',
  'ALREADY_RECORDED': 'سُجّل من قبل',
  'DAILY_LIMIT': 'استخدم المستفيد هذا العرض اليوم',
  'OFFER_UNAVAILABLE': 'العرض غير متاح',
  'INVALID_DATES': 'التواريخ غير صحيحة',
  'INVALID_DISCOUNT': 'قيمة الخصم غير صحيحة',
  'INVALID_CATEGORY': 'اختر تبويبة متاحة',
  'INVALID_LIMIT': 'عدد المرات من 1 إلى 100',
  'LOGO_TOO_LARGE': 'الشعار أكبر من 500 كيلوبايت',
  'INVALID_LOGO': 'الشعار يجب أن يكون PNG أو JPEG',
};

class Api {
  static const _store = FlutterSecureStorage();
  static String? token;

  /// The Custom Connection saved on this device; when on, it replaces [defaultApiBase].
  static ServerConnection connection = const ServerConnection();
  static String get baseUrl => connection.active ? connection.url : defaultApiBase;

  /// Called when the server no longer accepts the session.
  static void Function()? onSignedOut;

  static Future<void> restore() async {
    try {
      token = await _store.read(key: 'token');
      language.value = await _store.read(key: 'language') ?? 'ar';
      connection = ServerConnection.decode(await _store.read(key: 'connection'));
    } catch (_) {
      // unreadable storage: start signed out
    }
    language.addListener(() => _store.write(key: 'language', value: language.value));
  }

  static Future<void> signedIn(String newToken) async {
    token = newToken;
    await _store.write(key: 'token', value: newToken);
  }

  static Future<void> clear() async {
    token = null;
    await _store.delete(key: 'token');
    onSignedOut?.call();
  }

  /// Moves to another server. The session belongs to the old one, so it ends
  /// first and its token is never sent to the new address.
  static Future<void> useServer(ServerConnection next) async {
    final target = next.active ? next.url : defaultApiBase;
    final changed = target != baseUrl;
    if (changed && token != null) {
      try {
        await post('/api/auth/logout').timeout(const Duration(seconds: 3));
      } catch (_) {}
      token = null;
      await _store.delete(key: 'token');
    }
    connection = next;
    await _store.write(key: 'connection', value: next.encode());
    if (changed) onSignedOut?.call();
  }

  static Future<dynamic> get(String path) => _send('GET', path);
  static Future<dynamic> post(String path, [Object? body]) => _send('POST', path, body);
  static Future<dynamic> put(String path, [Object? body]) => _send('PUT', path, body);
  static Future<dynamic> delete(String path) => _send('DELETE', path);

  static Future<dynamic> _send(String method, String path, [Object? body]) async {
    final sent = token;
    final req = http.Request(method, Uri.parse('$baseUrl$path'));
    if (sent != null) req.headers['Authorization'] = 'Bearer $sent';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    final http.Response res;
    try {
      res = await http.Response.fromStream(await req.send()).timeout(const Duration(seconds: 30));
    } catch (_) {
      throw ApiError(0, 'NETWORK', tr('تعذر الاتصال بالخادم', 'Cannot reach the server'));
    }
    dynamic data;
    try {
      data = res.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {}
    if (res.statusCode < 300) return data;
    // a join token that expired also answers 401, without a session to end
    if (res.statusCode == 401 && sent != null && sent == token) await clear();
    throw ApiError(
      res.statusCode,
      data is Map ? '${data['code']}' : '',
      data is Map ? '${data['message'] ?? res.statusCode}' : 'HTTP ${res.statusCode}',
    );
  }
}
