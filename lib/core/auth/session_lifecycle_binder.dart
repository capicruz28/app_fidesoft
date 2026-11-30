import 'package:flutter/widgets.dart';

import '../navigation/app_navigator.dart';
import 'session_coordinator.dart';

/// Puente delgado entre [AppLifecycleState] y [SessionCoordinator].
///
/// No retiene [BuildContext]. La navegación a login usa [navigatorKey].
class SessionLifecycleBinder extends StatefulWidget {
  const SessionLifecycleBinder({
    super.key,
    required this.child,
    this.coordinator,
  });

  final Widget child;
  final SessionCoordinator? coordinator;

  @override
  State<SessionLifecycleBinder> createState() => _SessionLifecycleBinderState();
}

class _SessionLifecycleBinderState extends State<SessionLifecycleBinder>
    with WidgetsBindingObserver {
  SessionCoordinator get _coordinator =>
      widget.coordinator ?? SessionCoordinator.instance;

  bool _observing = false;

  @override
  void initState() {
    super.initState();
    _attach();
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  void _attach() {
    if (_observing) return;
    WidgetsBinding.instance.addObserver(this);
    _observing = true;
  }

  void _detach() {
    if (!_observing) return;
    WidgetsBinding.instance.removeObserver(this);
    _observing = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _coordinator.noteEnteredBackground();
      case AppLifecycleState.resumed:
        // ignore: discarded_futures
        _coordinator.onAppResumed();
      case AppLifecycleState.inactive:
        // No asumir background (p. ej. multitasking / notificaciones).
        break;
      case AppLifecycleState.detached:
        // No limpiar sesión por detached.
        break;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Navegación a login sin BuildContext (una sola vez por ciclo del coordinator).
void sessionCoordinatorNavigateToLogin() {
  final nav = navigatorKey.currentState;
  if (nav == null) return;
  nav.pushNamedAndRemoveUntil('/login', (route) => false);
}
