import 'package:crm_mobile/core/app_state.dart';
import 'package:crm_mobile/core/auth_store.dart';
import 'package:crm_mobile/core/cache_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_core.dart';

void main() {
  Future<(AppState, FakeCore, MemoryCacheStore)> signedIn() async {
    final core = FakeCore();
    final cache = MemoryCacheStore();
    final state = AppState(store: MemoryAuthStore(), createCore: (_) => core, cache: cache);
    final err = await state.signIn(serverUrl: 'https://crm.example.com', email: 'ada@example.com', password: 'secret');
    expect(err, isNull);
    return (state, core, cache);
  }

  test('a cached dashboard is served stale when the network drops', () async {
    final (state, core, _) = await signedIn();

    final online = await state.get('api/v1/dashboard');
    expect(online.ok, isTrue);
    expect(online.stale, isFalse);

    core.offline = true;
    final cached = await state.get('api/v1/dashboard');
    expect(cached.ok, isTrue);
    expect(cached.stale, isTrue);
    expect((cached.data as Map)['stats'], (online.data as Map)['stats']);
  });

  test('uncached paths still fail offline, and deep pages are not cached', () async {
    final (state, core, _) = await signedIn();

    expect((await state.get('api/v1/clients?page=1')).ok, isTrue);
    core.offline = true;

    expect((await state.get('api/v1/clients?page=2')).ok, isFalse, reason: 'page 2 was never cached');
    expect((await state.get('api/v1/clients?page=1')).stale, isTrue);
  });

  test('a successful write clears the cache', () async {
    final (state, core, cache) = await signedIn();

    expect((await state.get('api/v1/dashboard')).ok, isTrue);
    expect(cache.entries, isNotEmpty);

    final posted = await state.post('api/v1/tasks/3/move', {'status': 'done'});
    expect(posted.ok, isTrue);
    expect(cache.entries, isEmpty);

    core.offline = true;
    expect((await state.get('api/v1/dashboard')).ok, isFalse);
  });

  test('memory cache prunes oldest entries past the cap', () async {
    final cache = MemoryCacheStore(maxEntries: 2);
    await cache.write('a', '1');
    await cache.write('b', '2');
    await cache.write('c', '3');
    expect(await cache.read('a'), isNull);
    expect(await cache.read('c'), '3');
  });
}
