/// Typed models for the API payloads the app renders.
library;

import 'core_api.dart';

// The models' factories speak JsonMap, so callers get the typedef with them.
export 'core_api.dart' show JsonMap;

/// Laravel wraps single-resource responses as `{"data": {...}}` (lists add
/// `meta` next to it). Detail/form loaders use this to get the record itself;
/// already-unwrapped payloads pass through unchanged.
JsonMap unwrapSingle(dynamic data) {
  if (data is Map<String, dynamic>) {
    final inner = data['data'];
    if (inner is Map<String, dynamic>) return inner;
    return data;
  }
  return const <String, dynamic>{};
}

class ServerInfo {
  final String name;
  final String version;

  /// Public demo servers advertise their shared visitor login in the
  /// handshake so the login screen can offer it; null elsewhere.
  final String? demoEmail;
  final String? demoPassword;

  const ServerInfo({required this.name, required this.version, this.demoEmail, this.demoPassword});

  factory ServerInfo.fromJson(JsonMap j) {
    final demo = j['demo'] as JsonMap?;
    return ServerInfo(
      name: '${j['name'] ?? 'CRM'}',
      version: '${j['version'] ?? ''}',
      demoEmail: demo?['email'] as String?,
      demoPassword: demo?['password'] as String?,
    );
  }

  JsonMap toJson() => {'name': name, 'version': version};
}

class UserProfile {
  final int id;
  final String name;
  final String email;
  final String role;
  final String? designation;
  final String? avatarUrl;
  final JsonMap can;

  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.designation,
    this.avatarUrl,
    this.can = const {},
  });

  factory UserProfile.fromJson(JsonMap j) => UserProfile(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: '${j['name'] ?? ''}',
        email: '${j['email'] ?? ''}',
        role: '${j['role'] ?? 'staff'}',
        designation: j['designation'] as String?,
        avatarUrl: j['avatar_url'] as String?,
        can: (j['can'] as JsonMap?) ?? const {},
      );

  JsonMap toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role,
        'designation': designation,
        'avatar_url': avatarUrl,
        'can': can,
      };

  bool canView(String module) => can[module]?['view'] == true;

  bool canFull(String module) => can[module]?['full'] == true;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    final first = parts.isNotEmpty && parts.first.isNotEmpty ? parts.first[0] : '?';
    final second = parts.length > 1 && parts[1].isNotEmpty ? parts[1][0] : '';
    return (first + second).toUpperCase();
  }
}

class Client {
  final int id;
  final String name;
  final String? company;
  final String? email;
  final String? phone;
  final String status;
  final double billed;
  final double collected;

  const Client({required this.id, required this.name, this.company, this.email, this.phone, this.status = 'active', this.billed = 0, this.collected = 0});

  factory Client.fromJson(JsonMap j) => Client(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: '${j['name'] ?? ''}',
        company: j['company'] as String?,
        email: j['email'] as String?,
        phone: j['phone'] as String?,
        status: '${j['status'] ?? 'active'}',
        billed: (j['billed'] as num?)?.toDouble() ?? 0,
        collected: (j['collected'] as num?)?.toDouble() ?? 0,
      );

  String get displayName => (company?.isNotEmpty ?? false) ? company! : name;
}

class Invoice {
  final int id;
  final String number;
  final String? client;
  final int? clientId;
  final String status;
  final double subtotal;
  final double discount;
  final double gstAmount;
  final double total;
  final double paid;
  final double balance;
  final String? issueDate;
  final String? dueDate;
  final List<InvoiceItem> items;

  const Invoice({required this.id, required this.number, this.client, this.clientId, this.status = 'draft', this.subtotal = 0, this.discount = 0, this.gstAmount = 0, this.total = 0, this.paid = 0, this.balance = 0, this.issueDate, this.dueDate, this.items = const []});

  factory Invoice.fromJson(JsonMap j) => Invoice(
        id: (j['id'] as num?)?.toInt() ?? 0,
        number: '${j['number'] ?? ''}',
        client: j['client'] as String?,
        clientId: (j['client_id'] as num?)?.toInt(),
        status: '${j['status'] ?? 'draft'}',
        subtotal: (j['subtotal'] as num?)?.toDouble() ?? 0,
        discount: (j['discount'] as num?)?.toDouble() ?? 0,
        gstAmount: (j['gst_amount'] as num?)?.toDouble() ?? 0,
        total: (j['total'] as num?)?.toDouble() ?? 0,
        paid: (j['paid_amount'] as num?)?.toDouble() ?? 0,
        balance: (j['balance'] as num?)?.toDouble() ?? 0,
        issueDate: j['issue_date'] as String?,
        dueDate: j['due_date'] as String?,
        items: (j['items'] as List? ?? const []).map((e) => InvoiceItem.fromJson(e as JsonMap)).toList(),
      );
}

class InvoiceItem {
  final String description;
  final double qty;
  final double rate;
  final double amount;

  const InvoiceItem({required this.description, this.qty = 1, this.rate = 0, this.amount = 0});

  factory InvoiceItem.fromJson(JsonMap j) => InvoiceItem(
        description: '${j['description'] ?? ''}',
        qty: (j['qty'] as num?)?.toDouble() ?? 0,
        rate: (j['rate'] as num?)?.toDouble() ?? 0,
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
      );
}

class TaskItem {
  final int id;
  final String title;
  final String status;
  final String priority;
  final String? dueDate;
  final String? project;
  final String? assignedTo;
  final String? description;

  const TaskItem({required this.id, required this.title, this.status = 'todo', this.priority = 'medium', this.dueDate, this.project, this.assignedTo, this.description});

  factory TaskItem.fromJson(JsonMap j) => TaskItem(
        id: (j['id'] as num?)?.toInt() ?? 0,
        title: '${j['title'] ?? ''}',
        status: '${j['status'] ?? 'todo'}',
        priority: '${j['priority'] ?? 'medium'}',
        dueDate: j['due_date'] as String?,
        project: j['project'] as String?,
        assignedTo: j['assigned_to'] as String?,
        description: j['description'] as String?,
      );
}

/// One shot of the server's `api/v1/dashboard` payload.
class DashboardSnapshot {
  final JsonMap stats;
  final List<JsonMap> trend;
  final List<JsonMap> recentInvoices;
  final List<JsonMap> overdueInvoices;
  final List<JsonMap> dueTasks;

  const DashboardSnapshot({
    this.stats = const {},
    this.trend = const [],
    this.recentInvoices = const [],
    this.overdueInvoices = const [],
    this.dueTasks = const [],
  });

  factory DashboardSnapshot.fromJson(JsonMap j) {
    List<JsonMap> rows(dynamic v) => ((v as List?) ?? const []).map((e) => e as JsonMap).toList();

    return DashboardSnapshot(
      stats: (j['stats'] as JsonMap?) ?? const {},
      trend: rows(j['trend']),
      recentInvoices: rows(j['recent_invoices']),
      overdueInvoices: rows(j['overdue_invoices']),
      dueTasks: rows(j['due_tasks']),
    );
  }

  double stat(String key) => (stats[key] as num?)?.toDouble() ?? 0;

  int count(String key) => (stats[key] as num?)?.toInt() ?? 0;
}

/// One page of a Laravel API resource collection.
class ApiPage<T> {
  final List<T> items;
  final int total;
  final int currentPage;
  final int lastPage;

  const ApiPage({required this.items, this.total = 0, this.currentPage = 1, this.lastPage = 1});

  factory ApiPage.fromJson(JsonMap j, T Function(JsonMap) fromJson) {
    final meta = (j['meta'] as JsonMap?) ?? const {};
    return ApiPage(
      items: (j['data'] as List? ?? const []).map((e) => fromJson(e as JsonMap)).toList(),
      total: (meta['total'] as num?)?.toInt() ?? 0,
      currentPage: (meta['current_page'] as num?)?.toInt() ?? 1,
      lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
    );
  }
}

class Lead {
  final int id;
  final String name;
  final String? company;
  final String? email;
  final String? phone;
  final String? city;
  final String? source;
  final String stage;
  final double value;
  final String? followUpOn;
  final String? assignedTo;
  final String? notes;

  const Lead({required this.id, required this.name, this.company, this.email, this.phone, this.city, this.source, this.stage = 'new', this.value = 0, this.followUpOn, this.assignedTo, this.notes});

  factory Lead.fromJson(JsonMap j) => Lead(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: '${j['name'] ?? ''}',
        company: j['company'] as String?,
        email: j['email'] as String?,
        phone: j['phone'] as String?,
        city: j['city'] as String?,
        source: j['source'] as String?,
        stage: '${j['stage'] ?? 'new'}',
        value: (j['value'] as num?)?.toDouble() ?? 0,
        followUpOn: j['follow_up_on'] as String?,
        assignedTo: j['assigned_to'] as String?,
        notes: j['notes'] as String?,
      );

  String get displayName => (company?.isNotEmpty ?? false) ? company! : name;
}

class Project {
  final int id;
  final String name;
  final String? description;
  final String? client;
  final String status;
  final double budget;
  final String? startDate;
  final String? dueDate;

  const Project({required this.id, required this.name, this.description, this.client, this.status = 'new', this.budget = 0, this.startDate, this.dueDate});

  factory Project.fromJson(JsonMap j) => Project(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: '${j['name'] ?? ''}',
        description: j['description'] as String?,
        client: j['client'] as String?,
        status: '${j['status'] ?? 'new'}',
        budget: (j['budget'] as num?)?.toDouble() ?? 0,
        startDate: j['start_date'] as String?,
        dueDate: j['due_date'] as String?,
      );
}

class Payment {
  final int id;
  final String number;
  final String? client;
  final String? invoice;
  final String? method;
  final String? reference;
  final double amount;
  final String? paidOn;
  final String? notes;

  const Payment({required this.id, required this.number, this.client, this.invoice, this.method, this.reference, this.amount = 0, this.paidOn, this.notes});

  factory Payment.fromJson(JsonMap j) => Payment(
        id: (j['id'] as num?)?.toInt() ?? 0,
        number: '${j['number'] ?? ''}',
        client: j['client'] as String?,
        invoice: j['invoice'] as String?,
        method: j['method'] as String?,
        reference: j['reference'] as String?,
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        paidOn: j['paid_on'] as String?,
        notes: j['notes'] as String?,
      );
}

class Expense {
  final int id;
  final String number;
  final String title;
  final String? category;
  final String? vendor;
  final String? method;
  final double amount;
  final String? spentOn;
  final String? project;
  final String? notes;
  final String status;

  const Expense({required this.id, required this.number, required this.title, this.category, this.vendor, this.method, this.amount = 0, this.spentOn, this.project, this.notes, this.status = 'pending'});

  factory Expense.fromJson(JsonMap j) => Expense(
        id: (j['id'] as num?)?.toInt() ?? 0,
        number: '${j['number'] ?? ''}',
        title: '${j['title'] ?? ''}',
        category: j['category'] as String?,
        vendor: j['vendor'] as String?,
        method: j['method'] as String?,
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        spentOn: j['spent_on'] as String?,
        project: j['project'] as String?,
        notes: j['notes'] as String?,
        status: '${j['status'] ?? 'pending'}',
      );
}

class Proposal {
  final int id;
  final String number;
  final String? client;
  final String? subject;
  final String status;
  final double total;
  final String? validUntil;
  final String? signedBy;
  final String? signedAt;

  const Proposal({required this.id, required this.number, this.client, this.subject, this.status = 'draft', this.total = 0, this.validUntil, this.signedBy, this.signedAt});

  factory Proposal.fromJson(JsonMap j) => Proposal(
        id: (j['id'] as num?)?.toInt() ?? 0,
        number: '${j['number'] ?? ''}',
        client: j['client'] as String?,
        subject: j['subject'] as String?,
        status: '${j['status'] ?? 'draft'}',
        total: (j['total'] as num?)?.toDouble() ?? 0,
        validUntil: j['valid_until'] as String?,
        signedBy: j['signed_by'] as String?,
        signedAt: j['signed_at'] as String?,
      );
}

class Product {
  final int id;
  final String name;
  final String? sku;
  final String? description;
  final double rate;
  final double? taxRate;
  final String? hsnCode;
  final String? unit;
  final String status;

  const Product({required this.id, required this.name, this.sku, this.description, this.rate = 0, this.taxRate, this.hsnCode, this.unit, this.status = 'active'});

  factory Product.fromJson(JsonMap j) => Product(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: '${j['name'] ?? ''}',
        sku: j['sku'] as String?,
        description: j['description'] as String?,
        rate: (j['rate'] as num?)?.toDouble() ?? 0,
        taxRate: (j['tax_rate'] as num?)?.toDouble(),
        hsnCode: j['hsn_code'] as String?,
        unit: j['unit'] as String?,
        status: '${j['status'] ?? 'active'}',
      );
}
