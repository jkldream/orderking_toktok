import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';

/// 골드 FAB 표준 패턴
class OkFab extends ConsumerWidget {
  const OkFab({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Icons.add,
    this.extended = true,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData icon;
  final bool extended;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (extended) {
      return FloatingActionButton.extended(
        onPressed: onPressed,
        backgroundColor: AppColors.gold,
        foregroundColor: AppColors.textOnGold,
        icon: Icon(icon),
        label: Text(label),
      );
    }

    return FloatingActionButton(
      onPressed: onPressed,
      backgroundColor: AppColors.gold,
      foregroundColor: AppColors.textOnGold,
      tooltip: label,
      child: Icon(icon),
    );
  }
}
