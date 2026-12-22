/// Web implementation of [CoreApi]: the browser cannot load the Rust core
/// (no dart:ffi), so this preview does the same HTTP calls in Dart. Same JSON
/// envelope as the Rust core so the UI code is identical.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'core_api.dart';

/// Open a session for [baseUrl], or throw when the URL is unusable.
CoreApi openCore(String baseUrl) {
  final normalized = normalizeBaseUrl(baseUrl);
  if (normalized == null) throw StateError('Invalid server address');
  return WebCore._(normalized);
}

/// Mirrors the Rust normalization: adds a scheme when missing (http for
/// local/private hosts, https otherwise), rejects non-http(s) schemes and
/// empty hosts, drops the trailing slash but keeps a sub-path.
String? normalizeBaseUrl(String input) {
  var t = input.trim();
  while (t.endsWith('/')) {
    t = t.substring(0, t.length - 1);
  }
  if (t.isEmpty) return null;
  if (!t.startsWith('http://') && !t.startsWith('https://')) {
    if (t.contains('://')) return null;
    final probe = Uri.tryParse('http://$t');
    if (probe == null) return null;
    t = (_isLocalHost(probe.host) ? 'http://' : 'https://') + t;
  }
  final u = Uri.tryParse(t);
  if (u == null || u.host.isEmpty) return null;
  return t;
}

bool _isLocalHost(String host) {
  final h = host.toLowerCase();
  if (h == 'localhost' || h.endsWith('.local')) return true;
  final parts = h.split('.');
  if (parts.length == 4 && parts.every((p) => int.tryParse(p) != null)) {
    final a = int.parse(parts[0]);
    final b = int.parse(parts[1]);
    return a == 127 || a == 10 || (a == 192 && b == 168) || (a == 172 && b >= 16 && b <= 31) || (a == 169 && b == 254);
  }
  return false;
}

class WebCore implements CoreApi {
  final String baseUrl;
  final http.Client _client = http.Client();
  String? _token;

  WebCore._(this.baseUrl);

  @override
  Future<CoreResult> login({required String email, required String password, String code = '', String deviceName = 'Mobile app'}) async {
    final body = <String, dynamic>{
      'email': email,
      'password': password,
      'device_name': deviceName.isEmpty ? 'Mobile app' : deviceName,
    };
    if (code.isNotEmpty) body['code'] = code;
    final res = await _request('POST', 'api/v1/login', body);
    if (res.ok) {
      final data = res.data as JsonMap? ?? const {};
      _token = '${data['token'] ?? ''}';
    }
    return res;
  }

  @override
  Future<CoreResult> logout() async {
    final res = await _request('POST', 'api/v1/logout');
    if (res.ok) _token = null;
    return res;
  }

  @override
  Future<CoreResult> me() => _request('GET', 'api/v1/me');

  @override
  Future<CoreResult> get(String path) => _request('GET', path);

  @override
  Future<CoreResult> post(String path, JsonMap body) => _request('POST', path, body);

  @override
  Future<CoreResult> put(String path, JsonMap body) => _request('PUT', path, body);

  @override
  Future<CoreResult> delete(String path) => _request('DELETE', path);

  @override
  Future<CoreResult> setToken(String token) async {
    _token = token.isEmpty ? null : token;
    return const CoreResult.ok({'ok': true});
  }

  @override
  Future<void> dispose() async => _client.close();

  Future<CoreResult> _request(String method, String path, [JsonMap? body]) async {
    final uri = Uri.tryParse('$baseUrl/${path.replaceFirst(RegExp(r'^/+'), '')}');
    if (uri == null) {
      return const CoreResult.fail(CoreError(kind: 'config', message: 'That does not look like a server address.'));
    }
    try {
      final req = http.Request(method, uri);
      req.headers['Accept'] = 'application/json';
      if (_token != null) req.headers['Authorization'] = 'Bearer $_token';
      if (body != null) {
        req.headers['Content-Type'] = 'application/json';
        req.body = jsonEncode(body);
      }
      final streamed = await _client.send(req).timeout(const Duration(seconds: 30));
      final res = await http.Response.fromStream(streamed);
      dynamic parsed;
      if (res.body.isNotEmpty) {
        try {
          parsed = jsonDecode(res.body);
        } catch (_) {
          parsed = null;
        }
      }
      if (res.statusCode >= 200 && res.statusCode < 300) {
        if (parsed == null) {
          return const CoreResult.fail(CoreError(kind: 'parse', message: 'The server sent an unexpected response. Is this a CRM server?'));
        }
        return CoreResult.ok(parsed);
      }
      final map = parsed is JsonMap ? parsed : <String, dynamic>{};
      return CoreResult.fail(CoreError(
        kind: 'http',
        status: res.statusCode,
        message: '${map['message'] ?? _fallbackMessage(res.statusCode)}',
        body: map,
      ));
    } catch (e) {
      return CoreResult.fail(CoreError(kind: 'network', message: 'Could not reach the server. Check the address and your connection. ($e)'));
    }
  }

  static String _fallbackMessage(int status) => switch (status) {
        401 => 'Invalid credentials.',
        403 => 'Not allowed.',
        404 => 'Not found.',
        419 || 429 => 'Too many attempts, try again in a minute.',
        >= 500 => 'Server error ($status).',
        _ => 'Request failed ($status).',
      };
}
