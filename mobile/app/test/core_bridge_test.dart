import 'package:crm_mobile/core/session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the Rust core answers through the isolate bridge', () async {
    CoreApi core;
    try {
      // No server on that port: the call must reach Rust and come back as a
      // structured network error - not as an isolate-send exception.
      core = openCore('http://127.0.0.1:59999');
    } catch (_) {
      markTestSkipped('Rust core library not on PATH (crm_core.dll)');
      return;
    }

    final res = await core.login(email: 'x@example.test', password: 'y');
    expect(res.ok, isFalse);
    expect(res.error, isNotNull);
    expect(res.error!.kind, 'network', reason: 'reached Rust and got its error envelope');
    expect(res.error!.message, isNot(contains('unreachable')));

    final del = await core.delete('api/v1/clients/1');
    expect(del.ok, isFalse);
    expect(del.error!.kind, 'network');

    await core.dispose();
  });
}
