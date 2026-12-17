import 'package:crm_mobile/core/models.dart';
import 'package:crm_mobile/ui/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('money groups digits Indian style', () {
    expect(money(999), '₹999.00');
    expect(money(1234.5), '₹1,234.50');
    expect(money(123456), '₹1,23,456.00');
    expect(money(1234567.89), '₹12,34,567.89');
    expect(money(-500), '-₹500.00');
  });

  test('shortDate formats ISO dates and tolerates junk', () {
    expect(shortDate('2026-12-17'), '17 Dec 2026');
    expect(shortDate(null), '—');
    expect(shortDate('not-a-date'), 'not-a-date');
  });

  test('Page parses a Laravel resource collection', () {
    final page = ApiPage.fromJson({
      'data': [
        {'id': 1, 'name': 'Acme', 'status': 'active'},
      ],
      'meta': {'total': 42, 'current_page': 2, 'last_page': 5},
    }, Client.fromJson);

    expect(page.items, hasLength(1));
    expect(page.items.first.name, 'Acme');
    expect(page.total, 42);
    expect(page.currentPage, 2);
    expect(page.lastPage, 5);
  });

  test('UserProfile reads module levels', () {
    final u = UserProfile.fromJson({
      'id': 9,
      'name': 'Ada Lovelace',
      'email': 'ada@example.com',
      'role': 'manager',
      'can': {
        'sales': {'view': true, 'full': false},
        'billing': {'view': false, 'full': false},
      },
    });

    expect(u.initials, 'AL');
    expect(u.canView('sales'), isTrue);
    expect(u.canFull('sales'), isFalse);
    expect(u.canView('billing'), isFalse);
    expect(u.canView('work'), isFalse);
  });
}
