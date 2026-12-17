import 'package:flutter/widgets.dart';

import '../core/app_state.dart';

/// Provides the shared [AppState] to the widget tree and rebuilds dependents
/// when it notifies (sign in/out, server changes).
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  /// Subscribe to changes (use in build).
  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Read without subscribing (use in callbacks / initState).
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
