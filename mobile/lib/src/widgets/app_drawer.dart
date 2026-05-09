import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/auth_controller.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../core/theme_controller.dart';
import '../features/common/privacy_screen.dart';
import '../features/common/support_screen.dart';
import '../features/profile/profile_screen.dart';
import 'role_switch_modal.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  static const _whatsapp = 'https://wa.me/923115293538';

  Future<void> _openWhatsApp(BuildContext context) async {
    final uri = Uri.parse(_whatsapp);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open WhatsApp.')),
        );
      }
    }
  }

  void _push(BuildContext context, Widget screen) {
    Navigator.pop(context);
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  Future<void> _handleRoleSwitch(BuildContext context) async {
    final auth = context.read<AuthController>();
    final session = auth.session!;
    final targetRole = session.role == UserRole.client
        ? UserRole.handyman
        : UserRole.client;

    // Close the drawer first for a clean UX
    Navigator.pop(context);

    // Client → Handyman: may need registration if no linked profile
    if (targetRole == UserRole.handyman && !session.canSwitchRole) {
      if (!context.mounted) return;
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const RoleSwitchModal(),
      );
      return;
    }

    // Linked profile exists — switch directly
    try {
      await auth.switchRole(targetRole);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final auth = context.read<AuthController>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to sign in again to access your account.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      if (context.mounted) Navigator.pop(context);
      auth.logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final session = auth.session!;
    final themeCtrl = context.watch<ThemeController>();
    final isDark = themeCtrl.isDark;
    final isSwitching = auth.isSwitching;
    final showRoleSwitch = session.role != UserRole.admin;

    final initials = _initials(session.firstName, session.lastName);
    final fullName = '${session.firstName} ${session.lastName}'.trim();
    final roleLabel = session.role.name[0].toUpperCase() +
        session.role.name.substring(1);

    // Gradient colours: blue in light, orange→deep-orange in dark
    final headerGradient = isDark
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFF6B1A), Color(0xFFCC4A0A)],
          )
        : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
          );

    return Drawer(
      width: 300,
      backgroundColor: context.surfColor,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Profile header ──────────────────────────────────────────
            InkWell(
              onTap: () => _push(context, const ProfileScreen()),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                decoration: BoxDecoration(gradient: headerGradient),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Avatar
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35),
                            width: 1.5),
                      ),
                      child: Center(
                        child: Text(
                          initials,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      fullName.isEmpty ? 'Your Profile' : fullName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: -0.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            roleLabel,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const Spacer(),
                        const Icon(Icons.arrow_forward_ios_rounded,
                            size: 14, color: Colors.white70),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 8),

            // ── Nav items ───────────────────────────────────────────────
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  // ── Role switch ──────────────────────────────────────
                  if (showRoleSwitch) ...[
                    const _SectionLabel('Account'),
                    _RoleSwitchTile(
                      currentRole:  session.role,
                      isSwitching:  isSwitching,
                      onTap: () => _handleRoleSwitch(context),
                    ),
                  ],

                  const _SectionLabel('Support'),
                  _DrawerTile(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: 'Chat Support',
                    onTap: () => _push(context, const SupportScreen()),
                  ),
                  _DrawerTile(
                    icon: Icons.shield_outlined,
                    label: 'Privacy Policy',
                    onTap: () => _push(context, const PrivacyScreen()),
                  ),
                  _DrawerTile(
                    icon: Icons.chat_rounded,
                    label: 'Chat on WhatsApp',
                    iconColor: const Color(0xFF25D366),
                    onTap: () {
                      Navigator.pop(context);
                      _openWhatsApp(context);
                    },
                  ),

                  const _SectionLabel('Preferences'),
                  // Dark mode toggle row
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => themeCtrl.toggle(),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: context.bgColor,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: context.cardSmShadow,
                                ),
                                child: Icon(
                                  isDark
                                      ? Icons.light_mode_rounded
                                      : Icons.dark_mode_rounded,
                                  size: 19,
                                  color: isDark
                                      ? DarkColors.orange
                                      : AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  isDark ? 'Light Mode' : 'Dark Mode',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: context.textPrimary,
                                  ),
                                ),
                              ),
                              // Animated toggle pill
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                width: 46,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? DarkColors.orange
                                      : AppColors.border,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: AnimatedAlign(
                                  duration: const Duration(milliseconds: 250),
                                  alignment: isDark
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Container(
                                    margin: const EdgeInsets.all(3),
                                    width: 20,
                                    height: 20,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(99),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x22000000),
                                          blurRadius: 4,
                                          offset: Offset(0, 1),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Logout ──────────────────────────────────────────────────
            Divider(height: 1, thickness: 0.8, color: context.borderColor),
            _DrawerTile(
              icon: Icons.logout_rounded,
              label: 'Log out',
              iconColor: AppColors.error,
              labelColor: AppColors.error,
              onTap: () => _confirmLogout(context),
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            ),
          ],
        ),
      ),
    );
  }

  static String _initials(String first, String last) {
    final f = first.isNotEmpty ? first[0].toUpperCase() : '';
    final l = last.isNotEmpty ? last[0].toUpperCase() : '';
    return '$f$l'.isEmpty ? 'U' : '$f$l';
  }
}

// ── Shared tile ───────────────────────────────────────────────────────────────

class _DrawerTile extends StatelessWidget {
  const _DrawerTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
    this.labelColor,
    this.padding,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;
  final Color? labelColor;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final resolvedIcon  = iconColor  ?? context.textSecondary;
    final resolvedLabel = labelColor ?? context.textPrimary;

    return Padding(
      padding: padding ?? const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: context.bgColor,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: context.cardSmShadow,
                  ),
                  child: Icon(icon, size: 19, color: resolvedIcon),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: resolvedLabel,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded,
                    size: 18, color: context.textTertiary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Role switch tile ──────────────────────────────────────────────────────────

class _RoleSwitchTile extends StatelessWidget {
  const _RoleSwitchTile({
    required this.currentRole,
    required this.onTap,
    this.isSwitching = false,
  });

  final UserRole currentRole;
  final VoidCallback onTap;
  final bool isSwitching;

  @override
  Widget build(BuildContext context) {
    final isClient     = currentRole == UserRole.client;
    final label        = isClient ? 'Switch to Handyman' : 'Switch to Client';
    final icon         = isClient ? Icons.construction_rounded : Icons.person_outline_rounded;
    final accentColor  = isClient ? const Color(0xFFFF6B1A) : const Color(0xFF2563EB);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: isSwitching ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: isSwitching
                      ? Padding(
                          padding: const EdgeInsets.all(10),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: accentColor,
                          ),
                        )
                      : Icon(icon, size: 19, color: accentColor),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isSwitching
                          ? context.textTertiary
                          : accentColor,
                    ),
                  ),
                ),
                if (!isSwitching)
                  Icon(Icons.swap_horiz_rounded, size: 18, color: accentColor),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Section label ─────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 4),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: context.textTertiary,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}
