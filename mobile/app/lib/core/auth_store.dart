import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models.dart';

/// What we keep between launches: the API token plus enough identity to show
/// the app instantly (the server is re-checked on restore).
class SavedAuth {
  final String token;
  final String serverUrl;
  final UserProfile user;
  final ServerInfo server;

  const SavedAuth({required this.token, required this.serverUrl, required this.user, required this.server});

  JsonMap toJson() => {'token': token, 'server_url': serverUrl, 'user': user.toJson(), 'server': server.toJson()};

  factory SavedAuth.fromJson(JsonMap j) => SavedAuth(
        token: '${j['token'] ?? ''}',
        serverUrl: '${j['server_url'] ?? ''}',
        user: UserProfile.fromJson((j['user'] as JsonMap?) ?? const {}),
        server: ServerInfo.fromJson((j['server'] as JsonMap?) ?? const {}),
      );
}

/// Persistence for the signed-in session. The real one lives in the device
/// keychain/keystore; tests use [MemoryAuthStore].
abstract class AuthStore {
  Future<SavedAuth?> read();
  Future<void> save(SavedAuth auth);
  Future<void> clear();

  /// Server address remembered across sign-outs (prefilled on the login screen).
  Future<String?> lastServer();
  Future<void> rememberServer(String url);

  /// Recently used servers, newest first (quick switching between installs).
  Future<List<String>> recentServers();
  Future<List<String>> addRecentServer(String url);

  /// Persisted appearance choice: 'system' | 'light' | 'dark'.
  Future<String?> themeModeName();
  Future<void> setThemeModeName(String name);
}

class SecureAuthStore implements AuthStore {
  static const _storage = FlutterSecureStorage();
  static const _key = 'crm.auth';
  static const _serverKey = 'crm.last_server';
  static const _serversKey = 'crm.recent_servers';
  static const _themeKey = 'crm.theme_mode';

  @override
  Future<SavedAuth?> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null || raw.isEmpty) return null;
    try {
      return SavedAuth.fromJson(jsonDecode(raw) as JsonMap);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(SavedAuth auth) => _storage.write(key: _key, value: jsonEncode(auth.toJson()));

  @override
  Future<void> clear() => _storage.delete(key: _key);

  @override
  Future<String?> lastServer() => _storage.read(key: _serverKey);

  @override
  Future<void> rememberServer(String url) => _storage.write(key: _serverKey, value: url);

  @override
  Future<List<String>> recentServers() async {
    final raw = await _storage.read(key: _serversKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      return (jsonDecode(raw) as List).map((e) => '$e').toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<List<String>> addRecentServer(String url) async {
    // recentServers() returns a const [] when empty: copy before mutating,
    // or a first-ever sign-in throws after the server already accepted it.
    final list = List<String>.from(await recentServers());
    list.remove(url);
    list.insert(0, url);
    final kept = list.take(5).toList();
    await _storage.write(key: _serversKey, value: jsonEncode(kept));
    return kept;
  }

  @override
  Future<String?> themeModeName() => _storage.read(key: _themeKey);

  @override
  Future<void> setThemeModeName(String name) => _storage.write(key: _themeKey, value: name);
}

/// In-memory store for tests and desktop previews.
class MemoryAuthStore implements AuthStore {
  SavedAuth? saved;
  String? server;
  String? theme;
  List<String> servers = [];

  MemoryAuthStore([this.saved, this.server]);

  @override
  Future<SavedAuth?> read() async => saved;

  @override
  Future<void> save(SavedAuth auth) async => saved = auth;

  @override
  Future<void> clear() async => saved = null;

  @override
  Future<String?> lastServer() async => server;

  @override
  Future<void> rememberServer(String url) async => server = url;

  @override
  Future<List<String>> recentServers() async => servers;

  @override
  Future<List<String>> addRecentServer(String url) async {
    servers.remove(url);
    servers.insert(0, url);
    servers = servers.take(5).toList();
    return servers;
  }

  @override
  Future<String?> themeModeName() async => theme;

  @override
  Future<void> setThemeModeName(String name) async => theme = name;
}
