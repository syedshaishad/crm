import 'package:crm_mobile/core/app_state.dart';
import 'package:crm_mobile/core/auth_store.dart';
import 'package:crm_mobile/core/models.dart';
import 'package:crm_mobile/core/session.dart';
import 'package:crm_mobile/main.dart';
import 'package:material_ui/material_ui.dart';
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

  testWidgets('the demo chip fills the demo credentials after a failed attempt', (tester) async {
    final core = FakeCore()..loginError = const CoreError(kind: 'http', status: 401, message: 'Invalid credentials.');
    await boot(tester, core);
    await signIn(tester);
    expect(find.text('Demo account — tap to fill'), findsOneWidget);

    core.loginError = null;
    await tester.tap(find.text('Demo account — tap to fill'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Welcome back, Ada'), findsOneWidget);
  });

  testWidgets('wrong credentials show the server error and stay on login', (tester) async {
    final core = FakeCore()..loginError = const CoreError(kind: 'http', status: 401, message: 'Invalid credentials.');
    await boot(tester, core);

    await signIn(tester);

    expect(find.text('Invalid credentials.'), findsOneWidget);
    expect(find.text('Sign in to your server'), findsOneWidget);
    // The handshake succeeded before the credentials were rejected.
    expect(find.textContaining('Connected to CRM'), findsOneWidget);
  });

  testWidgets('an address that is not a CRM server is rejected before credentials are sent', (tester) async {
    final core = FakeCore()..serverError = const CoreError(kind: 'network', message: 'Could not reach the server.');
    await boot(tester, core);

    await signIn(tester);

    expect(find.textContaining('did not answer as a CRM server'), findsOneWidget);
    expect(core.loginCalls, 0);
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

  testWidgets('the shell renders in dark mode too', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    expect(find.textContaining('Welcome back, Ada'), findsOneWidget);
    // The dashboard surfaces come from the theme, not hardcoded white.
    final context = tester.element(find.textContaining('Welcome back, Ada'));
    expect(Theme.of(context).brightness, Brightness.dark);

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Clients')));
    await tester.pumpAndSettle();
    expect(find.text('Acme Corp'), findsOneWidget);
  });

  testWidgets('the More grid opens the extra registers and a lead can move stage', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('More')));
    await tester.pumpAndSettle();
    expect(find.text('Leads'), findsOneWidget);
    expect(find.text('Expenses'), findsOneWidget);

    await tester.tap(find.text('Leads'));
    await tester.pumpAndSettle();
    expect(find.text('Globex'), findsOneWidget);

    await tester.tap(find.text('Globex'));
    await tester.pumpAndSettle();
    expect(find.text('Move stage'), findsOneWidget);

    // 'won' appears once (the chip); after the move the header badge also says it.
    await tester.tap(find.text('won'));
    await tester.pumpAndSettle();
    expect(core.leadStage, 'won');
    expect(find.text('won'), findsNWidgets(2));
  });

  testWidgets('a draft invoice can be marked sent from its detail screen', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Invoices')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('INV-00007'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Mark sent'), 200);
    await tester.pumpAndSettle();
    expect(find.text('Mark sent'), findsOneWidget);

    await tester.tap(find.text('Mark sent'));
    await tester.pumpAndSettle();

    expect(core.invoiceStatus, 'sent');
    expect(find.text('Mark sent'), findsNothing);
    await tester.scrollUntilVisible(find.text('Record payment'), 200);
    await tester.pumpAndSettle();
    expect(find.text('Record payment'), findsOneWidget);
  });

  testWidgets('a client can be created from the Clients tab', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Clients')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('New client'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'NewCo');
    await tester.tap(find.text('Create client'));
    await tester.pumpAndSettle();

    expect(core.clients.any((c) => c['name'] == 'NewCo'), isTrue);
    // Title and subtitle both fall back to the name for a bare client.
    expect(find.text('NewCo'), findsWidgets);
  });

  testWidgets('a lead can be edited from its detail screen', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('More')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leads'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Globex'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Edit lead'));
    await tester.pumpAndSettle();

    // Second field of the lead form is Company.
    await tester.enterText(find.byType(TextFormField).at(1), 'Globex Updated');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Globex Updated'), findsOneWidget);
  });

  testWidgets('an expense can be created from its register', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('More')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expenses'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'Office chairs');
    await tester.enterText(find.byType(TextFormField).at(2), '15000');
    await tester.tap(find.text('Create expense'));
    await tester.pumpAndSettle();

    expect(core.expenses.any((e) => e['title'] == 'Office chairs'), isTrue);
    expect(find.text('Office chairs'), findsOneWidget);
  });

  testWidgets('an invoice can be created with a line item', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Invoices')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New invoice'));
    await tester.pumpAndSettle();

    // Client dropdown.
    await tester.tap(find.byType(DropdownButtonFormField<int>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Acme Corp').last);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.widgetWithText(TextFormField, 'Description *'), 200, scrollable: find.byType(Scrollable).first);
    await tester.enterText(find.widgetWithText(TextFormField, 'Description *'), 'Consulting');
    await tester.enterText(find.widgetWithText(TextFormField, 'Rate (₹)'), '5000');
    await tester.tap(find.text('Create invoice'));
    await tester.pumpAndSettle();

    final sent = core.lastInvoiceCreate;
    expect(sent, isNotNull);
    expect(sent!['client_id'], 1);
    final items = sent['items'] as List;
    expect(items, hasLength(1));
    expect(items.first['description'], 'Consulting');
    expect(items.first['rate'], 5000.0);
  });

  testWidgets('a draft proposal can be edited with its items prefilled', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('More')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proposals'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PROP-00006'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Edit proposal'));
    await tester.pumpAndSettle();

    // The existing line item comes back from the server into the form.
    await tester.scrollUntilVisible(find.widgetWithText(TextFormField, 'Design work'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.widgetWithText(TextFormField, 'Design work'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Rate (₹)'), '6000');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    final updated = core.lastProposalUpdate;
    expect(updated, isNotNull);
    expect((updated!['items'] as List).first['rate'], 6000.0);
  });

  testWidgets('an expense can be deleted from its detail screen', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('More')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expenses'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Domain renewal'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete expense'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this record?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(core.deletedPaths, contains('api/v1/expenses/5'));
    expect(core.expenses, isEmpty);
    // Back on the register, now empty.
    expect(find.text('No expenses yet'), findsOneWidget);
  });

  testWidgets('cancelling a client delete keeps the record', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Clients')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Acme Corp'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete client'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(core.deletedPaths, isEmpty);
    expect(core.clients, hasLength(1));
    expect(find.text('Acme Corp'), findsWidgets);
  });

  testWidgets('an accepted proposal converts to an invoice and opens it', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('More')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proposals'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('PROP-00009'));
    await tester.pumpAndSettle();
    expect(find.text('Convert to invoice'), findsOneWidget);

    await tester.tap(find.text('Convert to invoice'));
    await tester.pumpAndSettle();

    expect(core.convertedCount, 1);
    // Landed on the new invoice's detail screen.
    expect(find.text('INV-00007'), findsWidgets);

    // Back on the proposal: it now reads as invoiced.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('View invoice'), findsOneWidget);
  });

  testWidgets('global search finds records across registers', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'acme');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(find.text('Clients'), findsWidgets);
    expect(find.text('Acme Corp'), findsWidgets);
    expect(find.text('INV-00007'), findsWidgets);
  });

  testWidgets('the appearance setting overrides the system theme', (tester) async {
    final core = FakeCore();
    final state = await boot(tester, core);
    await signIn(tester);

    await state.setThemeMode(ThemeMode.dark);
    await tester.pumpAndSettle();

    final context = tester.element(find.textContaining('Welcome back, Ada'));
    expect(Theme.of(context).brightness, Brightness.dark);
  });

  testWidgets('an invoice detail can share its public link', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Invoices')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('INV-00007'));
    await tester.pumpAndSettle();
    // The hero shows the balance-due amount prominently.
    expect(find.text('BALANCE DUE'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Share invoice link'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share invoice link'));
    await tester.pumpAndSettle();

    expect(find.text('Invoice link ready'), findsOneWidget);
    expect(find.textContaining('/invoices/view/inv-tok-1'), findsOneWidget);
  });

  testWidgets('the universal New menu creates a client and lands on Clients', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    expect(find.text('New proposal'), findsOneWidget);
    expect(find.text('Record payment'), findsOneWidget);

    await tester.tap(find.text('New client'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'UniversalCo');
    await tester.tap(find.text('Create client'));
    await tester.pumpAndSettle();

    expect(core.clients.any((c) => c['name'] == 'UniversalCo'), isTrue);
    expect(find.text('UniversalCo'), findsWidgets);
  });

  testWidgets('Record payment from the New menu opens the invoice picker', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Record payment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record payment'));
    await tester.pumpAndSettle();

    expect(find.text('Choose an invoice to record a payment against.'), findsOneWidget);
    await tester.tap(find.text('INV-00007'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Record payment · INV-00007'), findsOneWidget);
  });

  testWidgets('dashboard recent invoices and due tasks open their details', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.scrollUntilVisible(find.text('RECENT INVOICES'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('INV-00007'));
    await tester.pumpAndSettle();
    expect(find.text('BALANCE DUE'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Prepare December report'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Prepare December report'));
    await tester.pumpAndSettle();
    expect(find.text('Move to in progress'), findsOneWidget);
  });

  testWidgets('dashboard count chips jump to their tab', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.text('Open tasks'));
    await tester.pumpAndSettle();

    expect(find.text('Tasks'), findsWidgets);
    expect(find.text('Prepare December report'), findsOneWidget);
  });

  testWidgets('sending a draft proposal shows the signing link', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('More')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proposals'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PROP-00006'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Send to client'));
    await tester.pumpAndSettle();

    expect(core.proposals.first['status'], 'sent');
    expect(find.text('Signing link ready'), findsOneWidget);
    expect(find.textContaining('/proposals/sign/tok-send-123'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Copy'));
    await tester.pumpAndSettle();
    expect(find.text('Signing link ready'), findsNothing);
    expect(find.text('Link copied.'), findsOneWidget);
  });

  testWidgets('a sent proposal can re-copy its signing link', (tester) async {
    final core = FakeCore();
    await boot(tester, core);
    await signIn(tester);

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('More')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proposals'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PROP-00009'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Copy signing link'));
    await tester.pumpAndSettle();

    expect(find.text('Signing link ready'), findsOneWidget);
    expect(find.textContaining('/proposals/sign/tok-send-123'), findsOneWidget);
  });
}
