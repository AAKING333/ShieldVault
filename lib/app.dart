import 'package:flutter/material.dart';

import 'controllers/vault_controller.dart';
import 'screens/lockout_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/unlock_screen.dart';
import 'widgets/app_widgets.dart';

class ShieldVaultApp extends StatelessWidget {
  const ShieldVaultApp({super.key, required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    return VaultScope(
      controller: controller,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final light =
              controller.themeMode == 'light' ||
              (controller.themeMode != 'dark' &&
                  WidgetsBinding
                          .instance
                          .platformDispatcher
                          .platformBrightness ==
                      Brightness.light);
          AppTheme.setLight(light);
          return MaterialApp(
            title: 'ShieldVault',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(),
            home: KeyedSubtree(key: ValueKey(light), child: const AuthGate()),
          );
        },
      ),
    );
  }
}

class VaultScope extends InheritedNotifier<VaultController> {
  const VaultScope({
    super.key,
    required VaultController controller,
    required super.child,
  }) : super(notifier: controller);

  VaultController get controller => notifier!;

  static VaultController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<VaultScope>();
    if (scope == null) throw StateError('VaultScope is missing.');
    return scope.controller;
  }

  static VaultController read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<VaultScope>();
    if (scope == null) throw StateError('VaultScope is missing.');
    return scope.controller;
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = VaultScope.of(context);
    if (!controller.bootstrapped) return const _StartupScreen();
    if (!controller.initialized) return const OnboardingScreen();
    if (controller.isCoolingDown || !controller.authenticated) {
      final navigator = Navigator.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator.mounted) navigator.popUntil((route) => route.isFirst);
      });
    }
    if (controller.isCoolingDown) return const LockoutScreen();
    if (!controller.authenticated) return const UnlockScreen();
    return const MainShell();
  }
}

class AuthBackdrop extends StatelessWidget {
  const AuthBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.8),
            radius: 1.3,
            colors: [
              AppTheme.isLight
                  ? const Color(0xFFE4DDFB)
                  : const Color(0xFF291D55),
              AppTheme.background,
            ],
          ),
        ),
        child: SafeArea(child: child),
      ),
    );
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ShieldMark(size: 76),
            SizedBox(height: 24),
            CircularProgressIndicator(color: AppTheme.violet),
          ],
        ),
      ),
    );
  }
}
