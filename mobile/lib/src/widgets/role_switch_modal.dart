import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/auth_controller.dart';
import '../core/theme.dart';

const _cities = [
  "Islamabad",
  "Rawalpindi",
  "Lahore",
  "Karachi",
  "Peshawar",
  "Faisalabad",
];

const _professions = [
  "Electrician",
  "Plumber",
  "Carpenter",
  "Painter",
  "AC Technician",
  "General Handyman",
];

class RoleSwitchModal extends StatefulWidget {
  const RoleSwitchModal({super.key});

  @override
  State<RoleSwitchModal> createState() => _RoleSwitchModalState();
}

class _RoleSwitchModalState extends State<RoleSwitchModal> {
  String _area       = _cities.first;
  String _profession = _professions.first;
  bool   _loading    = false;
  String? _error;

  Future<void> _submit() async {
    setState(() { _loading = true; _error = null; });
    try {
      await context.read<AuthController>().registerAsHandyman(
        area:       _area,
        profession: _profession,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() { _error = e.toString(); });
    } finally {
      if (mounted) setState(() { _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark      = Theme.of(context).brightness == Brightness.dark;
    final accent      = const Color(0xFFFF6B1A);
    final bg          = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final borderColor = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E7EB);
    final textPrimary = isDark ? Colors.white : const Color(0xFF111827);
    final textSub     = isDark ? const Color(0xFF8E8E93) : const Color(0xFF6B7280);

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        left: 24,
        right: 24,
        top: 12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF3A3A3C)
                    : const Color(0xFFD1D5DB),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),

          // Icon + heading
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(Icons.construction_rounded,
                    color: accent, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Become a Handyman',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Start accepting jobs in your area',
                      style: TextStyle(fontSize: 13, color: textSub),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 28),

          // Area dropdown
          _DropdownField(
            label:    'Service Area',
            icon:     Icons.location_city_outlined,
            value:    _area,
            items:    _cities,
            onChanged: (v) => setState(() => _area = v!),
            isDark:    isDark,
            borderColor: borderColor,
            textPrimary: textPrimary,
            textSub:     textSub,
          ),

          const SizedBox(height: 16),

          // Profession dropdown
          _DropdownField(
            label:    'Profession',
            icon:     Icons.work_outline_rounded,
            value:    _profession,
            items:    _professions,
            onChanged: (v) => setState(() => _profession = v!),
            isDark:    isDark,
            borderColor: borderColor,
            textPrimary: textPrimary,
            textSub:     textSub,
          ),

          const SizedBox(height: 12),

          // Error
          if (_error != null) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.25)),
              ),
              child: Text(
                _error!,
                style: TextStyle(
                    fontSize: 13, color: AppColors.error),
              ),
            ),
          ],

          const SizedBox(height: 24),

          // Submit button
          SizedBox(
            height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: _loading ? null : _submit,
              child: _loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: Colors.white),
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.swap_horiz_rounded, size: 20),
                        SizedBox(width: 8),
                        Text('Register & Switch to Handyman'),
                      ],
                    ),
            ),
          ),

          const SizedBox(height: 8),

          // Cancel
          TextButton(
            onPressed: _loading ? null : () => Navigator.pop(context),
            child: Text('Cancel',
                style: TextStyle(color: textSub, fontSize: 14)),
          ),
        ],
      ),
    );
  }
}

// ── Dropdown field ─────────────────────────────────────────────────────────────

class _DropdownField extends StatelessWidget {
  const _DropdownField({
    required this.label,
    required this.icon,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.isDark,
    required this.borderColor,
    required this.textPrimary,
    required this.textSub,
  });

  final String label;
  final IconData icon;
  final String value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  final bool isDark;
  final Color borderColor;
  final Color textPrimary;
  final Color textSub;

  @override
  Widget build(BuildContext context) {
    final fillColor = isDark
        ? const Color(0xFF2C2C2E)
        : const Color(0xFFF9FAFB);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: textSub,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              dropdownColor: isDark
                  ? const Color(0xFF2C2C2E)
                  : Colors.white,
              icon: Icon(Icons.keyboard_arrow_down_rounded,
                  color: textSub, size: 20),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: textPrimary,
              ),
              items: items
                  .map((item) => DropdownMenuItem(
                        value: item,
                        child: Row(
                          children: [
                            Icon(icon, size: 16, color: textSub),
                            const SizedBox(width: 10),
                            Text(item),
                          ],
                        ),
                      ))
                  .toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}
