import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_store.dart';
import 'cache_store.dart';
import 'models.dart';
import 'session.dart';

/// App-wide session state: restores the saved login, signs in against the
/// customer's server, exposes API calls and signs out.
class AppState extends ChangeNotifier {
  final AuthStore store;
  final CoreApi Function(String baseUrl) createCore;

  CoreApi? _core;
  UserProfile? user;
  ServerInfo? server;
  String? serverUrl;

  /// Survives sign-out so the login screen can prefill it.
  String? lastServer;

  /// Servers used before, newest first.
  List<String> recentServers = const [];

  /// Set once the entered address answered the CRM handshake, so the login
  /// screen can show "Connected to ..." before asking for credentials.
  ServerInfo? detectedServer;
  String? _checkedUrl;

  /// Appearance choice, persisted across launches.
  ThemeMode themeMode = ThemeMode.system;

  bool ready = false;

  AppState({required this.store, required this.createCore, CacheStore? cache}) : _cache = cache;

  final CacheStore? _cache;

  bool get signedIn => user != null;

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    await store.setThemeModeName(mode.name);
    notifyListeners();
  }

  /// The address changed: drop the previous handshake result.
  void forgetDetected() {
    if (detectedServer != null) {
      detectedServer = null;
      notifyListeners();
    }
  }

  /// Restore a previous login from secure storage and validate the token.
  Future<void> restore() async {
    lastServer = await store.lastServer();
    recentServers = await store.recentServers();
    final savedTheme = await store.themeModeName();
    themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == savedTheme,
      orElse: () => ThemeMode.system,
    );
    final saved = await store.read();
    if (saved != null && saved.token.isNotEmpty && saved.serverUrl.isNotEmpty) {
      try {
        final core = createCore(saved.serverUrl);
        await core.setToken(saved.token);
        final res = await core.me();
        if (res.ok) {
          _core = core;
          serverUrl = saved.serverUrl;
          server = saved.server;
          user = UserProfile.fromJson((res.data as JsonMap?)?['user'] as JsonMap? ?? saved.user.toJson());
        } else if (res.error?.isAuthError == true) {
          // Expired or revoked token: ask for credentials again.
          await store.clear();
        } else {
          // Offline or server down: keep the saved identity so the shell
          // renders; the next API call surfaces the error.
          _core = core;
          serverUrl = saved.serverUrl;
          server = saved.server;
          user = saved.user;
        }
      } catch (_) {
        await store.clear();
      }
    }
    ready = true;
    notifyListeners();
  }

  /// Sign in; returns the error to show, or null on success.
  Future<CoreError?> signIn({required String serverUrl, required String email, required String password, String code = ''}) async {
    final CoreApi core;
    try {
      core = createCore(serverUrl);
    } catch (e) {
      return CoreError(kind: 'config', message: 'Could not start the CRM core: $e');
    }
    // Check that the address really is a CRM server before sending
    // credentials to it (once per address - 2FA retries skip it).
    if (_checkedUrl != serverUrl) {
      final hs = await core.get('api/v1/server');
      if (!hs.ok) {
        await core.dispose();
        final detail = hs.error?.message ?? 'No answer.';
        return CoreError(kind: 'config', message: 'That address did not answer as a CRM server. $detail');
      }
      final m = hs.data as JsonMap? ?? const {};
      detectedServer = ServerInfo.fromJson({'name': m['name'], 'version': m['version']});
      _checkedUrl = serverUrl;
      notifyListeners();
    }
    final res = await core.login(email: email, password: password, code: code, deviceName: 'CRM mobile');
    if (!res.ok) {
      await core.dispose();
      return res.error ?? const CoreError(kind: 'internal', message: 'Sign in failed.');
    }
    final data = res.data as JsonMap? ?? const {};
    _core = core;
    this.serverUrl = serverUrl;
    lastServer = serverUrl;
    await store.rememberServer(serverUrl);
    recentServers = await store.addRecentServer(serverUrl);
    server = ServerInfo.fromJson((data['server'] as JsonMap?) ?? const {});
    user = UserProfile.fromJson((data['user'] as JsonMap?) ?? const {});
    await store.save(SavedAuth(token: '${data['token']}', serverUrl: serverUrl, user: user!, server: server!));
    notifyListeners();
    return null;
  }

  Future<void> signOut() async {
    final core = _core;
    if (core != null) {
      try {
        await core.logout();
      } catch (_) {}
      try {
        await core.dispose();
      } catch (_) {}
    }
    await store.clear();
    await _clearCache();
    _core = null;
    user = null;
    server = null;
    lastServer = serverUrl ?? lastServer;
    serverUrl = null;
    notifyListeners();
  }

  Future<CoreResult> get(String path) async {
    final core = _core;
    if (core == null) return _notSignedIn();
    final res = await core.get(path);
    if (res.ok) {
      if (_cacheable(path)) {
        try {
          await _cache?.write(_cacheKey(path), jsonEncode(res.data));
        } catch (_) {
          // Caching must never break a successful read.
        }
      }
      return res;
    }
    // Offline fallback: serve the last good response for this path, flagged
    // stale so screens can say so. Only network failures fall back — auth
    // and validation errors stay visible.
    if (_cacheable(path) && res.error?.kind == 'network') {
      try {
        final raw = await _cache?.read(_cacheKey(path));
        if (raw != null) return CoreResult.ok(jsonDecode(raw), stale: true);
      } catch (_) {}
    }
    return res;
  }

  Future<CoreResult> post(String path, JsonMap body) async {
    final res = await (_core?.post(path, body) ?? _notSignedIn());
    if (res.ok) await _clearCache();
    return res;
  }

  Future<CoreResult> put(String path, JsonMap body) async {
    final res = await (_core?.put(path, body) ?? _notSignedIn());
    if (res.ok) await _clearCache();
    return res;
  }

  Future<CoreResult> delete(String path) async {
    final res = await (_core?.delete(path) ?? _notSignedIn());
    if (res.ok) await _clearCache();
    return res;
  }

  Future<void> _clearCache() async {
    try {
      await _cache?.clearAll();
    } catch (_) {}
  }

  String _cacheKey(String path) => '${serverUrl ?? ''}#${user?.id ?? 0}#$path';

  /// Dashboard, first pages of the registers and single opened records are
  /// worth keeping offline; deep pages and searches are not.
  bool _cacheable(String path) {
    if (path == 'api/v1/dashboard') return true;
    final firstPage = !path.contains('page=') || path.contains('page=1');
    if (!firstPage) return false;
    return RegExp(r'^api/v1/(clients|invoices|tasks|leads|projects|payments|expenses|proposals|products)(/\d+)?(\?.*)?$').hasMatch(path);
  }

  static Future<CoreResult> _notSignedIn() async =>
      const CoreResult.fail(CoreError(kind: 'config', message: 'Not signed in.'));
}
