import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth_controller.dart';
import '../../core/models.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  static const routeName = "/login";

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _adminUser = TextEditingController();
  final _adminPass = TextEditingController();
  UserRole _role = UserRole.client;
  bool _adminMode = false;
  bool _appear = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 80), () {
      if (mounted) setState(() => _appear = true);
    });
  }

  Future<void> _submit() async {
    final auth = context.read<AuthController>();
    try {
      if (_adminMode) {
        await auth.loginAdmin(username: _adminUser.text.trim(), password: _adminPass.text.trim());
      } else {
        await auth.login(
          role: _role,
          email: _email.text.trim(),
          password: _password.text.trim(),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<AuthController>().isBusy;
    final size = MediaQuery.of(context).size;
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Container(
              width: double.infinity,
              height: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Colors.white, Color(0xFFF8FAFC), Color(0xFFFFFBEB)],
                ),
              ),
            ),
            Positioned(
              right: -60,
              top: -60,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  color: const Color(0x141D4ED8),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Positioned(
              left: -40,
              bottom: -50,
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  color: const Color(0x1AFACC15),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: size.width < 600 ? double.infinity : 430),
                  child: AnimatedSlide(
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    offset: _appear ? Offset.zero : const Offset(0, 0.08),
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 380),
                      opacity: _appear ? 1 : 0,
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Hero(
                            tag: "fixup-logo",
                            child: Image.asset("assets/images/logo.png", height: 86),
                          ),
                          const SizedBox(height: 10),
                          Text("FixUp", textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(
                            "Reliable handyman booking with AI support",
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 16),
                          SwitchListTile(
                            value: _adminMode,
                            onChanged: (v) => setState(() => _adminMode = v),
                            title: const Text("Admin mode"),
                          ),
                          if (!_adminMode) ...[
                            SegmentedButton<UserRole>(
                              segments: const [
                                ButtonSegment(value: UserRole.client, label: Text("Client")),
                                ButtonSegment(value: UserRole.handyman, label: Text("Handyman")),
                              ],
                              selected: {_role},
                              onSelectionChanged: (s) => setState(() => _role = s.first),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _email,
                              decoration: const InputDecoration(
                                labelText: "Email",
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _password,
                              obscureText: true,
                              decoration: const InputDecoration(
                                labelText: "Password",
                                prefixIcon: Icon(Icons.lock_outline_rounded),
                              ),
                            ),
                          ] else ...[
                            TextField(
                              controller: _adminUser,
                              decoration: const InputDecoration(
                                labelText: "Username",
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _adminPass,
                              obscureText: true,
                              decoration: const InputDecoration(
                                labelText: "Password",
                                prefixIcon: Icon(Icons.admin_panel_settings_outlined),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: busy ? null : _submit,
                            child: busy
                                ? const SizedBox(
                                    height: 16,
                                    width: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Text("Sign in"),
                          ),
                          if (!_adminMode)
                            TextButton(
                              onPressed: () => Navigator.pushNamed(context, SignupScreen.routeName),
                              child: const Text("Create account"),
                            ),
                        ],
                      ),
                    ),
                  ),
                    ),
                  ),
                ),
              ),
            ),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 220),
              opacity: busy ? 1 : 0,
              child: IgnorePointer(
                ignoring: !busy,
                child: Container(
                  color: Colors.black.withValues(alpha: 0.16),
                  child: const Center(
                    child: CircularProgressIndicator(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

