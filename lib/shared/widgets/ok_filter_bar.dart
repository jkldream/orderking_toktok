import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/ok_chip.dart';

/// 공정 / 지역 / 기술등급을 한 줄로 고르는 필터바.
class OkFilterBar extends ConsumerWidget {
  const OkFilterBar({
    super.key,
    required this.filter,
    required this.tradeOptions,
    required this.regionOptions,
    required this.onChanged,
  });

  final JobBoardFilter filter;
  final List<String> tradeOptions;
  final List<String> regionOptions;
  final ValueChanged<JobBoardFilter> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          _FilterDropdown(
            label: filter.trade ?? '공정',
            selected: filter.trade != null,
            items: ['전체', ...tradeOptions],
            onSelected: (value) {
              if (value == '전체') {
                onChanged(filter.copyWith(clearTrade: true));
              } else {
                onChanged(filter.copyWith(trade: value));
              }
            },
          ),
          const SizedBox(width: AppSpacing.xs),
          _FilterDropdown(
            label: filter.region ?? '지역',
            selected: filter.region != null,
            items: ['전체', ...regionOptions],
            onSelected: (value) {
              if (value == '전체') {
                onChanged(filter.copyWith(clearRegion: true));
              } else {
                onChanged(filter.copyWith(region: value));
              }
            },
          ),
          const SizedBox(width: AppSpacing.xs),
          ...SkillLevel.values.map((level) {
            final selected = filter.skillLevel == level;
            return Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: OkChip(
                label: level.label,
                selected: selected,
                onTap: () {
                  if (selected) {
                    onChanged(filter.copyWith(clearSkillLevel: true));
                  } else {
                    onChanged(filter.copyWith(skillLevel: level));
                  }
                },
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _FilterDropdown extends ConsumerWidget {
  const _FilterDropdown({
    required this.label,
    required this.selected,
    required this.items,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final List<String> items;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      onSelected: onSelected,
      color: AppColors.navyElevated,
      shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
      itemBuilder: (context) => items
          .map(
            (item) => PopupMenuItem(value: item, child: Text(item)),
          )
          .toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.goldSoft : AppColors.chipBackground,
          borderRadius: AppRadii.borderPill,
          border: Border.all(
            color: selected ? AppColors.gold : AppColors.divider,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium!.copyWith(
                    color: selected ? AppColors.gold : AppColors.textPrimary,
                  ),
            ),
            const SizedBox(width: AppSpacing.xxs),
            Icon(
              Icons.expand_more,
              size: AppSpacing.iconSm,
              color: selected ? AppColors.gold : AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
