import 'package:flutter/material.dart';

import '../core/neu.dart';
import '../core/theme.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
    this.actionLabel,
    this.iconColor,
    this.iconBackgroundColor,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? action;
  final String? actionLabel;
  final Color? iconColor;
  final Color? iconBackgroundColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = iconColor ?? context.primaryColor;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          NeuIconBox(
            icon: icon,
            size: 76,
            iconSize: 34,
            color: iconBackgroundColor ?? context.bgColor,
            iconColor: color,
            radius: 24,
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              color: context.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: context.textTertiary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
          if (action != null && actionLabel != null) ...[
            const SizedBox(height: 22),
            NeuPrimaryButton(
              label: actionLabel!,
              onTap: action,
              height: 48,
              radius: 14,
            ),
          ],
        ],
      ),
    );
  }
}

class EmptyStateInline extends StatelessWidget {
  const EmptyStateInline({
    super.key,
    required this.message,
    this.icon,
  });

  final String message;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.bgColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: context.cardSmShadow,
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon!, size: 20, color: context.textTertiary),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: context.textTertiary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
