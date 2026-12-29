import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';

class NoAccessException implements Exception {}

class Api {
  static Map<String, String> _headers() {
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static Uri _u(String p) => Uri.parse('${Config.backendUrl}$p');

  static Future<Map<String, dynamic>> getTheme() async {
    final r = await http.get(_u('/theme'));
    if (r.statusCode != 200) throw Exception('theme ${r.statusCode}');
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> me() async {
    final r = await http.get(_u('/me'), headers: _headers());
    if (r.statusCode != 200) throw Exception('me ${r.statusCode}');
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  /// مفتاح مؤقت للصوت من السيرفر (مفتاح OpenAI الأصلي لا يصل للتطبيق)
  static Future<String> realtimeKey() async {
    final r = await http.post(_u('/realtime/session'), headers: _headers());
    if (r.statusCode == 403) throw NoAccessException();
    if (r.statusCode != 200) throw Exception('realtime ${r.statusCode}');
    return jsonDecode(r.body)['client_secret'] as String;
  }

  static Future<String> adminRealtimeKey() async {
    final r = await http.post(_u('/admin/realtime/session'), headers: _headers());
    if (r.statusCode != 200) throw Exception('admin realtime ${r.statusCode}');
    return jsonDecode(r.body)['client_secret'] as String;
  }

  /// تنفيذ أداة إدارية على السيرفر (السيرفر هو من يفحص الصلاحيات)
  static Future<Map<String, dynamic>> executeTool(
      String name, Map<String, dynamic> args, {bool confirmed = false}) async {
    final r = await http.post(_u('/admin/tools/execute'),
        headers: _headers(),
        body: jsonEncode({'name': name, 'args': args, 'confirmed': confirmed}));
    try {
      return jsonDecode(r.body) as Map<String, dynamic>;
    } catch (_) {
      return {'ok': false, 'error': 'server_${r.statusCode}'};
    }
  }

  static Future<Map<String, dynamic>> getScreen(String id) async {
    final r = await http.get(_u('/screens/$id'), headers: _headers());
    if (r.statusCode != 200) throw Exception('screen ${r.statusCode}');
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> redeem(String code) async {
    final r = await http.post(_u('/redeem'), headers: _headers(), body: jsonEncode({'code': code}));
    try {
      return jsonDecode(r.body) as Map<String, dynamic>;
    } catch (_) {
      return {'ok': false, 'error': 'server_${r.statusCode}'};
    }
  }

  static Future<bool> giveCameraConsent() async {
    final r = await http.post(_u('/study/consent'), headers: _headers());
    return r.statusCode == 200;
  }

  static Future<bool> postStudySession(Map<String, dynamic> body) async {
    for (var i = 0; i < 2; i++) {
      try {
        final r = await http.post(_u('/study/sessions'), headers: _headers(), body: jsonEncode(body));
        if (r.statusCode == 200) return true;
        if (r.statusCode < 500) return false;
      } catch (_) {}
    }
    return false;
  }

  static Future<Map<String, dynamic>> getPlan() async {
    final r = await http.get(_u('/plan/mine'), headers: _headers());
    if (r.statusCode != 200) throw Exception('plan ${r.statusCode}');
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  static Future<bool> putPlan(Map<String, dynamic> body) async {
    final r = await http.put(_u('/plan/mine'), headers: _headers(), body: jsonEncode(body));
    return r.statusCode == 200;
  }

  static Future<bool> presenceConsent() async =>
      (await http.post(_u('/presence/consent'), headers: _headers())).statusCode == 200;

  /// يسحب الموافقة ويحذف كل فحوصات التواجد المخزنة للطالب
  static Future<bool> presenceRevoke() async =>
      (await http.post(_u('/presence/revoke'), headers: _headers())).statusCode == 200;

  static Future<void> postCheckin(Map<String, dynamic> body) async {
    try {
      await http.post(_u('/presence/checkins'), headers: _headers(), body: jsonEncode(body));
    } catch (_) {}
  }

  // ---------- الشحن عبر فوري ----------
  static Future<Map<String, dynamic>> getPlans() async {
    final r = await http.get(_u('/plans'), headers: _headers());
    if (r.statusCode != 200) throw Exception('plans ${r.statusCode}');
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> createPayment(String planId, String mobile, {String provider = 'fawry'}) async {
    final r = await http.post(_u('/payments'), headers: _headers(), body: jsonEncode({'plan_id': planId, 'mobile': mobile, 'provider': provider}));
    try {
      return {...(jsonDecode(r.body) as Map<String, dynamic>), 'http': r.statusCode};
    } catch (_) {
      return {'error': 'server_${r.statusCode}', 'http': r.statusCode};
    }
  }

  static Future<Map<String, dynamic>> checkPayment(String id) async {
    final r = await http.post(_u('/payments/$id/check'), headers: _headers());
    try {
      return jsonDecode(r.body) as Map<String, dynamic>;
    } catch (_) {
      return {'error': 'server_${r.statusCode}'};
    }
  }
}
