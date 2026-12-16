import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';

IconData categoryIcon(String category) => switch (category.toLowerCase()) {
      'food' => Icons.restaurant_rounded,
      'travel' => Icons.directions_car_rounded,
      'bills' || 'utility' => Icons.receipt_rounded,
      'shopping' => Icons.shopping_bag_rounded,
      'personal care' => Icons.spa_rounded,
      'income' => Icons.south_west_rounded,
      'entertainment' => Icons.movie_rounded,
      'friends' => Icons.people_alt_rounded,
      'education' => Icons.school_rounded,
      'healthcare' => Icons.local_hospital_rounded,
      'subscription' => Icons.autorenew_rounded,
      _ => Icons.help_outline_rounded,
    };

class CategoryIconTile extends StatelessWidget {
  const CategoryIconTile({super.key, required this.category, this.size = 40});

  final String category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final hue = AppColors.forCategory(category);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: hue.withValues(alpha: AppColors.isDark ? 0.20 : 0.12),
        borderRadius: BorderRadius.circular(AppRadius.field),
      ),
      child: Icon(categoryIcon(category), size: size * 0.5, color: hue),
    );
  }
}
