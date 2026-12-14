import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 업체 인맥 — 함께 일한 기술자를 등급(A/B/C)으로 저장해 둔 장부.
/// 등급을 고르는 순간이 곧 평가이고, 그 분포가 기술자 점수가 됩니다.
class EmployerContactsPage extends ConsumerStatefulWidget {
  const EmployerContactsPage({super.key});

  @override
  ConsumerState<EmployerContactsPage> createState() =>
      _EmployerContactsPageState();
}

class _EmployerContactsPageState extends ConsumerState<EmployerContactsPage> {
  DirectoryGrade? _filter;

  int _daysAgo(DateTime? day) {
    if (day == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today.difference(day).inDays;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final all = Mocks.directory;
    final list = _filter == null
        ? all
        : all.where((c) => c.grade == _filter).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '인맥',
                style: textTheme.headlineSmall!.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text('${all.length}명 저장', style: textTheme.bodySmall),
            ],
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            children: [
              _gradeChip(null, '전체 ${all.length}'),
              for (final grade in DirectoryGrade.values)
                _gradeChip(
                  grade,
                  '${grade.label} ${all.where((c) => c.grade == grade).length}',
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Text(
                    '저장된 인맥이 없습니다.',
                    style: textTheme.bodySmall,
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xxl,
                  ),
                  itemCount: list.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (context, index) =>
                      _contactCard(context, list[index]),
                ),
        ),
      ],
    );
  }

  Widget _gradeChip(DirectoryGrade? grade, String label) {
    final on = _filter == grade;
    final color = grade == null ? AppColors.gold : _gradeColor(grade);
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xxs),
      child: GestureDetector(
        onTap: () => setState(() => _filter = grade),
        behavior: HitTestBehavior.opaque,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          margin: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: on ? color.withValues(alpha: 0.18) : AppColors.chipBackground,
            borderRadius: AppRadii.borderPill,
            border: Border.all(
              color: on ? color : Colors.transparent,
            ),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium!.copyWith(
                  fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                  color: on ? color : AppColors.textSecondary,
                ),
          ),
        ),
      ),
    );
  }

  Color _gradeColor(DirectoryGrade grade) => switch (grade) {
        DirectoryGrade.ace => AppColors.success,
        DirectoryGrade.reserve => AppColors.info,
        DirectoryGrade.normal => AppColors.textSecondary,
      };

  Widget _contactCard(BuildContext context, DirectoryContactMock c) {
    final textTheme = Theme.of(context).textTheme;
    final color = _gradeColor(c.grade);
    final days = _daysAgo(c.lastWorked);

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Text(
              c.nickname.substring(0, 1),
              style: textTheme.titleSmall!.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        c.nickname,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall!.copyWith(fontSize: 15),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.16),
                        borderRadius: AppRadii.borderPill,
                      ),
                      child: Text(
                        '${c.grade.label} ${c.grade.code}',
                        style: textTheme.labelSmall!.copyWith(
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${c.tradeCode} · ${c.techTier} · 함께 ${c.contractCount}건',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 2),
                Text(
                  c.lastWorked == null
                      ? c.memo
                      : '$days일 전 함께 일함${c.memo.isEmpty ? '' : ' · ${c.memo}'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall!.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '${c.nickname}에게 전화',
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${c.nickname} · ${c.phone}')),
              );
            },
            iconSize: 21,
            color: AppColors.textPrimary,
            style: IconButton.styleFrom(
              minimumSize: const Size(46, 46),
              backgroundColor: AppColors.navyElevated,
              shape: const CircleBorder(),
            ),
            icon: const Icon(Icons.call_outlined),
          ),
        ],
      ),
    );
  }
}
