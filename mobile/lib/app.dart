import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/maps/campus_map_data.dart';
import 'core/services/push_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/auth/screens/auth_screen.dart';
import 'features/cart/providers/cart_provider.dart';
import 'features/notifications/providers/notification_provider.dart';
import 'shell/customer_shell.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();

class RuppEatApp extends StatefulWidget {
  const RuppEatApp({super.key});

  @override
  State<RuppEatApp> createState() => _RuppEatAppState();
}

class _RuppEatAppState extends State<RuppEatApp> {
  late final ThemeController _theme = context.read<ThemeController>();

  @override
  void initState() {
    super.initState();
    _theme.addListener(_recolor);
  }

  @override
  void dispose() {
    _theme.removeListener(_recolor);
    super.dispose();
  }

  /// AppColors just changed. Rebuild every widget, `const` ones and screens further
  /// back included; they keep their state and scroll position.
  void _recolor() {
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    rebuild(context as Element);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RUPP Eat',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.current,
      themeAnimationStyle: AnimationStyle.noAnimation, // ThemeReveal animates the change
      scaffoldMessengerKey: messengerKey,
      builder: (_, child) => ThemeReveal(child: child!),
      home: const _AuthGate(),
    );
  }
}

/// Shows the login screen or the ordering app, depending on the session.
class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  AuthStatus? _lastStatus;

  @override
  void initState() {
    super.initState();
    final notifications = context.read<NotificationProvider>();
    notifications.onNew = (_) => messengerKey.currentState?.showSnackBar(
          const SnackBar(content: Text('You have a new order update'), duration: Duration(seconds: 2)),
        );
    context.read<PushService>().onForegroundMessage = (title, body) {
      messengerKey.currentState?.showSnackBar(SnackBar(content: Text('$title\n$body')));
      notifications.refreshCount();
    };
  }

  void _onStatusChange(AuthProvider auth) {
    if (_lastStatus == auth.status) return;
    _lastStatus = auth.status;
    final notifications = context.read<NotificationProvider>();
    context.read<CampusMapRepository>().clear();
    if (auth.status == AuthStatus.authenticated) {
      notifications.start();
      context.read<CartProvider>().load().catchError((_) {});
    } else {
      notifications.stop();
      context.read<CartProvider>().resetLocal();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) => _onStatusChange(auth));

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      reverseDuration: Duration.zero, // the ordering screens need a logged-in user, so they go at once
      child: KeyedSubtree(key: ValueKey(auth.status), child: _screen(auth.status)),
    );
  }

  Widget _screen(AuthStatus status) {
    switch (status) {
      case AuthStatus.unknown:
        // Continues Android's launch screen (res/drawable/splash_seal): same green, same seal, same place.
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: Scaffold(
            backgroundColor: AppColors.brand,
            body: Stack(fit: StackFit.expand, children: [
              Center(child: Image.asset('assets/images/rupp_logo.png', height: 120)),
              Transform.translate(
                offset: const Offset(0, 128),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text.rich(
                    TextSpan(children: [
                      const TextSpan(text: 'RUPP ', style: TextStyle(color: Colors.white)),
                      TextSpan(text: 'Eat', style: TextStyle(color: AppColors.gold)),
                    ]),
                    style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.gold)),
                ]),
              ),
            ]),
          ),
        );
      case AuthStatus.unauthenticated:
        return const AuthScreen();
      case AuthStatus.authenticated:
        return const CustomerShell();
    }
  }
}
