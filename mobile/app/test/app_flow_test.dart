import 'package:crm_mobile/core/app_state.dart';
import 'package:crm_mobile/core/auth_store.dart';
import 'package:crm_mobile/core/models.dart';
import 'package:crm_mobile/core/session.dart';
import 'package:crm_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_core.dart';

void main() {
  Future<AppState> boot(WidgetTester tester, FakeCore core, {MemoryAuthStore? store}) async {
    final state = AppState(store: store ?? MemoryAuthStore(), createCore: (_) => core);
    await tester.pumpWidget(CrmApp(state: state));
    await state.restore();
    await tester.pumpAndSettle();
    return state;
  }

  Future<void> signIn(WidgetTester tester) async {
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'https://crm.example.com');
    await tester.enterText(fields.at(1), 'ada@example.com');
    await tester.enterText(fields.at(2), 'secret');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
  }

  testWidgets('sign in reaches the dashboard and the core lists', (tester) async {
    final core = FakeCore();
    final store = MemoryAuthStore();
    await boot(tester, core, store: store);

    expect(find.text('Sign in to your server'), findsOneWidget);
    await signIn(tester);

    // Dashboard: greeting, server version, metric counts from meta.total.
    expect(find.textContaining('Welcome back, Ada'), findsOneWidget);
    expect(find.textContaining('CRM · v1.0.0'), findsOneWidget);
    expect(find.text('1'), findsWidgets);
    expect(store.saved?.token, 'tok-1');

    // Clients tab shows the register row.
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Clients')));
    await tester.pumpAndSettle();
    expect(find.text('Acme Corp'), findsOneWidget);

    // Invoices tab shows the invoice with its balance.
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Invoices')));
    await tester.pumpAndSettle();
    expect(find.text('INV-00007'), findsOneWidget);

    // Tasks tab shows the task.
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Tasks')));
    await tester.pumpAndSettle();
    expect(find.text('Prepare December report'), findsOneWidget);
  });

  testWidgets('wrong credentials show the server error and stay on login', (tester) async {
    final core = FakeCore()..loginError = const CoreError(kind: 'http', status: 401, message: 'Invalid credentials.');
    await boot(tester, core);

    await signIn(tester);

    expect(find.text('Invalid credentials.'), findsOneWidget);
    expect(find.text('Sign in to your server'), findsOneWidget);
  });

  testWidgets('two-factor prompt appears when the server asks for a code', (tester) async {
    final core = FakeCore()
      ..loginError = const CoreError(kind: 'http', status: 401, message: 'Two-factor code required.', body: {'twofa': true});
    await boot(tester, core);

    await signIn(tester);

    expect(find.text('Two-factor code'), findsOneWidget);
    expect(find.text('Two-factor code required.'), findsOneWidget);
  });

  testWidgets('a saved login restores straight into the app', (tester) async {
    final core = FakeCore();
    final store = MemoryAuthStore(SavedAuth(
      token: 'tok-saved',
      serverUrl: 'https://crm.example.com',
      user: UserProfile.fromJson(FakeCore.userJson),
      server: ServerInfo.fromJson({'name': 'CRM', 'version': '1.0.0'}),
    ));
    await boot(tester, core, store: store);

    expect(find.textContaining('Welcome back, Ada'), findsOneWidget);
    expect(core.token, 'tok-saved');
  });

  testWidgets('signing out returns to the login gate and clears the store', (tester) async {
    final core = FakeCore();
    final store = MemoryAuthStore();
    await boot(tester, core, store: store);
    await signIn(tester);

    await tester.tap(find.descendant(of: find.byType(AppBar), matching: find.byType(CircleAvatar)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(find.text('Sign in to your server'), findsOneWidget);
    expect(store.saved, isNull);
  });
}
