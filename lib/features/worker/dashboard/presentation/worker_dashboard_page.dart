import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/applications/presentation/widgets/application_confirm_sheet.dart';
import 'package:order_king/features/worker/dashboard/application/worker_schedule_notifier.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/contract_change_request_for_day.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/worker_day_diary.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/worker_day_detail_card.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/worker_month_calendar.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/worker_poom_change_log.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/month_bar_layout.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';

/// 워커 '개인' — 이번 달 출역 달력 + 선택한 날짜 상세 + 수입 요약.
///
/// 업체 '현장' 탭처럼 **들어오자마자 상단에 월 달력**을 놓습니다 (2026-12-18 확정 검수안).
/// 달력 바로 아래에 **선택한 날짜 상세**([WorkerDayDetailCard])를 두어, 날짜를 누르면
/// 스크롤하지 않아도 위쪽 화면에서 바로 그 날 상세가 바뀌어 보입니다 (2026-12-19 확정).
/// 월별 수입 요약과 품수 변경 기록은 날짜 상세 아래로 내립니다.
/// 업체 달력과 같은 엔진(월 격자·4px 막대·레인·‹ › 이동)을 쓰되, 여기서는
/// **보기만** 합니다. 현장 추가·수정·공종 페인팅·이의 신고 자리는 없습니다.
/// 숫자는 전부 [Mocks.workerShifts] 한 곳에서 계산합니다 — 달력 막대, 날짜 상세,
/// 월 요약, 기존 수입 카드가 같은 출처라 서로 어긋나지 않습니다.
class WorkerDashboardPage extends ConsumerWidget {
  const WorkerDashboardPage({super.key});

  static String won(int value) => MoneyFormat.won(value);

  static String poom(double p) => MoneyFormat.poom(p);

  /// 그 줄의 그 날 입금 확인 — 계약의 그 날짜가 채워지고, 달력 점이 체크로 바뀝니다.
  /// 누르면 바로 처리하지 않고 **업체·현장·그날 품수·금액을 보여 주고** 한 번 더 받습니다.
  /// (2026-12-18 구름이 기술자 2차 검수 1: 입금 확인 확인 단계)
  Future<void> _confirmPaid(
    BuildContext context,
    WorkerScheduleNotifier notifier,
    WorkerShiftMock shift,
  ) async {
    final ok = await showApplicationConfirmSheet(
      context,
      title: '입금 확인',
      message:
          '${shift.companyName}\n'
          '${shift.siteName} · ${shift.day.month}/${shift.day.day}\n'
          '${MoneyFormat.poom(shift.poom)}품 · ${MoneyFormat.won(shift.amount)}\n\n'
          '입금받은 것이 맞으면 확인을 눌러 주세요. 그 날이 ‘입금 확인 완료’로 바뀝니다.',
      confirmLabel: '입금 확인',
      confirmColor: AppColors.success,
    );
    if (!ok || !context.mounted) return;

    final done = notifier.confirmPaid(shift);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          done ? '입금 확인을 남겼습니다 · ${shift.siteName}' : '이미 확인한 날입니다.',
        ),
      ),
    );
  }

  /// 미입금 이의 제기 — **눌러도 바로 미지불이 아닙니다** (스펙 1.4).
  /// 업체에게만 알림이 가고 3일 유예를 줍니다.
  Future<void> _claimUnpaid(
    BuildContext context,
    WorkerScheduleNotifier notifier,
    WorkerShiftMock shift,
  ) async {
    final ok = await showApplicationConfirmSheet(
      context,
      title: '미입금 이의 제기',
      message:
          '${shift.companyName}\n'
          '${shift.siteName} · ${shift.day.month}/${shift.day.day}\n'
          '${MoneyFormat.poom(shift.poom)}품 · ${MoneyFormat.won(shift.amount)}\n\n'
          '누르면 업체에게만 알림이 가고 3일 유예를 줍니다. '
          '유예 안에 해결하면 미지불 표시가 남지 않고, '
          '3일이 지나도 확인이 없으면 그때 미지불로 표시됩니다.',
      confirmLabel: '이의 제기',
      confirmColor: AppColors.warning,
    );
    if (!ok || !context.mounted) return;

    final outcome = notifier.claimUnpaid(shift);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(switch (outcome) {
          UnpaidClaimOutcome.claimed => '이의를 접수했습니다 · 업체 알림 · 3일 유예가 시작됩니다',
          UnpaidClaimOutcome.notDue => '아직 지급 기한이 지나지 않았습니다.',
          UnpaidClaimOutcome.alreadyClaimed => '이미 이의를 제기한 건입니다.',
          UnpaidClaimOutcome.resolvedClaim => '이미 입금 확인이 끝난 건입니다.',
          _ => '이의를 남길 수 없습니다.',
        }),
      ),
    );
  }

  /// 유예 중 이의 철회 — 표시 없이 원래대로 돌아갑니다.
  Future<void> _withdrawClaim(
    BuildContext context,
    WorkerScheduleNotifier notifier,
    WorkerShiftMock shift,
  ) async {
    final outcome = notifier.withdrawUnpaidClaim(shift);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(switch (outcome) {
          UnpaidClaimOutcome.withdrawn => '이의를 철회했습니다 · 미지불 표시가 남지 않습니다',
          UnpaidClaimOutcome.graceOver => '3일 유예가 지나 철회할 수 없습니다.',
          UnpaidClaimOutcome.noClaim => '철회할 이의가 없습니다.',
          _ => '이의를 철회할 수 없습니다.',
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(workerScheduleProvider);
    final notifier = ref.read(workerScheduleProvider.notifier);
    final textTheme = Theme.of(context).textTheme;
    final month = state.focusedMonth;

    // 이번 달(달력이 보는 달) 합계 — 카드와 달력이 같은 계산을 씁니다.
    final income = WorkerIncomeMock.fromShifts(state.monthShifts);
    final hasShifts = state.hasMonthShifts;
    final now = DateTime.now();
    final isCurrentMonth = month.year == now.year && month.month == now.month;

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
                '개인',
                style: textTheme.headlineSmall!.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              // `구인·구직 현황` — 개인으로 지원·체결·입금대기·완료한 건만 보는 별도 화면
              // (2026-12-19 확정, 제목 줄 오른쪽 끝 — 팀 탭의 같은 버튼과 통일).
              // 월 표기는 아래 달력 헤더에 있으므로 제목 줄에서는 뺐습니다.
              TextButton.icon(
                key: const Key('personal-jobseeking-button'),
                onPressed: () =>
                    context.push('/jobs/my-applications?scope=personal'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, AppSpacing.xl),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: AppColors.gold,
                ),
                icon: const Icon(
                  Icons.assignment_outlined,
                  size: AppSpacing.iconSm,
                ),
                label: const Text(
                  '구인·구직 현황',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        // 월 달력 맨 위 — 업체 '현장' 탭과 같은 구조 (2026-12-18 확정 검수안).
        WorkerMonthCalendar(
          focusedMonth: month,
          selectedDate: state.selectedDate,
          shifts: state.shifts,
          onSelectDate: notifier.selectDate,
          onShiftMonth: notifier.shiftMonth,
        ),
        const SizedBox(height: AppSpacing.xs),
        _Legend(hasRest: state.monthRestDays.isNotEmpty),
        const SizedBox(height: AppSpacing.sm),
        // **선택한 날짜 상세를 달력 바로 아래에** 둡니다 (2026-12-19 확정).
        // 날짜를 누르면 스크롤하지 않아도 위쪽 화면에서 바로 상세가 바뀝니다.
        WorkerDayDetailCard(
          date: state.selectedDate,
          shifts: state.shiftsOn(state.selectedDate),
          onConfirmPaid: (shift) => _confirmPaid(context, notifier, shift),
          onClaimUnpaid: (shift) => _claimUnpaid(context, notifier, shift),
          onWithdrawClaim: (shift) => _withdrawClaim(context, notifier, shift),
          footer: WorkerDayDiary(
            date: state.selectedDate,
            shifts: state.shiftsOn(state.selectedDate),
          ),
        ),
        // 늘어나는 계약 변경은 상대(나)의 수락이 있어야 반영됩니다 (스펙 1.3).
        const SizedBox(height: AppSpacing.xs),
        ContractChangeRequestForDay(
          date: state.selectedDate,
          contractIds: state
              .shiftsOn(state.selectedDate)
              .map((s) => s.contractId)
              .where((id) => id.isNotEmpty)
              .toSet()
              .toList(),
        ),
        const SizedBox(height: AppSpacing.sm),
        // 월별 수입 요약은 날짜 상세 아래로 내립니다.
        if (hasShifts) ...[
          _totalCard(context, income: income, month: month),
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
              '입금 확인은 두 단계입니다. 업체가 입금하고 확인을 요청하면, 내가 확인해 ‘입금 확인 완료’로 넘어갑니다.',
              style: textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _monthSummary(context, state: state, income: income),
          const SizedBox(height: AppSpacing.sm),
          WorkerPoomChangeLog(month: month),
        ] else
          OkEmptyState(
            message: isCurrentMonth
                ? '이번 달 출역 기록이 아직 없습니다.\n일감을 잡으면 여기에 출역과 수입이 쌓입니다.'
                : '${month.month}월에는 출역 기록이 없습니다.',
            icon: Icons.calendar_month_outlined,
          ),
        const SizedBox(height: AppSpacing.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
          child: Text(
            '출역은 업체가 배정한 날 그대로 보입니다. 일정이 다르면 업체와 바로 통화해 주세요.',
            style: textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
          child: Text(
            '일정이 없는 빈 날은 업체 인맥 화면에서 ‘일할 수 있는 날’로 표시됩니다. '
            '휴무·체결로 찬 날은 가용 불가로 잡힙니다.',
            style: textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
          child: Text(
            '안심 서류(신분증·통장·안전교육)는 앱에 저장하지 않고 체결 후 당사자끼리 직접 전달합니다.',
            style: textTheme.bodySmall,
          ),
        ),
      ],
    );
  }

  /// 이번 달 요약 한 줄 — 출역 일수 · 품수 · 노임, 그리고 입금 확인/체결 예정.
  Widget _monthSummary(
    BuildContext context, {
    required WorkerScheduleState state,
    required WorkerIncomeMock income,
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
          Text(
            '${state.focusedMonth.month}월 출역 ${state.monthDayCount}일 · '
            '${MoneyFormat.poom(state.monthPoom)}품 · '
            '${MoneyFormat.won(state.monthAmount)}',
            style: textTheme.labelMedium!.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          if (state.monthRestDays.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.hairline),
            Text(
              '0품 휴무 ${state.monthRestDays.length}일은 정산에서 빠집니다',
              style: textTheme.labelSmall!.copyWith(color: AppColors.info),
            ),
          ],
          const SizedBox(height: AppSpacing.xxs),
          Row(
            children: [
              Icon(
                Icons.check_rounded,
                size: AppSpacing.iconSm,
                color: AppColors.success,
              ),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: Text(
                  '입금 확인 ${income.paidDays}일 ${MoneyFormat.won(income.paidAmount)}',
                  style: textTheme.bodySmall,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(Icons.circle, size: AppSpacing.xs, color: AppColors.warning),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: Text(
                  '체결 예정 ${income.upcomingDays}일 ${MoneyFormat.won(income.upcomingAmount)}',
                  style: textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 이번 달 수입 합계 — 화면에서 제일 큰 숫자
  ///
  /// 달을 넘겨 보면 그 달 기준으로 제목·숫자가 함께 바뀝니다 (2026-12-19 통일).
  Widget _totalCard(
    BuildContext context, {
    required WorkerIncomeMock income,
    required DateTime month,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();
    final title = month.year == now.year && month.month == now.month
        ? '이번 달 수입'
        : (month.year == now.year
              ? '${month.month}월 수입'
              : '${month.year}년 ${month.month}월 수입');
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
          Text(title, style: textTheme.bodySmall),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            won(income.totalAmount),
            style: textTheme.headlineMedium!.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          // 반나절이 없고 단가가 하나면 곱셈 한 줄로 정확히 말합니다.
          // 섞여 있으면 곱셈을 쓰지 않고 '일수 · 품수'와 품당 단가로 적습니다.
          if (income.isSimpleMultiplication)
            Text(
              '${income.days}일 × ${won(income.ratePerPoom)}',
              style: textTheme.bodySmall,
            )
          else ...[
            Text(
              '${income.days}일 · ${poom(income.totalPoom)}품',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.hairline),
            Text(
              income.uniformPoomRate
                  ? '일당 건이 섞여 1품을 ${won(income.ratePerPoom)}으로 환산'
                  : '일당 건이 섞여 1품 평균 ${won(income.ratePerPoom)}',
              style: textTheme.bodySmall!.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ],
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

/// 달력 아래 범례 — 색과 글자를 함께 (스펙 1.15·3.2).
///
/// 막대(일정)와 날짜 칸 표시(입금 확인·체결 예정)를 **한 범례**에서 설명합니다.
/// (2026-12-17 구름이 1차 검수: 막대 색과 겹침 표시 설명이 없었다)
class _Legend extends StatelessWidget {
  const _Legend({required this.hasRest});

  final bool hasRest;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final style = textTheme.labelSmall!.copyWith(
      color: AppColors.textSecondary,
    );

    Widget item(IconData icon, Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: AppSpacing.iconSm, color: color),
        const SizedBox(width: AppSpacing.hairline),
        Text(label, style: style),
      ],
    );

    /// 막대 하나 — 색이 현장마다 다르다는 것을 두 색으로 보여 줍니다.
    Widget barItem() => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          key: const Key('worker-legend-bar-color'),
          width: AppSpacing.n14 + AppSpacing.xxs,
          height: MonthCalendarMetrics.barHeight,
          color: SiteColorPalette.at(1),
        ),
        const SizedBox(width: AppSpacing.xs),
        Container(
          width: AppSpacing.n10,
          height: MonthCalendarMetrics.barHeight,
          color: SiteColorPalette.at(6),
        ),
        const SizedBox(width: AppSpacing.hairline),
        Text(WorkerMonthCalendar.barColorLegend, style: style),
      ],
    );

    /// 겹침 — 같은 날 두 현장이면 막대가 두 줄.
    Widget overlapItem() => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          key: const Key('worker-legend-overlap'),
          width: AppSpacing.n14 + AppSpacing.xxs,
          height:
              MonthCalendarMetrics.barHeight * 2 + MonthCalendarMetrics.barGap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: MonthCalendarMetrics.barHeight,
                color: SiteColorPalette.at(1),
              ),
              Container(
                height: MonthCalendarMetrics.barHeight,
                color: SiteColorPalette.at(6),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.hairline),
        Text(WorkerMonthCalendar.overlapLegend, style: style),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xxs,
        children: [
          barItem(),
          overlapItem(),
          item(Icons.check_rounded, AppColors.success, '입금 확인 완료'),
          item(Icons.circle, AppColors.warning, '체결 예정·미지불'),
          if (hasRest) item(Icons.water_drop_outlined, AppColors.info, '0품 휴무'),
          item(Icons.star, AppColors.warning, '품수 변경'),
        ],
      ),
    );
  }
}
