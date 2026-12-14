import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';

/// 애니메이션 없는 즉시 반응 선택 칩 — OkFilterBar와 동일 브랜드 골드 스타일
/// Material 위에 InkWell을 두어 호버/탭 잉크가 보이도록 함.
class RegisterSelectChip extends StatelessWidget {
  const RegisterSelectChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final shape = RoundedRectangleBorder(
      borderRadius: AppRadii.borderPill,
      side: BorderSide(
        color: selected ? AppColors.gold : AppColors.divider,
      ),
    );

    return Material(
      color: selected ? AppColors.goldSoft : AppColors.chipBackground,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: () => onSelected(!selected),
        hoverColor: AppColors.goldSoft,
        splashColor: AppColors.goldSoft,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Text(
            label,
            style: textTheme.labelMedium?.copyWith(
              color: selected ? AppColors.gold : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
