import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';

class ApiService {
  static String? adminSecret;

  static Map<String, String> get _jsonHeaders => {
        'Content-Type': 'application/json',
      };

  static Map<String, String> get _adminHeaders => {
        ..._jsonHeaders,
        'x-admin-secret': (adminSecret ?? ApiConfig.defaultAdminSecret).trim(),
      };

  static Future<http.Response> get(String path, {bool admin = false}) {
    return http.get(
      Uri.parse('${ApiConfig.baseUrl}$path'),
      headers: admin ? _adminHeaders : _jsonHeaders,
    );
  }

  static Future<http.Response> post(String path, Map<String, dynamic> body, {bool admin = false}) {
    return http.post(
      Uri.parse('${ApiConfig.baseUrl}$path'),
      headers: admin ? _adminHeaders : _jsonHeaders,
      body: jsonEncode(body),
    );
  }

  static Future<http.Response> patch(String path, [Map<String, dynamic>? body, bool admin = true]) {
    return http.patch(
      Uri.parse('${ApiConfig.baseUrl}$path'),
      headers: _adminHeaders,
      body: body != null ? jsonEncode(body) : null,
    );
  }

  static Future<http.Response> put(String path, Map<String, dynamic> body) {
    return http.put(
      Uri.parse('${ApiConfig.baseUrl}$path'),
      headers: _adminHeaders,
      body: jsonEncode(body),
    );
  }

  static Future<http.Response> delete(String path) {
    return http.delete(
      Uri.parse('${ApiConfig.baseUrl}$path'),
      headers: _adminHeaders,
    );
  }

  static Map<String, dynamic>? decodeMap(http.Response r) {
    try {
      return json.decode(r.body) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static List<dynamic>? decodeList(http.Response r) {
    try {
      return json.decode(r.body) as List<dynamic>;
    } catch (_) {
      return null;
    }
  }

  static String messageFrom(http.Response r) {
    final m = decodeMap(r);
    return m?['message']?.toString() ?? 'حدث خطأ غير متوقع';
  }
}
