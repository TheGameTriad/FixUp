import 'package:flutter/material.dart';

import '../core/theme.dart';

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase();

    Color bg;
    Color fg;
    Color dot;

    switch (normalized) {
      case "open":
        bg = context.primaryContainer;
        fg = context.primaryColor;
        dot = context.primaryColor;
        break;
      case "assigned":
        bg = AppColors.secondaryContainer;
        fg = AppColors.secondaryDark;
        dot = AppColors.secondary;
        break;
      case "completed":
        bg = context.successContainer;
        fg = context.isDark ? context.successColor : AppColors.successText;
        dot = context.successColor;
        break;
      default:
        bg = context.bgColor;
        fg = context.textSecondary;
        dot = context.textTertiary;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        boxShadow: context.cardSmShadow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: dot,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            normalized.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: fg,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}
