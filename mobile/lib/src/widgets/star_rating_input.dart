import 'package:flutter/material.dart';

import '../core/theme.dart';

class StarRatingInput extends StatelessWidget {
  const StarRatingInput({
    super.key,
    required this.rating,
    required this.onChanged,
    this.size = 30,
    this.enabled = true,
  });

  final int rating;
  final ValueChanged<int> onChanged;
  final double size;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    const selected = AppColors.secondary;
    final unselected = context.borderColor;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (index) {
        final star = index + 1;
        return IconButton(
          onPressed: enabled ? () => onChanged(star) : null,
          icon: Icon(
            star <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
            size: size,
            color: star <= rating ? selected : unselected,
          ),
          tooltip: "$star",
        );
      }),
    );
  }
}

