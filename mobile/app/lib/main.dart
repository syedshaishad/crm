import 'package:flutter/material.dart';

import 'core/app_state.dart';
import 'core/auth_store.dart';
import 'core/cache_store.dart';
import 'core/session.dart';
import 'ui/app_scope.dart';
import 'ui/home_screen.dart';
import 'ui/login_screen.dart';
import 'ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState(store: SecureAuthStore(), createCore: openCore, cache: SecureCacheStore());
  runApp(CrmApp(state: state));
  state.restore();
}

class CrmApp extends StatelessWidget {
  final AppState state;

  const CrmApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, child) => AppScope(
        state: state,
        child: MaterialApp(
          title: 'CRM',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: state.themeMode,
          home: const _Gate(),
        ),
      ),
    );
  }
}

/// Chooses splash → login → home from the session state.
class _Gate extends StatelessWidget {
  const _Gate();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (!state.ready) return const SplashScreen();
    if (!state.signedIn) return const LoginScreen();
    return const HomeScreen();
  }
}
