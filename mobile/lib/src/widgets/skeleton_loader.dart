import 'package:flutter/material.dart';

import '../core/theme.dart';

// ── Shimmer Skeleton Loader ───────────────────────────────────────────────────
// Adapts shimmer colors for light and dark mode.

class SkeletonLoader extends StatefulWidget {
  const SkeletonLoader({super.key, required this.child});

  final Widget child;

  @override
  State<SkeletonLoader> createState() => _SkeletonLoaderState();
}

class _SkeletonLoaderState extends State<SkeletonLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
    _animation = Tween<double>(begin: -2, end: 2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final List<Color> shimmerColors = isDark
        ? const [
            Color(0xFF1A1D2E),
            Color(0xFF222540),
            Color(0xFF2E3155),
            Color(0xFF222540),
            Color(0xFF1A1D2E),
          ]
        : const [
            Color(0xFFC2CDD9),
            Color(0xFFEDF2F7),
            Color(0xFFFFFFFF),
            Color(0xFFEDF2F7),
            Color(0xFFC2CDD9),
          ];

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: shimmerColors,
            stops: [
              (_animation.value - 1.5).clamp(0.0, 1.0),
              (_animation.value - 0.5).clamp(0.0, 1.0),
              (_animation.value).clamp(0.0, 1.0),
              (_animation.value + 0.5).clamp(0.0, 1.0),
              (_animation.value + 1.5).clamp(0.0, 1.0),
            ],
          ).createShader(bounds),
          blendMode: BlendMode.srcATop,
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

// ── Skeleton Box ──────────────────────────────────────────────────────────────

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius = 8,
  });

  final double? width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.bgColor,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: context.cardSmShadow,
      ),
    );
  }
}

// ── Job Card Skeleton ─────────────────────────────────────────────────────────

class JobCardSkeleton extends StatelessWidget {
  const JobCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonLoader(
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: context.bgColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: context.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const SkeletonBox(width: 80, height: 24, borderRadius: 20),
                const Spacer(),
                const SkeletonBox(width: 64, height: 24, borderRadius: 20),
              ],
            ),
            const SizedBox(height: 14),
            const SkeletonBox(width: double.infinity, height: 14),
            const SizedBox(height: 8),
            const SkeletonBox(width: 200, height: 14),
            const SizedBox(height: 16),
            Row(
              children: [
                const SkeletonBox(width: 70, height: 32, borderRadius: 10),
                const SizedBox(width: 8),
                const SkeletonBox(width: 90, height: 32, borderRadius: 10),
                const Spacer(),
                const SkeletonBox(width: 80, height: 36, borderRadius: 12),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Feed Card Skeleton ────────────────────────────────────────────────────────

class FeedCardSkeleton extends StatelessWidget {
  const FeedCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonLoader(
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: context.bgColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: context.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const SkeletonBox(width: 90, height: 24, borderRadius: 20),
                const Spacer(),
                const SkeletonBox(width: 36, height: 36, borderRadius: 10),
              ],
            ),
            const SizedBox(height: 14),
            const SkeletonBox(width: double.infinity, height: 13),
            const SizedBox(height: 7),
            const SkeletonBox(width: 180, height: 13),
            const SizedBox(height: 7),
            const SkeletonBox(width: 120, height: 13),
            const SizedBox(height: 16),
            const SkeletonBox(width: double.infinity, height: 44, borderRadius: 12),
          ],
        ),
      ),
    );
  }
}

// ── Skeleton List ─────────────────────────────────────────────────────────────

class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.count = 3,
    this.type = SkeletonType.job,
  });

  final int count;
  final SkeletonType type;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        count,
        (i) => type == SkeletonType.feed
            ? const FeedCardSkeleton()
            : const JobCardSkeleton(),
      ),
    );
  }
}

enum SkeletonType { job, feed }
