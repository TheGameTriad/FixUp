import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/auth_controller.dart';
import '../../core/models.dart';
import '../../core/theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _api = ApiClient();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _phone = TextEditingController();
  final _addressOrArea = TextEditingController();
  final _profession = TextEditingController();
  bool _saving = false;
  bool _loaded = false;
  List<Review> _reviews = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final session = context.read<AuthController>().session!;
    try {
      final profile = await _api.userDetails(session);
      _firstName.text = profile["firstName"]?.toString() ?? "";
      _lastName.text = profile["lastName"]?.toString() ?? "";
      _phone.text = profile["phoneNumber"]?.toString() ?? "";
      if (session.role == UserRole.client) {
        _addressOrArea.text = profile["address"]?.toString() ?? "";
      } else {
        _addressOrArea.text = profile["area"]?.toString() ?? "";
        _profession.text = profile["profession"]?.toString() ?? "";
      }
      final reviews = await _api.reviews(
        token: session.token,
        handyman: session.role == UserRole.handyman,
        userId: session.id,
      );
      if (mounted) setState(() { _reviews = reviews; _loaded = true; });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _save() async {
    final session = context.read<AuthController>().session!;
    setState(() => _saving = true);
    try {
      final payload = <String, dynamic>{
        "firstName": _firstName.text.trim(),
        "lastName": _lastName.text.trim(),
        "phoneNumber": _phone.text.trim(),
      };
      if (session.role == UserRole.client) {
        payload["address"] = _addressOrArea.text.trim();
      } else {
        payload["area"] = _addressOrArea.text.trim();
        payload["profession"] = _profession.text.trim();
      }
      await _api.updateProfile(session, payload);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Profile updated")));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteMyProfile() async {
    final auth = context.read<AuthController>();
    final session = auth.session!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete profile?"),
        content: const Text("This action is permanent and will remove your account and all associated data."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Delete account"),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _saving = true);
    try {
      await _api.deleteOwnProfile(session);
      if (!mounted) return;
      auth.logout();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Profile deleted successfully.")));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst("Exception: ", ""))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.read<AuthController>().session!;
    final displayName = "${_firstName.text} ${_lastName.text}".trim();
    final initials = _getInitials(displayName);
    final isHandyman = session.role == UserRole.handyman;

    return Container(
      color: context.bgColor,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          // ── Profile header ────────────────────────────────────────────
          _ProfileHeader(
            initials: initials,
            displayName: displayName.isEmpty ? "Your Profile" : displayName,
            role: isHandyman ? "Handyman" : "Client",
            profession: isHandyman ? _profession.text : null,
          ),
          const SizedBox(height: 20),

          // ── Personal info card ────────────────────────────────────────
          _FormSection(
            title: "Personal information",
            icon: Icons.person_2_rounded,
            children: [
              Row(children: [
                Expanded(child: _FormField(controller: _firstName, label: "First name")),
                const SizedBox(width: 10),
                Expanded(child: _FormField(controller: _lastName, label: "Last name")),
              ]),
              const SizedBox(height: 12),
              _FormField(
                controller: _phone,
                label: "Phone number",
                keyboardType: TextInputType.phone,
                prefixIcon: Icons.call_outlined,
              ),
              const SizedBox(height: 12),
              _FormField(
                controller: _addressOrArea,
                label: isHandyman ? "Service area" : "Address",
                prefixIcon: Icons.location_on_outlined,
              ),
              if (isHandyman) ...[
                const SizedBox(height: 12),
                _FormField(
                  controller: _profession,
                  label: "Profession",
                  prefixIcon: Icons.construction_outlined,
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),

          // ── Save button ───────────────────────────────────────────────
          _SaveButton(saving: _saving, onTap: _saving ? null : _save),
          const SizedBox(height: 24),

          // ── Reviews ───────────────────────────────────────────────────
          Row(children: [
            Text(
              "Reviews",
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
            if (_reviews.isNotEmpty) ...[
              const SizedBox(width: 8),
              _ReviewRatingBadge(reviews: _reviews),
            ],
          ]),
          const SizedBox(height: 10),
          if (!_loaded)
            const Center(child: CircularProgressIndicator())
          else if (_reviews.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
              decoration: BoxDecoration(
                color: context.surfColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.borderColor, width: 0.8),
              ),
              child: Column(
                children: [
                  Icon(Icons.star_border_rounded, size: 36, color: context.textTertiary),
                  const SizedBox(height: 8),
                  Text("No reviews yet", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.textSecondary)),
                  const SizedBox(height: 4),
                  Text("Complete jobs to earn your first review.", style: TextStyle(fontSize: 12, color: context.textTertiary), textAlign: TextAlign.center),
                ],
              ),
            )
          else
            ..._reviews.map((review) => _ReviewCard(review: review)),

          const SizedBox(height: 24),

          // ── Danger zone ───────────────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              color: context.surfColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.errorContainer, width: 1),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.error),
                  const SizedBox(width: 8),
                  const Text("Danger zone", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.error)),
                ]),
                const SizedBox(height: 8),
                Text("Deleting your account is permanent and cannot be undone.", style: TextStyle(fontSize: 12, color: context.textTertiary, height: 1.4)),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error, width: 1.2),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: _saving ? null : _deleteMyProfile,
                    icon: const Icon(Icons.delete_forever_rounded, size: 18),
                    label: const Text("Delete my account"),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getInitials(String name) {
    final parts = name.trim().split(" ").where((s) => s.isNotEmpty).take(2).toList();
    if (parts.isEmpty) return "U";
    return parts.map((s) => s[0].toUpperCase()).join();
  }
}

// ── Profile Header ────────────────────────────────────────────────────────────

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.initials,
    required this.displayName,
    required this.role,
    this.profession,
  });
  final String initials, displayName, role;
  final String? profession;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2563EB).withValues(alpha: context.isDark ? 0.18 : 0.30),
            blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.20),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.30), width: 1.5),
            ),
            child: Center(
              child: Text(
                initials,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -0.5),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: -0.3),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    profession?.isNotEmpty == true ? profession! : role,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.person_2_rounded, color: Colors.white, size: 20),
          ),
        ],
      ),
    );
  }
}

// ── Form Section ──────────────────────────────────────────────────────────────

class _FormSection extends StatelessWidget {
  const _FormSection({required this.title, required this.icon, required this.children});
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.surfColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.borderColor, width: 0.8),
        boxShadow: context.cardShadow,
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(color: context.primaryContainer, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 16, color: context.primaryColor),
            ),
            const SizedBox(width: 10),
            Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: context.textPrimary)),
          ]),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _FormField extends StatelessWidget {
  const _FormField({
    required this.controller,
    required this.label,
    this.prefixIcon,
    this.keyboardType,
  });
  final TextEditingController controller;
  final String label;
  final IconData? prefixIcon;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 20) : null,
      ),
    );
  }
}

// ── Save Button ───────────────────────────────────────────────────────────────

class _SaveButton extends StatefulWidget {
  const _SaveButton({required this.saving, this.onTap});
  final bool saving;
  final VoidCallback? onTap;

  @override
  State<_SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends State<_SaveButton> with SingleTickerProviderStateMixin {
  late AnimationController _press;

  @override
  void initState() {
    super.initState();
    _press = AnimationController(vsync: this, duration: const Duration(milliseconds: 100), lowerBound: 0.97, upperBound: 1.0, value: 1.0);
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _press.reverse(),
      onTapUp: (_) { _press.forward(); widget.onTap?.call(); },
      onTapCancel: () => _press.forward(),
      child: ScaleTransition(
        scale: _press,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            gradient: widget.saving
                ? const LinearGradient(colors: [Color(0xFF94A3B8), Color(0xFF94A3B8)])
                : const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)]),
            borderRadius: BorderRadius.circular(16),
            boxShadow: widget.saving ? [] : [
              BoxShadow(
                color: const Color(0xFF2563EB).withValues(alpha: context.isDark ? 0.18 : 0.30),
                blurRadius: 14, offset: const Offset(0, 5)),
            ],
          ),
          child: Center(
            child: widget.saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.save_rounded, color: Colors.white, size: 18),
                      SizedBox(width: 8),
                      Text("Save profile", style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

// ── Review Rating Badge ───────────────────────────────────────────────────────

class _ReviewRatingBadge extends StatelessWidget {
  const _ReviewRatingBadge({required this.reviews});
  final List<Review> reviews;

  @override
  Widget build(BuildContext context) {
    final avg = reviews.isEmpty ? 0.0 : reviews.map((r) => r.rating).reduce((a, b) => a + b) / reviews.length;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: AppColors.secondaryContainer, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, size: 14, color: AppColors.secondaryDark),
          const SizedBox(width: 4),
          Text(avg.toStringAsFixed(1), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.warningText)),
          const SizedBox(width: 4),
          Text("(${reviews.length})", style: TextStyle(fontSize: 11, color: context.textTertiary)),
        ],
      ),
    );
  }
}

// ── Review Card ───────────────────────────────────────────────────────────────

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});
  final Review review;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: context.surfColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.borderColor, width: 0.8),
        boxShadow: context.cardShadow,
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Row(
                children: List.generate(5, (i) {
                  final filled = i < review.rating.round().clamp(0, 5);
                  return Padding(
                    padding: const EdgeInsets.only(right: 2),
                    child: Icon(
                      filled ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: 18,
                      color: filled ? AppColors.secondary : context.borderColor,
                    ),
                  );
                }),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: AppColors.secondaryContainer, borderRadius: BorderRadius.circular(20)),
                child: Text(
                  "${review.rating.toStringAsFixed(1)}/5",
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.warningText),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            review.comment.isEmpty ? "No written comment provided." : review.comment,
            style: TextStyle(fontSize: 13, color: context.textSecondary, height: 1.5),
          ),
        ],
      ),
    );
  }
}
