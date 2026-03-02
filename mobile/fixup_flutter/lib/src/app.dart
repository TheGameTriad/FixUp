import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/auth_controller.dart';
import 'core/models.dart';
import 'core/theme.dart';
import 'features/admin/admin_home_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/signup_screen.dart';
import 'features/client/client_home_screen_v2.dart';
import 'features/handyman/handyman_home_screen.dart';
import 'features/splash/animated_splash_gate.dart';

class FixUpApp extends StatelessWidget {
  const FixUpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "FixUp",
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.light,
      theme: lightTheme(),
      darkTheme: darkTheme(),
      home: AnimatedSplashGate(
        child: Consumer<AuthController>(
          builder: (context, auth, child) {
            if (!auth.isAuthenticated) return const LoginScreen();
            final role = auth.session!.role;
            switch (role) {
              case UserRole.client:
                return const ClientHomeScreenV2();
              case UserRole.handyman:
                return const HandymanHomeScreen();
              case UserRole.admin:
                return const AdminHomeScreen();
            }
          },
        ),
      ),
      routes: {
        LoginScreen.routeName: (_) => const LoginScreen(),
        SignupScreen.routeName: (_) => const SignupScreen(),
      },
    );
  }
}

