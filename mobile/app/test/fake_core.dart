import 'package:crm_mobile/core/models.dart';
import 'package:crm_mobile/core/session.dart';

/// In-memory stand-in for the Rust core so widget tests never load a native
/// library. Returns the same JSON envelope shapes the real core produces.
class FakeCore implements CoreApi {
  CoreError? loginError;
  String? token;
  int loginCalls = 0;
  int getCalls = 0;

  static const userJson = {
    'id': 1,
    'name': 'Ada Lovelace',
    'email': 'ada@example.com',
    'role': 'admin',
    'designation': 'Founder',
    'can': {
      'sales': {'view': true, 'full': true},
      'billing': {'view': true, 'full': true},
      'work': {'view': true, 'full': true},
    },
  };

  static const clientJson = {
    'id': 1,
    'name': 'Acme Traders',
    'company': 'Acme Corp',
    'email': 'hello@acme.test',
    'phone': '+91 90000 00000',
    'status': 'active',
    'billed': 59000.0,
    'collected': 20000.0,
  };

  static const invoiceJson = {
    'id': 7,
    'number': 'INV-00007',
    'client': 'Acme Corp',
    'status': 'partial',
    'total': 59000.0,
    'paid_amount': 20000.0,
    'balance': 39000.0,
    'issue_date': '2026-12-01',
    'due_date': '2026-12-15',
  };

  static const taskJson = {
    'id': 3,
    'title': 'Prepare December report',
    'status': 'todo',
    'priority': 'high',
    'due_date': '2026-12-20',
    'project': 'App redesign',
    'assigned_to': 'Ada Lovelace',
  };

  @override
  Future<CoreResult> login({required String email, required String password, String code = '', String deviceName = 'Mobile app'}) async {
    loginCalls++;
    if (loginError != null) return CoreResult.fail(loginError!);
    token = 'tok-1';
    return CoreResult.ok({
      'token': token,
      'user': userJson,
      'server': {'name': 'CRM', 'version': '1.0.0'},
    });
  }

  @override
  Future<CoreResult> logout() async {
    token = null;
    return const CoreResult.ok({'message': 'Signed out.'});
  }

  @override
  Future<CoreResult> me() async => const CoreResult.ok({'user': userJson});

  @override
  Future<CoreResult> get(String path) async {
    getCalls++;
    if (path.startsWith('api/v1/clients/')) {
      return const CoreResult.ok({...clientJson, 'invoices': [invoiceJson]});
    }
    if (path.startsWith('api/v1/clients')) {
      return const CoreResult.ok({
        'data': [clientJson],
        'meta': {'total': 1, 'current_page': 1, 'last_page': 1},
      });
    }
    if (path.startsWith('api/v1/invoices/')) return const CoreResult.ok(invoiceJson);
    if (path.startsWith('api/v1/invoices')) {
      return const CoreResult.ok({
        'data': [invoiceJson],
        'meta': {'total': 1, 'current_page': 1, 'last_page': 1},
      });
    }
    if (path.startsWith('api/v1/tasks/')) return const CoreResult.ok(taskJson);
    if (path.startsWith('api/v1/tasks')) {
      return const CoreResult.ok({
        'data': [taskJson],
        'meta': {'total': 1, 'current_page': 1, 'last_page': 1},
      });
    }
    return const CoreResult.ok({'data': [], 'meta': {'total': 0, 'current_page': 1, 'last_page': 1}});
  }

  @override
  Future<CoreResult> post(String path, JsonMap body) async {
    if (path.startsWith('api/v1/tasks/')) {
      return CoreResult.ok({...taskJson, 'status': body['status'] ?? 'todo'});
    }
    return const CoreResult.ok({'ok': true});
  }

  @override
  Future<CoreResult> setToken(String t) async {
    token = t;
    return const CoreResult.ok({});
  }

  @override
  Future<void> dispose() async {}
}
