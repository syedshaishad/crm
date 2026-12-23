import 'package:crm_mobile/core/auth_store.dart';
import 'package:crm_mobile/core/models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // In-memory stand-in for the platform secure-storage channel.
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  final backing = <String, String>{};

  setUp(() {
    backing.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      final args = (call.arguments as Map?) ?? const {};
      final key = args['key'] as String?;
      switch (call.method) {
        case 'read':
          return backing[key];
        case 'write':
          backing[key!] = args['value'] as String;
          return null;
        case 'delete':
          backing.remove(key);
          return null;
        case 'deleteAll':
          backing.clear();
          return null;
        default:
          return null;
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  test('first recent server can be added to empty storage', () async {
    final store = SecureAuthStore();
    // Regression: read() returned a const [] here and remove() threw
    // "Cannot remove from an unmodifiable list" during sign-in.
    expect(await store.addRecentServer('https://crm.example.com'), ['https://crm.example.com']);
    expect(await store.recentServers(), ['https://crm.example.com']);
  });

  test('recent servers are newest-first, de-duplicated and capped', () async {
    final store = SecureAuthStore();
    for (final s in ['https://a.test', 'https://b.test', 'https://a.test']) {
      await store.addRecentServer(s);
    }
    expect(await store.recentServers(), ['https://a.test', 'https://b.test']);
  });

  test('saved auth round-trips through the channel', () async {
    final store = SecureAuthStore();
    final auth = SavedAuth(
      token: 'tok-1',
      serverUrl: 'https://crm.example.com',
      user: UserProfile.fromJson({'id': 1, 'name': 'Ada', 'email': 'ada@example.com', 'role': 'admin', 'can': <String, dynamic>{}}),
      server: ServerInfo.fromJson({'name': 'CRM', 'version': '1.0.0'}),
    );
    await store.save(auth);
    final loaded = await store.read();
    expect(loaded?.token, 'tok-1');
    expect(loaded?.user.email, 'ada@example.com');
    await store.clear();
    expect(await store.read(), isNull);
  });
}
