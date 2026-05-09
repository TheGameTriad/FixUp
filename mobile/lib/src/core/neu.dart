import 'package:flutter/material.dart';

import 'theme.dart';

// ── Neumorphism Design System ─────────────────────────────────────────────────
// Base surface: AppColors.background (#F1F5F9 = rgb 241,245,249)
// Dark shadow:  #C2CDD9  — 15% darker with cool blue tint
// Light shadow: #FFFFFF  — white highlight
//
// In dark mode, neumorphic shadows are replaced with context.cardShadow
// (subtle single dark shadow) and bg colors become context.bgColor.

class NeuColors {
  NeuColors._();

  static const bg = AppColors.background;
  static const shadowDark = Color(0xFFC2CDD9);
  static const shadowLight = Color(0xFFFFFFFF);
  static const inputBg = Color(0xFFE6ECF2);
}

// ── Shadow presets ────────────────────────────────────────────────────────────

class NeuShadows {
  NeuShadows._();

  static const raised = [
    BoxShadow(color: NeuColors.shadowDark, blurRadius: 14, offset: Offset(6, 6)),
    BoxShadow(color: NeuColors.shadowLight, blurRadius: 14, offset: Offset(-6, -6)),
  ];

  static const raisedSm = [
    BoxShadow(color: NeuColors.shadowDark, blurRadius: 8, offset: Offset(3, 3)),
    BoxShadow(color: NeuColors.shadowLight, blurRadius: 8, offset: Offset(-3, -3)),
  ];

  static const raisedLg = [
    BoxShadow(color: Color(0xFFB5C2D0), blurRadius: 24, offset: Offset(10, 10)),
    BoxShadow(color: NeuColors.shadowLight, blurRadius: 24, offset: Offset(-10, -10)),
  ];

  static const pressed = [
    BoxShadow(color: NeuColors.shadowDark, blurRadius: 3, offset: Offset(2, 2)),
    BoxShadow(color: NeuColors.shadowLight, blurRadius: 3, offset: Offset(-2, -2)),
  ];

  static const flat = <BoxShadow>[];

  static const primaryBtn = [
    BoxShadow(color: Color(0x4A2563EB), blurRadius: 18, offset: Offset(0, 7)),
    BoxShadow(color: Color(0xFFB5C2D0), blurRadius: 8, offset: Offset(5, 5)),
    BoxShadow(color: NeuColors.shadowLight, blurRadius: 8, offset: Offset(-5, -5)),
  ];

  static const amberBtn = [
    BoxShadow(color: Color(0x40F59E0B), blurRadius: 14, offset: Offset(0, 5)),
    BoxShadow(color: NeuColors.shadowDark, blurRadius: 6, offset: Offset(4, 4)),
    BoxShadow(color: NeuColors.shadowLight, blurRadius: 6, offset: Offset(-4, -4)),
  ];
}

// ── Decoration helpers ────────────────────────────────────────────────────────

BoxDecoration neuRaised({
  double radius = 20,
  Color color = NeuColors.bg,
  List<BoxShadow> shadows = NeuShadows.raised,
}) =>
    BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: shadows,
    );

BoxDecoration neuInset({
  double radius = 14,
  bool focused = false,
  Color? fillColor,
}) =>
    BoxDecoration(
      color: fillColor ?? NeuColors.inputBg,
      borderRadius: BorderRadius.circular(radius),
      border: Border(
        top: BorderSide(
            color: focused ? AppColors.primary : NeuColors.shadowDark,
            width: focused ? 1.5 : 1.0),
        left: BorderSide(
            color: focused ? AppColors.primary : NeuColors.shadowDark,
            width: focused ? 1.5 : 1.0),
        bottom: BorderSide(
            color: focused ? AppColors.primary : NeuColors.shadowLight,
            width: focused ? 1.5 : 1.0),
        right: BorderSide(
            color: focused ? AppColors.primary : NeuColors.shadowLight,
            width: focused ? 1.5 : 1.0),
      ),
    );

// ── NeuBox ────────────────────────────────────────────────────────────────────
// color and shadows default to null — resolved from context in build().

class NeuBox extends StatelessWidget {
  const NeuBox({
    super.key,
    required this.child,
    this.radius = 20,
    this.padding,
    this.margin,
    this.shadows,
    this.color,
    this.clipBehavior = Clip.none,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final List<BoxShadow>? shadows;
  final Color? color;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      clipBehavior: clipBehavior,
      decoration: neuRaised(
        radius: radius,
        color: color ?? context.bgColor,
        shadows: shadows ?? context.cardShadow,
      ),
      child: child,
    );
  }
}

// ── NeuButton ─────────────────────────────────────────────────────────────────

class NeuButton extends StatefulWidget {
  const NeuButton({
    super.key,
    required this.child,
    this.onTap,
    this.radius = 14,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    this.color,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final bool enabled;

  @override
  State<NeuButton> createState() => _NeuButtonState();
}

class _NeuButtonState extends State<NeuButton> {
  bool _pressed = false;

  void _down(_) {
    if (!widget.enabled || widget.onTap == null) return;
    setState(() => _pressed = true);
  }

  void _up(_) {
    setState(() => _pressed = false);
    widget.onTap?.call();
  }

  void _cancel() => setState(() => _pressed = false);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _down,
      onTapUp: _up,
      onTapCancel: _cancel,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        padding: widget.padding,
        decoration: neuRaised(
          radius: widget.radius,
          color: widget.color ?? context.bgColor,
          shadows: _pressed ? context.cardSmShadow : context.cardSmShadow,
        ),
        child: widget.child,
      ),
    );
  }
}

// ── NeuPrimaryButton ──────────────────────────────────────────────────────────

class NeuPrimaryButton extends StatefulWidget {
  const NeuPrimaryButton({
    super.key,
    required this.label,
    this.onTap,
    this.loading = false,
    this.radius = 16,
    this.height = 54,
  });

  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final double radius;
  final double height;

  @override
  State<NeuPrimaryButton> createState() => _NeuPrimaryButtonState();
}

class _NeuPrimaryButtonState extends State<NeuPrimaryButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      lowerBound: 0.96,
      upperBound: 1.0,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _onDown(_) {
    if (widget.onTap == null && !widget.loading) return;
    _ctrl.reverse();
    setState(() => _pressed = true);
  }

  void _onUp(_) {
    _ctrl.forward();
    setState(() => _pressed = false);
    if (!widget.loading) widget.onTap?.call();
  }

  void _onCancel() {
    _ctrl.forward();
    setState(() => _pressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onTap == null && !widget.loading;
    return GestureDetector(
      onTapDown: _onDown,
      onTapUp: _onUp,
      onTapCancel: _onCancel,
      child: ScaleTransition(
        scale: _ctrl,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: widget.height,
          decoration: BoxDecoration(
            gradient: disabled
                ? const LinearGradient(
                    colors: [Color(0xFF94A3B8), Color(0xFF94A3B8)])
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: _pressed
                        ? [AppColors.primaryDark, const Color(0xFF1E3A8A)]
                        : [AppColors.primaryLight, AppColors.primaryDark],
                  ),
            borderRadius: BorderRadius.circular(widget.radius),
            boxShadow: disabled
                ? []
                : _pressed
                    ? [
                        BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.18),
                            blurRadius: 6,
                            offset: const Offset(0, 3))
                      ]
                    : [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: context.isDark ? 0.18 : 0.28),
                          blurRadius: 14, offset: const Offset(0, 5)),
                      ],
          ),
          child: Center(
            child: widget.loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: Colors.white),
                  )
                : Text(
                    widget.label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

// ── NeuIconBox ────────────────────────────────────────────────────────────────

class NeuIconBox extends StatelessWidget {
  const NeuIconBox({
    super.key,
    required this.icon,
    this.size = 72,
    this.iconSize = 32,
    this.color,
    this.iconColor,
    this.radius = 22,
    this.shadows,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final Color? color;
  final Color? iconColor;
  final double radius;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: neuRaised(
        radius: radius,
        color: color ?? context.bgColor,
        shadows: shadows ?? context.cardShadow,
      ),
      child: Icon(icon, size: iconSize, color: iconColor ?? context.primaryColor),
    );
  }
}

// ── NeuChip ───────────────────────────────────────────────────────────────────

class NeuChip extends StatelessWidget {
  const NeuChip({
    super.key,
    required this.child,
    this.color,
    this.radius = 20,
  });

  final Widget child;
  final Color? color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: neuRaised(
          radius: radius,
          color: color ?? context.bgColor,
          shadows: context.cardSmShadow),
      child: child,
    );
  }
}
