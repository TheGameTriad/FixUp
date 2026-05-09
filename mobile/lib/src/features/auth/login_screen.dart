import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/auth_controller.dart';
import '../../core/models.dart';
import '../../core/neu.dart';
import '../../core/theme.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  static const routeName = "/login";

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _adminUser = TextEditingController();
  final _adminPass = TextEditingController();

  UserRole _role = UserRole.client;
  bool _adminMode = false;
  bool _obscurePassword = true;

  late AnimationController _enterController;
  late Animation<Offset> _slideAnim;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _slideAnim =
        Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(
      CurvedAnimation(parent: _enterController, curve: Curves.easeOutCubic),
    );
    _fadeAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
          parent: _enterController,
          curve: const Interval(0, 0.7, curve: Curves.easeOut)),
    );

    Future<void>.delayed(const Duration(milliseconds: 80), () {
      if (mounted) _enterController.forward();
    });
  }

  @override
  void dispose() {
    _enterController.dispose();
    _email.dispose();
    _password.dispose();
    _adminUser.dispose();
    _adminPass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = context.read<AuthController>();
    try {
      if (_adminMode) {
        await auth.loginAdmin(
          username: _adminUser.text.trim(),
          password: _adminPass.text.trim(),
        );
      } else {
        await auth.login(
          role: _role,
          email: _email.text.trim(),
          password: _password.text.trim(),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<AuthController>().isBusy;
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: context.bgColor,
      body: Stack(
        children: [
          // ── Background soft orbs ─────────────────────────────────────────
          Positioned(
            right: -100,
            top: -100,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    context.primaryColor.withValues(alpha: 0.10),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: -60,
            bottom: -80,
            child: Container(
              width: 260,
              height: 260,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Color(0x22FACC15), Colors.transparent],
                ),
              ),
            ),
          ),

          // ── Content ──────────────────────────────────────────────────────
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: size.width < 600 ? double.infinity : 440,
                  ),
                  child: SlideTransition(
                    position: _slideAnim,
                    child: FadeTransition(
                      opacity: _fadeAnim,
                      child: Column(
                        children: [
                          _BrandHeader(),
                          const SizedBox(height: 36),

                          // ── Form panel ─────────────────────────────────
                          NeuBox(
                            radius: 28,
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _NeuAdminToggle(
                                  value: _adminMode,
                                  onChanged: (v) =>
                                      setState(() => _adminMode = v),
                                ),
                                const SizedBox(height: 18),

                                if (!_adminMode) ...[
                                  _NeuRoleSelector(
                                    role: _role,
                                    onChanged: (r) =>
                                        setState(() => _role = r),
                                  ),
                                  const SizedBox(height: 20),
                                  TextField(
                                    controller: _email,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: "Email address",
                                      prefixIcon: Icon(
                                          Icons.email_outlined,
                                          size: 20),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  TextField(
                                    controller: _password,
                                    obscureText: _obscurePassword,
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) =>
                                        busy ? null : _submit(),
                                    decoration: InputDecoration(
                                      labelText: "Password",
                                      prefixIcon: const Icon(
                                          Icons.lock_outline_rounded,
                                          size: 20),
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          size: 20,
                                        ),
                                        style: IconButton.styleFrom(
                                          backgroundColor: Colors.transparent,
                                          foregroundColor:
                                              context.textTertiary,
                                        ),
                                        onPressed: () => setState(() =>
                                            _obscurePassword =
                                                !_obscurePassword),
                                      ),
                                    ),
                                  ),
                                ] else ...[
                                  TextField(
                                    controller: _adminUser,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: "Admin username",
                                      prefixIcon: Icon(
                                          Icons.admin_panel_settings_outlined,
                                          size: 20),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  TextField(
                                    controller: _adminPass,
                                    obscureText: true,
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) =>
                                        busy ? null : _submit(),
                                    decoration: const InputDecoration(
                                      labelText: "Password",
                                      prefixIcon: Icon(
                                          Icons.lock_outline_rounded,
                                          size: 20),
                                    ),
                                  ),
                                ],

                                const SizedBox(height: 26),

                                NeuPrimaryButton(
                                  label: "Sign in",
                                  onTap: busy ? null : _submit,
                                  loading: busy,
                                ),

                                if (!_adminMode) ...[
                                  const SizedBox(height: 14),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        "Don't have an account?",
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                                color: context.textSecondary),
                                      ),
                                      TextButton(
                                        onPressed: () => Navigator.pushNamed(
                                            context, SignupScreen.routeName),
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 0),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        child: Text(
                                          "Sign up",
                                          style: TextStyle(
                                            color: context.primaryColor,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // ── Busy overlay ─────────────────────────────────────────────────
          AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: busy ? 1 : 0,
            child: IgnorePointer(
              ignoring: !busy,
              child: Container(
                color: Colors.black.withValues(alpha: 0.10),
                child: const Center(child: CircularProgressIndicator()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Brand Header ──────────────────────────────────────────────────────────────

class _BrandHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Hero(
          tag: "fixup-logo",
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: context.bgColor,
              borderRadius: BorderRadius.circular(26),
              boxShadow: context.cardShadow,
            ),
            padding: const EdgeInsets.all(16),
            child: Image.asset("assets/images/logo.png", fit: BoxFit.contain),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          "Welcome back",
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: context.textPrimary,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          "Sign in to continue to FixUp",
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: context.textSecondary,
          ),
        ),
      ],
    );
  }
}

// ── Admin Toggle ──────────────────────────────────────────────────────────────

class _NeuAdminToggle extends StatelessWidget {
  const _NeuAdminToggle({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: value ? context.primaryContainer : context.bgColor,
          borderRadius: BorderRadius.circular(14),
          boxShadow: value
              ? [
                  BoxShadow(
                      color: context.primaryColor.withValues(alpha: 0.20),
                      blurRadius: 10,
                      offset: const Offset(0, 4)),
                  ...context.cardSmShadow,
                ]
              : context.cardSmShadow,
        ),
        child: Row(
          children: [
            Icon(
              Icons.admin_panel_settings_outlined,
              size: 18,
              color: value ? context.primaryColor : context.textTertiary,
            ),
            const SizedBox(width: 10),
            Text(
              "Admin mode",
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: value ? context.primaryColor : context.textSecondary,
              ),
            ),
            const Spacer(),
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 38,
              height: 22,
              decoration: BoxDecoration(
                color: value ? context.primaryColor : context.bgColor,
                borderRadius: BorderRadius.circular(11),
                boxShadow: value ? [] : context.cardSmShadow,
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                alignment:
                    value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.all(3),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 3,
                          offset: const Offset(0, 1)),
                    ],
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

// ── Role Selector ─────────────────────────────────────────────────────────────

class _NeuRoleSelector extends StatelessWidget {
  const _NeuRoleSelector({required this.role, required this.onChanged});

  final UserRole role;
  final ValueChanged<UserRole> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.bgColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: context.cardSmShadow,
      ),
      padding: const EdgeInsets.all(5),
      child: Row(
        children: [
          _NeuRoleTab(
            label: "Client",
            icon: Icons.person_2_rounded,
            selected: role == UserRole.client,
            onTap: () => onChanged(UserRole.client),
          ),
          _NeuRoleTab(
            label: "Handyman",
            icon: Icons.construction_rounded,
            selected: role == UserRole.handyman,
            onTap: () => onChanged(UserRole.handyman),
          ),
        ],
      ),
    );
  }
}

class _NeuRoleTab extends StatelessWidget {
  const _NeuRoleTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : context.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : context.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
