import 'package:flutter/material.dart';
import 'package:forui/forui.dart';

import 'core/app_state.dart';
import 'core/auth_store.dart';
import 'core/cache_store.dart';
import 'core/session.dart';
import 'theme/theme.dart';
import 'ui/app_scope.dart';
import 'ui/home_screen.dart';
import 'ui/login_screen.dart';
import 'ui/theme.dart' as app_theme;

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
          supportedLocales: FLocalizations.supportedLocales,
          localizationsDelegates: const [...FLocalizations.localizationsDelegates],
          // Material widgets keep our theme (heightened with the preset
          // fonts); Forui widgets read the exact amjled FThemeData below.
          theme: app_theme.buildTheme(Brightness.light),
          darkTheme: app_theme.buildTheme(Brightness.dark),
          themeMode: state.themeMode,
          builder: (context, child) => FTheme(
            data: Theme.brightnessOf(context) == Brightness.light ? lightTheme : darkTheme,
            child: FToaster(child: FTooltipGroup(child: child!)),
          ),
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
