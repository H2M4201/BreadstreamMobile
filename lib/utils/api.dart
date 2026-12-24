import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';

class ApiException implements Exception {
  ApiException(this.message, this.status);

  final String message;
  final int status;

  @override
  String toString() => message;
}

typedef TokenProvider = Future<String?> Function();

class API {
  API({required this.getAccessToken, http.Client? client, this.origin = apiOrigin}) : client = client ?? http.Client();

  final TokenProvider getAccessToken;
  final http.Client client;
  final String origin;

  Uri uri(String path) => Uri.parse('$origin/api$path');

  Future<dynamic> _call(String method, String path, [Object? body]) async {
    final token = await getAccessToken();
    final req = http.Request(method, uri(path))..headers['Content-Type'] = 'application/json';
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    if (body != null) req.body = jsonEncode(body);
    final res = await http.Response.fromStream(await client.send(req));
    final text = utf8.decode(res.bodyBytes, allowMalformed: true);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(_errorMessage(text) ?? res.reasonPhrase ?? 'HTTP ${res.statusCode}', res.statusCode);
    }
    // Empty-body successes (204, and 201/200 without content) decode to null.
    return text.trim().isEmpty ? null : jsonDecode(text);
  }

  static String? _errorMessage(String text) {
    try {
      final decoded = jsonDecode(text);
      return decoded is Map && decoded['error'] is String ? decoded['error'] as String : null;
    } on FormatException {
      return null;
    }
  }

  Future<dynamic> get(String path) => _call('GET', path);
  Future<dynamic> post(String path, [Object? body]) => _call('POST', path, body);
  Future<dynamic> put(String path, [Object? body]) => _call('PUT', path, body);
  Future<dynamic> patch(String path, [Object? body]) => _call('PATCH', path, body);
  Future<dynamic> delete(String path) => _call('DELETE', path);
}
