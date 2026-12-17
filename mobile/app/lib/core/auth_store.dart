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
}

class SecureAuthStore implements AuthStore {
  static const _storage = FlutterSecureStorage();
  static const _key = 'crm.auth';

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
}

/// In-memory store for tests and desktop previews.
class MemoryAuthStore implements AuthStore {
  SavedAuth? saved;

  MemoryAuthStore([this.saved]);

  @override
  Future<SavedAuth?> read() async => saved;

  @override
  Future<void> save(SavedAuth auth) async => saved = auth;

  @override
  Future<void> clear() async => saved = null;
}
