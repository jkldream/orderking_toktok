import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/start/application/first_run_guide_provider.dart';

/// 첫 실행 안내 카드 — 업체 달력 위에 **한 번만** 뜹니다.
///
/// [알겠습니다]를 누르면 다시 보이지 않습니다(shared_preferences).
/// 관리자 읽기 전용 화면에서는 그리지 않습니다.
class FirstRunGuideCard extends ConsumerWidget {
  const FirstRunGuideCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(firstRunGuideProvider)) return const SizedBox.shrink();

    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        0,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.goldSoft,
          borderRadius: AppRadii.borderMd,
          border: Border.all(color: AppColors.gold),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.tips_and_updates_outlined,
                  size: AppSpacing.iconMd,
                  color: AppColors.gold,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    '오더킹 처음 오셨네요',
                    style: textTheme.titleSmall!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '현장을 등록하면 달력에 막대로 섭니다 · '
              '상단에서 기술자 모드로 바꿀 수 있습니다',
              style: textTheme.bodySmall,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () =>
                    ref.read(firstRunGuideProvider.notifier).dismiss(),
                child: const Text('알겠습니다'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
