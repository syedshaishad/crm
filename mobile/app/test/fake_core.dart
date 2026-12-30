import 'package:crm_mobile/core/session.dart';

/// In-memory stand-in for the CRM core so widget tests never load a native
/// library. Returns the same JSON envelope shapes the real core produces.
class FakeCore implements CoreApi {
  CoreError? loginError;
  CoreError? serverError;
  bool offline = false;
  final List<String> deletedPaths = [];
  String? token;
  int loginCalls = 0;
  int getCalls = 0;
  String invoiceStatus = 'draft';
  Map<String, dynamic>? lastInvoiceCreate;
  final List<Map<String, dynamic>> leads = [
    {..._leadBase, 'stage': 'new'},
  ];
  final List<Map<String, dynamic>> clients = [
    Map.of(clientJson),
  ];
  final List<Map<String, dynamic>> expenses = [
    Map.of(expenseJson),
  ];

  String get leadStage => '${leads.first['stage']}';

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

  static const _invoiceBase = {
    'id': 7,
    'number': 'INV-00007',
    'client': 'Acme Corp',
    'client_id': 1,
    'subtotal': 50000.0,
    'discount': 0.0,
    'gst_amount': 9000.0,
    'total': 59000.0,
    'paid_amount': 20000.0,
    'balance': 39000.0,
    'issue_date': '2026-12-01',
    'due_date': '2026-12-15',
    'items': [
      {'description': 'Website design', 'qty': 1.0, 'rate': 50000.0, 'amount': 50000.0},
      {'description': 'Hosting', 'qty': 1.0, 'rate': 9000.0, 'amount': 9000.0},
    ],
  };

  Map<String, dynamic> get invoiceJson => {..._invoiceBase, 'status': invoiceStatus};

  static const _leadBase = {
    'id': 1,
    'name': 'Kiran Rao',
    'company': 'Globex',
    'email': 'kiran@globex.test',
    'phone': '+91 98888 77777',
    'city': 'Pune',
    'source': 'referral',
    'value': 120000.0,
    'assigned_to': 'Ada Lovelace',
  };

  Map<String, dynamic> get leadJson => leads.first;

  static const dashboardJson = {
    'stats': {
      'clients': 1, 'projects': 1, 'open_tasks': 1, 'unpaid_invoices': 1,
      'billed': 59000.0, 'collected': 20000.0, 'outstanding': 39000.0,
      'overdue': 0.0, 'collection_rate': 34, 'expenses': 1200.0, 'pipeline': 120000.0,
    },
    'trend': [
      {'label': 'Jul', 'revenue': 100.0, 'expenses': 50.0},
      {'label': 'Aug', 'revenue': 200.0, 'expenses': 80.0},
      {'label': 'Sep', 'revenue': 150.0, 'expenses': 60.0},
      {'label': 'Oct', 'revenue': 300.0, 'expenses': 90.0},
      {'label': 'Nov', 'revenue': 250.0, 'expenses': 70.0},
      {'label': 'Dec', 'revenue': 400.0, 'expenses': 120.0},
    ],
    'recent_invoices': [
      {'id': 7, 'number': 'INV-00007', 'client': 'Acme Corp', 'status': 'draft', 'total': 59000.0, 'balance': 39000.0},
    ],
    'overdue_invoices': <Map<String, dynamic>>[],
    'due_tasks': [
      {'id': 3, 'title': 'Prepare December report', 'status': 'todo', 'due_date': '2026-12-20'},
    ],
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

  static const projectJson = {'id': 2, 'name': 'App redesign', 'client': 'Acme Corp', 'status': 'in_progress', 'budget': 250000.0};

  static const paymentJson = {'id': 4, 'number': 'PAY-00004', 'client': 'Acme Corp', 'invoice': 'INV-00007', 'method': 'upi', 'amount': 20000.0, 'paid_on': '2026-12-02'};

  static const expenseJson = {'id': 5, 'number': 'EXP-00005', 'title': 'Domain renewal', 'category': 'hosting', 'vendor': 'Namecheap', 'method': 'card', 'amount': 1200.0, 'spent_on': '2026-12-03', 'status': 'approved'};

  static const proposalJson = {
    'id': 6,
    'number': 'PROP-00006',
    'client': 'Acme Corp',
    'client_id': 1,
    'subject': 'Website revamp',
    'status': 'draft',
    'total': 80000.0,
    'valid_until': '2026-12-31',
    'items': [
      {'description': 'Design work', 'qty': 1.0, 'rate': 5000.0, 'amount': 5000.0},
    ],
  };

  final List<Map<String, dynamic>> proposals = [
    Map.of(proposalJson),
    {...proposalJson, 'id': 9, 'number': 'PROP-00009', 'status': 'accepted', 'signed_by': 'Acme Corp', 'signed_at': '2026-12-10'},
  ];
  int convertedCount = 0;
  Map<String, dynamic>? lastProposalCreate;
  Map<String, dynamic>? lastProposalUpdate;

  static const productJson = {'id': 8, 'name': 'Managed hosting', 'sku': 'HOST-1', 'rate': 2500.0, 'tax_rate': 18.0, 'hsn_code': '9983', 'unit': 'NOS', 'status': 'active'};

  Map<String, dynamic> _page(List<Map<String, dynamic>> rows) => {
        'data': rows,
        'meta': {'total': rows.length, 'current_page': 1, 'last_page': 1},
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
    if (path.startsWith('api/v1/server')) {
      if (serverError != null) return CoreResult.fail(serverError!);
      return const CoreResult.ok({
        'ok': true,
        'product': 'crm',
        'name': 'CRM',
        'version': '1.0.0',
        'demo': {'email': 'demo@demo.local', 'password': 'Demo1234!'},
      });
    }
    if (offline) return const CoreResult.fail(CoreError(kind: 'network', message: 'Could not reach the server.'));
    if (path.startsWith('api/v1/dashboard')) return const CoreResult.ok(dashboardJson);
    if (path.startsWith('api/v1/clients/')) {
      final id = int.tryParse(path.split('/').last) ?? 0;
      final c = clients.firstWhere((row) => row['id'] == id, orElse: () => clients.first);
      // Laravel wraps single resources in {"data": {...}} — mimic that here.
      return CoreResult.ok({'data': {...c, 'invoices': [invoiceJson]}});
    }
    if (path.startsWith('api/v1/clients')) return CoreResult.ok(_page(clients));
    if (path.contains('/public-link')) {
      return const CoreResult.ok({'url': 'https://crm.example.com/invoices/view/inv-tok-1'});
    }
    if (path.startsWith('api/v1/invoices/')) return CoreResult.ok({'data': invoiceJson});
    if (path.startsWith('api/v1/invoices')) return CoreResult.ok(_page([invoiceJson]));
    if (path.startsWith('api/v1/tasks/')) return const CoreResult.ok({'data': taskJson});
    if (path.startsWith('api/v1/tasks')) return CoreResult.ok(_page([taskJson]));
    if (path.startsWith('api/v1/leads/')) {
      final id = int.tryParse(path.split('/').last) ?? 0;
      return CoreResult.ok({'data': leads.firstWhere((row) => row['id'] == id, orElse: () => leads.first)});
    }
    if (path.startsWith('api/v1/leads')) return CoreResult.ok(_page(leads));
    if (path.startsWith('api/v1/projects/')) return const CoreResult.ok({'data': projectJson});
    if (path.startsWith('api/v1/projects')) return CoreResult.ok(_page([projectJson]));
    if (path.startsWith('api/v1/payments/')) return const CoreResult.ok({'data': paymentJson});
    if (path.startsWith('api/v1/payments')) return CoreResult.ok(_page([paymentJson]));
    if (path.startsWith('api/v1/expenses/')) {
      final id = int.tryParse(path.split('/').last) ?? 0;
      return CoreResult.ok({'data': expenses.firstWhere((row) => row['id'] == id, orElse: () => expenses.first)});
    }
    if (path.startsWith('api/v1/expenses')) return CoreResult.ok(_page(expenses));
    if (path.contains('/sign-link')) {
      return const CoreResult.ok({'sign_token': 'tok-send-123', 'url': 'https://crm.example.com/proposals/sign/tok-send-123'});
    }
    if (path.startsWith('api/v1/proposals/')) {
      final id = int.tryParse(path.split('/').last) ?? 0;
      return CoreResult.ok({'data': proposals.firstWhere((row) => row['id'] == id, orElse: () => proposals.first)});
    }
    if (path.startsWith('api/v1/proposals')) return CoreResult.ok(_page(proposals));
    if (path.startsWith('api/v1/products/')) return const CoreResult.ok({'data': productJson});
    if (path.startsWith('api/v1/products')) return CoreResult.ok(_page([productJson]));
    return const CoreResult.ok({'data': [], 'meta': {'total': 0, 'current_page': 1, 'last_page': 1}});
  }

  @override
  Future<CoreResult> post(String path, JsonMap body) async {
    if (path.startsWith('api/v1/tasks/')) {
      return CoreResult.ok({'data': {...taskJson, 'status': body['status'] ?? 'todo'}});
    }
    if (path.startsWith('api/v1/leads/') && path.endsWith('/move')) {
      leads.first['stage'] = '${body['stage'] ?? leads.first['stage']}';
      return CoreResult.ok(leadJson);
    }
    if (path == 'api/v1/leads') {
      final row = {..._leadBase, 'id': 50, ...body};
      leads.add(row);
      return CoreResult.ok(row);
    }
    if (path == 'api/v1/clients') {
      final row = {...clientJson, 'id': 60, ...body};
      clients.add(row);
      return CoreResult.ok(row);
    }
    if (path == 'api/v1/expenses') {
      final row = {...expenseJson, 'id': 70, ...body};
      expenses.add(row);
      return CoreResult.ok(row);
    }
    if (path.startsWith('api/v1/invoices/') && path.endsWith('/sent')) {
      invoiceStatus = 'sent';
      return CoreResult.ok({'data': invoiceJson});
    }
    if (path == 'api/v1/invoices') {
      lastInvoiceCreate = body;
      return CoreResult.ok(invoiceJson);
    }
    if (path == 'api/v1/proposals') {
      lastProposalCreate = body;
      final row = {...proposalJson, 'id': 80, ...body};
      proposals.add(row);
      return CoreResult.ok(row);
    }
    if (path == 'api/v1/payments') {
      return CoreResult.ok({...paymentJson, 'id': 9, 'amount': body['amount'] ?? 0});
    }
    if (path.startsWith('api/v1/proposals/') && path.endsWith('/send')) {
      final id = int.tryParse(path.split('/')[3]) ?? 0;
      final row = proposals.firstWhere((row) => row['id'] == id, orElse: () => proposals.first);
      row['status'] = 'sent';
      return CoreResult.ok({'data': row, 'sign_token': 'tok-send-123'});
    }
    if (path.startsWith('api/v1/proposals/') && path.endsWith('/convert')) {
      convertedCount++;
      final id = int.tryParse(path.split('/')[3]) ?? 0;
      final row = proposals.firstWhere((row) => row['id'] == id, orElse: () => proposals.first);
      row['status'] = 'invoiced';
      return CoreResult.ok({'data': invoiceJson});
    }
    return const CoreResult.ok({'ok': true});
  }

  @override
  Future<CoreResult> put(String path, JsonMap body) async {
    if (path.startsWith('api/v1/proposals/')) {
      lastProposalUpdate = body;
      final id = int.tryParse(path.split('/').last) ?? 0;
      final row = proposals.firstWhere((row) => row['id'] == id, orElse: () => proposals.first);
      row.addAll(body);
      return CoreResult.ok(row);
    }
    if (path.startsWith('api/v1/leads/')) {
      final id = int.tryParse(path.split('/').last) ?? 0;
      final row = leads.firstWhere((row) => row['id'] == id, orElse: () => leads.first);
      row.addAll(body);
      return CoreResult.ok(row);
    }
    if (path.startsWith('api/v1/clients/')) {
      final id = int.tryParse(path.split('/').last) ?? 0;
      final row = clients.firstWhere((row) => row['id'] == id, orElse: () => clients.first);
      row.addAll(body);
      return CoreResult.ok(row);
    }
    if (path.startsWith('api/v1/tasks/')) {
      return CoreResult.ok({...taskJson, ...body});
    }
    return const CoreResult.ok({'ok': true});
  }

  @override
  Future<CoreResult> delete(String path) async {
    deletedPaths.add(path);
    final id = int.tryParse(path.split('/').last) ?? 0;
    if (path.startsWith('api/v1/clients/')) clients.removeWhere((row) => row['id'] == id);
    if (path.startsWith('api/v1/leads/')) leads.removeWhere((row) => row['id'] == id);
    if (path.startsWith('api/v1/expenses/')) expenses.removeWhere((row) => row['id'] == id);
    if (path.startsWith('api/v1/proposals/')) proposals.removeWhere((row) => row['id'] == id);
    return const CoreResult.ok({'message': 'Deleted.'});
  }

  @override
  Future<CoreResult> setToken(String t) async {
    token = t;
    return const CoreResult.ok({});
  }

  @override
  Future<void> dispose() async {}
}
