import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/auth_controller.dart';
import 'core/models.dart';
import 'core/theme.dart';
import 'core/theme_controller.dart';
import 'features/admin/admin_home_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/signup_screen.dart';
import 'features/client/client_home_screen_v2.dart';
import 'features/handyman/handyman_home_screen.dart';
import 'features/splash/animated_splash_gate.dart';

class _SwitchingOverlay extends StatelessWidget {
  const _SwitchingOverlay();

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: 1.0,
      duration: const Duration(milliseconds: 200),
      child: Container(
        color: Colors.black.withValues(alpha: 0.45),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
              SizedBox(height: 16),
              Text(
                'Switching role…',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FixUpApp extends StatelessWidget {
  const FixUpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeController>(
      builder: (context, themeCtrl, _) {
        return MaterialApp(
          title: "FixUp",
          debugShowCheckedModeBanner: false,
          themeMode: themeCtrl.mode,
          theme: lightTheme(),
          darkTheme: darkTheme(),
          home: AnimatedSplashGate(
            child: Consumer<AuthController>(
              builder: (context, auth, child) {
                if (!auth.isAuthenticated) return const LoginScreen();
                final role        = auth.session!.role;
                final isSwitching = auth.isSwitching;

                Widget homeScreen;
                switch (role) {
                  case UserRole.client:
                    homeScreen = const ClientHomeScreenV2();
                  case UserRole.handyman:
                    homeScreen = const HandymanHomeScreen();
                  case UserRole.admin:
                    homeScreen = const AdminHomeScreen();
                }

                return Stack(
                  children: [
                    // Animated role transition — fade + slide up on change
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      transitionBuilder: (child, animation) {
                        final slide = Tween<Offset>(
                          begin: const Offset(0, 0.04),
                          end: Offset.zero,
                        ).animate(CurvedAnimation(
                          parent: animation,
                          curve: Curves.easeOutCubic,
                        ));
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: slide,
                            child: child,
                          ),
                        );
                      },
                      // Key change drives the animation — one key per role
                      child: KeyedSubtree(
                        key: ValueKey(role),
                        child: homeScreen,
                      ),
                    ),

                    // Switching overlay — blocks interaction, shows spinner
                    if (isSwitching)
                      const _SwitchingOverlay(),
                  ],
                );
              },
            ),
          ),
          routes: {
            LoginScreen.routeName: (_) => const LoginScreen(),
            SignupScreen.routeName: (_) => const SignupScreen(),
          },
        );
      },
    );
  }
}
