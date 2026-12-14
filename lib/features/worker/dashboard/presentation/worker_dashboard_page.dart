import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';

/// 기술자 '내 스케줄' — 이번 달 수입 요약.
///
/// 이번 범위는 전면 구현이 아니라 합계까지만입니다.
/// 일한 날짜 × 품수 × 노임에서 뽑은 이번 달 수입 총액과, 그중
/// '입금 확인 완료' / '체결 예정' 두 갈래를 카드로 나눠 보여 줍니다.
/// 값은 [Mocks.workerIncome] 한 곳에서만 읽습니다. (화면에 숫자를 박지 않음)
class WorkerDashboardPage extends ConsumerWidget {
  const WorkerDashboardPage({super.key});

  static String won(int value) {
    final s = value.abs().toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '${buf.toString()}원';
  }

  static String poom(double p) =>
      p == p.roundToDouble() ? p.toInt().toString() : p.toString();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final income = Mocks.workerIncome;
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();

    if (income.days == 0) {
      return const OkEmptyState(
        message: '이번 달 출역 기록이 아직 없습니다.\n일감을 잡으면 여기에 수입 합계가 쌓입니다.',
        icon: Icons.calendar_month_outlined,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '내 스케줄',
                style: textTheme.headlineSmall!.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text('${now.year}년 ${now.month}월', style: textTheme.bodySmall),
            ],
          ),
        ),
        _totalCard(context, income: income),
        const SizedBox(height: AppSpacing.sm),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _splitCard(
                  context,
                  label: '입금 확인 완료',
                  days: income.paidDays,
                  amount: income.paidAmount,
                  color: AppColors.success,
                  icon: Icons.check_circle_outline_rounded,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _splitCard(
                  context,
                  label: '체결 예정',
                  days: income.upcomingDays,
                  amount: income.upcomingAmount,
                  color: AppColors.gold,
                  icon: Icons.schedule_rounded,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
          child: Text(
            '입금은 쌍방 확인입니다. 업체가 확인하고 내가 확인하면 ‘입금 확인 완료’로 넘어갑니다.',
            style: textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
          child: Text(
            '출역 캘린더와 안심 서류(신분증·통장·안전교육)는 다음 단계에서 붙입니다.',
            style: textTheme.bodySmall,
          ),
        ),
      ],
    );
  }

  /// 이번 달 수입 합계 — 화면에서 제일 큰 숫자
  Widget _totalCard(
    BuildContext context, {
    required WorkerIncomeMock income,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('이번 달 수입', style: textTheme.bodySmall),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            won(income.totalAmount),
            style: textTheme.headlineMedium!.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '${income.days}일 × ${poom(income.poom)}품 × ${won(income.dailyWage)}',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  /// 입금 확인 완료 / 체결 예정 — 두 갈래로 나눈 카드
  Widget _splitCard(
    BuildContext context, {
    required String label,
    required int days,
    required int amount,
    required Color color,
    required IconData icon,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: AppSpacing.iconMd, color: color),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium!.copyWith(
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            won(amount),
            style: textTheme.titleMedium!.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text('$days일치', style: textTheme.bodySmall),
        ],
      ),
    );
  }
}
