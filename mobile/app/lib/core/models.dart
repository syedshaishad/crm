/// Typed models for the API payloads the app renders.
library;

import 'core_api.dart';

// The models' factories speak JsonMap, so callers get the typedef with them.
export 'core_api.dart' show JsonMap;

class ServerInfo {
  final String name;
  final String version;

  const ServerInfo({required this.name, required this.version});

  factory ServerInfo.fromJson(JsonMap j) => ServerInfo(
        name: '${j['name'] ?? 'CRM'}',
        version: '${j['version'] ?? ''}',
      );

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
  final String status;
  final double total;
  final double paid;
  final double balance;
  final String? issueDate;
  final String? dueDate;
  final List<InvoiceItem> items;

  const Invoice({required this.id, required this.number, this.client, this.status = 'draft', this.total = 0, this.paid = 0, this.balance = 0, this.issueDate, this.dueDate, this.items = const []});

  factory Invoice.fromJson(JsonMap j) => Invoice(
        id: (j['id'] as num?)?.toInt() ?? 0,
        number: '${j['number'] ?? ''}',
        client: j['client'] as String?,
        status: '${j['status'] ?? 'draft'}',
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
