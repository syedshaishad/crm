import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persistent cache for read responses (dashboard, first list pages, opened
/// details), so the app still opens offline with the last known data.
/// Keys are scoped per server+user by [AppState]; values are the exact JSON
/// bodies the core returned.
abstract class CacheStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> clearAll();
}

/// Real store: the device keychain/keystore, with a small FIFO index so the
/// cache stays bounded.
class SecureCacheStore implements CacheStore {
  static const _storage = FlutterSecureStorage();
  static const _indexKey = 'crm.cache.index';
  static const _prefix = 'crm.cache.entry.';

  final int maxEntries;

  SecureCacheStore({this.maxEntries = 24});

  Future<List<String>> _index() async {
    final raw = await _storage.read(key: _indexKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List).map((e) => '$e').toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<String?> read(String key) => _storage.read(key: '$_prefix$key');

  @override
  Future<void> write(String key, String value) async {
    await _storage.write(key: '$_prefix$key', value: value);
    final index = await _index();
    index.remove(key);
    index.add(key);
    while (index.length > maxEntries) {
      final oldest = index.removeAt(0);
      await _storage.delete(key: '$_prefix$oldest');
    }
    await _storage.write(key: _indexKey, value: jsonEncode(index));
  }

  @override
  Future<void> clearAll() async {
    for (final key in await _index()) {
      await _storage.delete(key: '$_prefix$key');
    }
    await _storage.delete(key: _indexKey);
  }
}

/// In-memory store for tests and desktop previews.
class MemoryCacheStore implements CacheStore {
  final Map<String, String> entries = {};
  final int maxEntries;

  MemoryCacheStore({this.maxEntries = 24});

  @override
  Future<String?> read(String key) async => entries[key];

  @override
  Future<void> write(String key, String value) async {
    entries.remove(key);
    entries[key] = value;
    while (entries.length > maxEntries) {
      entries.remove(entries.keys.first);
    }
  }

  @override
  Future<void> clearAll() async => entries.clear();
}
