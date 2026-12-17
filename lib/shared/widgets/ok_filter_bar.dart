import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 공종 / 지역 / 기술등급을 한 줄로 고르는 필터바.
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
            label: filter.trade ?? '공종',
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
          // 등급 필터 — **체크박스(복수 선택)** (2026-12-18 팀장 직접 검수 17)
          for (final level in SkillLevel.values)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: _CheckChip(
                key: Key('grade-check-${level.label}'),
                label: level.label,
                checked: filter.skillLevels.contains(level),
                onTap: () => onChanged(filter.toggleSkillLevel(level)),
              ),
            ),
          // 팀 단위 보기 — 팀으로 구하는 공고만 (검수 21)
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xs),
            child: _CheckChip(
              key: const Key('team-only-check'),
              label: '팀 단위',
              checked: filter.teamOnly,
              onTap: () => onChanged(filter.copyWith(teamOnly: !filter.teamOnly)),
            ),
          ),
        ],
      ),
    );
  }
}

/// 체크박스형 필터 칩 — 체크 표시가 있고 여러 개를 함께 고를 수 있습니다.
class _CheckChip extends StatelessWidget {
  const _CheckChip({
    super.key,
    required this.label,
    required this.checked,
    required this.onTap,
  });

  final String label;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: checked ? AppColors.goldSoft : AppColors.chipBackground,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.borderPill,
        side: BorderSide(
          color: checked ? AppColors.gold : AppColors.divider,
        ),
      ),
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: AppRadii.borderPill,
        ),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                checked
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                size: AppSpacing.iconSm,
                color: checked ? AppColors.gold : AppColors.textTertiary,
              ),
              const SizedBox(width: AppSpacing.hairline),
              Text(
                label,
                style: textTheme.labelMedium!.copyWith(
                  color: checked ? AppColors.gold : AppColors.textPrimary,
                  fontWeight: checked ? FontWeight.w700 : null,
                ),
              ),
            ],
          ),
        ),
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
          .map((item) => PopupMenuItem(value: item, child: Text(item)))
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
