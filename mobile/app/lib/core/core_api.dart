/// Platform-neutral contract between the UI and the CRM core.
///
/// Native builds use the Rust core (`session_io.dart`, FFI); web builds use a
/// plain HTTP implementation (`session_web.dart`). Both produce the same
/// JSON envelope (`{ok, data}` / `{ok, error}`), so the UI never branches.
library;

typedef JsonMap = Map<String, dynamic>;

/// Error shape: kind is config | network | http | parse | internal; status is
/// the HTTP code when there was a response; body keeps the server's JSON.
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

  /// True when [data] came from the offline cache instead of the network.
  final bool stale;

  const CoreResult.ok(this.data, {this.stale = false}) : error = null;
  const CoreResult.fail(this.error) : data = null, stale = false;

  bool get ok => error == null;
}

/// What the UI needs from the core. Tests inject a fake instead of the real
/// implementation.
abstract class CoreApi {
  Future<CoreResult> login({required String email, required String password, String code = '', String deviceName = 'Mobile app'});
  Future<CoreResult> logout();
  Future<CoreResult> me();
  Future<CoreResult> get(String path);
  Future<CoreResult> post(String path, JsonMap body);
  Future<CoreResult> put(String path, JsonMap body);
  Future<CoreResult> delete(String path);
  Future<CoreResult> setToken(String token);
  Future<void> dispose();
}
