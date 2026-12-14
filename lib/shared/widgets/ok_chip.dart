import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';

/// 선택 가능한 상태 칩 / 뱃지
class OkChip extends ConsumerWidget {
  const OkChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.color,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final bg = selected
        ? AppColors.gold
        : (color?.withValues(alpha: 0.2) ?? AppColors.chipBackground);
    final fg = selected
        ? AppColors.textOnGold
        : (color ?? AppColors.textPrimary);

    final child = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs + 2,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadii.borderPill,
      ),
      child: Text(
        label,
        style: textTheme.labelMedium!.copyWith(color: fg),
      ),
    );

    if (onTap == null) return child;
    return GestureDetector(onTap: onTap, child: child);
  }
}
