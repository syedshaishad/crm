import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

import 'bridge.dart';
import 'models.dart';

/// Error shape produced by the Rust core: kind is config | network | http |
/// parse | internal; status is the HTTP code when there was a response.
class CoreError {
  final String kind;
  final int? status;
  final String message;
  final JsonMap? body;

  const CoreError({required this.kind, required this.message, this.status, this.body});

  bool get needsTwofa => body?['twofa'] == true;
  bool get isAuthError => status == 401 || status == 403;

  @override
  String toString() => message;
}

class CoreResult {
  final dynamic data;
  final CoreError? error;

  const CoreResult.ok(this.data) : error = null;
  const CoreResult.fail(this.error) : data = null;

  bool get ok => error == null;
}

/// What the UI needs from the native core. Tests inject a fake instead of
/// loading the Rust library.
abstract class CoreApi {
  Future<CoreResult> login({required String email, required String password, String code = '', String deviceName = 'Mobile app'});
  Future<CoreResult> logout();
  Future<CoreResult> me();
  Future<CoreResult> get(String path);
  Future<CoreResult> post(String path, JsonMap body);
  Future<CoreResult> setToken(String token);
  Future<void> dispose();
}

/// Real implementation backed by the Rust core over dart:ffi.
///
/// FFI calls are blocking (the Rust side does synchronous HTTP), so every
/// call hops to a short-lived isolate; calls on one session are serialized
/// because the Rust session is a single mutable object.
class RustCore implements CoreApi {
  final int _address;
  Future<void> _queue = Future.value();

  RustCore._(this._address);

  /// Create a session for [baseUrl], or null when the URL is unusable.
  static RustCore? open(String baseUrl) {
    final bindings = CoreBindings.open();
    final base = baseUrl.toNativeUtf8();
    try {
      final ptr = bindings.sessionNew(base);
      if (ptr == nullptr) return null;
      return RustCore._(ptr.address);
    } finally {
      malloc.free(base);
    }
  }

  /// Version reported by the native core (also proves the library loaded).
  static String version() {
    final bindings = CoreBindings.open();
    return bindings.coreVersion().toDartString();
  }

  Future<CoreResult> _invoke(String op, Map<String, String> args) {
    final completer = Completer<CoreResult>();
    _queue = _queue.then((_) async {
      try {
        final raw = await Isolate.run(() => _isolateCall(op, _address, args));
        completer.complete(_parseEnvelope(raw));
      } catch (e) {
        completer.complete(const CoreResult.fail(CoreError(kind: 'internal', message: 'The CRM core is unreachable.')));
      }
    });
    return completer.future;
  }

  @override
  Future<CoreResult> login({required String email, required String password, String code = '', String deviceName = 'Mobile app'}) =>
      _invoke('login', {'email': email, 'password': password, 'code': code, 'device': deviceName});

  @override
  Future<CoreResult> logout() => _invoke('logout', const {});

  @override
  Future<CoreResult> me() => _invoke('me', const {});

  @override
  Future<CoreResult> get(String path) => _invoke('get', {'path': path});

  @override
  Future<CoreResult> post(String path, JsonMap body) => _invoke('post', {'path': path, 'body': jsonEncode(body)});

  @override
  Future<CoreResult> setToken(String token) => _invoke('setToken', {'token': token});

  @override
  Future<void> dispose() async {
    await _queue;
    final bindings = CoreBindings.open();
    bindings.sessionFree(Pointer<Void>.fromAddress(_address));
  }

  static CoreResult _parseEnvelope(String raw) {
    try {
      final map = jsonDecode(raw) as JsonMap;
      if (map['ok'] == true) return CoreResult.ok(map['data']);
      final e = (map['error'] as JsonMap?) ?? const <String, dynamic>{};
      return CoreResult.fail(CoreError(
        kind: '${e['kind'] ?? 'internal'}',
        status: e['status'] is num ? (e['status'] as num).toInt() : null,
        message: '${e['message'] ?? 'Something went wrong.'}',
        body: e['body'] is JsonMap ? e['body'] as JsonMap : null,
      ));
    } catch (_) {
      return const CoreResult.fail(CoreError(kind: 'internal', message: 'Bad response from the CRM core.'));
    }
  }
}

/// Runs in the worker isolate: reloads the library there (FFI handles are not
/// sendable) and makes one call against the session address.
String _isolateCall(String op, int address, Map<String, String> args) {
  final bindings = CoreBindings.open();
  final session = Pointer<Void>.fromAddress(address);
  final allocations = <Pointer<Utf8>>[];

  Pointer<Utf8> arg(String key) {
    final p = (args[key] ?? '').toNativeUtf8();
    allocations.add(p);
    return p;
  }

  try {
    switch (op) {
      case 'login':
        return bindings.take(bindings.login(session, arg('email'), arg('password'), arg('code'), arg('device')));
      case 'logout':
        return bindings.take(bindings.logout(session));
      case 'me':
        return bindings.take(bindings.me(session));
      case 'setToken':
        return bindings.take(bindings.setToken(session, arg('token')));
      case 'get':
        return bindings.take(bindings.get(session, arg('path')));
      case 'post':
        return bindings.take(bindings.post(session, arg('path'), arg('body')));
      default:
        return '{"ok":false,"error":{"kind":"internal","message":"Unknown core operation."}}';
    }
  } finally {
    for (final p in allocations) {
      malloc.free(p);
    }
  }
}
