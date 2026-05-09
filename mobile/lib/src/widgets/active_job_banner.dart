import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/theme.dart';

class ActiveJobBanner extends StatefulWidget {
  const ActiveJobBanner({
    super.key,
    required this.job,
    required this.onOpen,
    required this.title,
  });

  final JobRequest job;
  final VoidCallback onOpen;
  final String title;

  @override
  State<ActiveJobBanner> createState() => _ActiveJobBannerState();
}

class _ActiveJobBannerState extends State<ActiveJobBanner>
    with TickerProviderStateMixin {
  late AnimationController _pulse;
  late AnimationController _ripple;
  late Animation<double> _scaleAnim;
  late Animation<double> _rippleAnim;
  late Animation<double> _rippleOpacity;

  @override
  void initState() {
    super.initState();

    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _scaleAnim = Tween<double>(begin: 0.92, end: 1.08).animate(
      CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
    );

    _ripple = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
    _rippleAnim = Tween<double>(begin: 0.6, end: 1.4).animate(
      CurvedAnimation(parent: _ripple, curve: Curves.easeOut),
    );
    _rippleOpacity = Tween<double>(begin: 0.6, end: 0.0).animate(
      CurvedAnimation(parent: _ripple, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _pulse.dispose();
    _ripple.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isAssigned = widget.job.status == "assigned";

    final List<Color> gradientColors = isAssigned
        ? [const Color(0xFF2563EB), const Color(0xFF1D4ED8)]
        : [const Color(0xFFFBBF24), const Color(0xFFF59E0B)];

    final Color glowColor =
        isAssigned ? const Color(0x282563EB) : const Color(0x28F59E0B);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(color: glowColor, blurRadius: 20, offset: const Offset(0, 8)),
          ...context.cardShadow,
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: widget.onOpen,
          splashColor: Colors.white.withValues(alpha: 0.12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                SizedBox(
                  width: 52,
                  height: 52,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      AnimatedBuilder(
                        animation: _ripple,
                        builder: (_, __) => Transform.scale(
                          scale: _rippleAnim.value,
                          child: Opacity(
                            opacity: _rippleOpacity.value,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: Colors.white, width: 1.5),
                              ),
                            ),
                          ),
                        ),
                      ),
                      ScaleTransition(
                        scale: _scaleAnim,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            isAssigned
                                ? Icons.bolt_rounded
                                : Icons.search_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.job.job.isEmpty
                            ? (widget.job.aiSummary ?? "In progress")
                            : widget.job.job,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 10),

                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 4,
                          offset: const Offset(0, 2)),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "View",
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded,
                          color: Colors.white, size: 16),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
