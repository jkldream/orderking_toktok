import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/application/input_check_table.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/ok_chip.dart';

/// 업체 **투입 체킹 표** — 스펙 2.1.3 (확정 2026-12-18).
///
/// - 날짜가 행, 기공/준공/초공이 열입니다.
/// - 계약 때 약속한 등급별 인원수가 전 기간 기본으로 깔리고,
///   변경이 생긴 날만 그 칸이 계획과 달라집니다(`2→1`처럼 원래 숫자와 함께).
/// - **오늘 투입은 크게, 내일 예정은 미리** 보여 주고,
///   표 아래에 누적 품수·예상 정산액을 적습니다.
class EmployerInputCheckTable extends ConsumerWidget {
  const EmployerInputCheckTable({
    super.key,
    required this.siteId,
    required this.processId,
  });

  final String siteId;
  final String processId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final site = ref.watch(
      employerSitesProvider.select((s) => s.siteById(siteId)),
    );
    if (site == null) return const SizedBox.shrink();
    SiteProcessMock? process;
    for (final p in site.processes) {
      if (p.id == processId) {
        process = p;
        break;
      }
    }
    if (process == null) return const SizedBox.shrink();

    final contracts = ref
        .watch(contractsProvider)
        .where((c) => c.siteId == siteId && c.trade == process!.name)
        .toList();
    final poomState = ref.watch(poomLedgerProvider);
    final today = DateTime.now();
    final table = buildInputCheckTable(
      process: process,
      contracts: contracts,
      poomValues: poomState.values,
      today: today,
    );

    return Container(
      key: const Key('input-check-table'),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('투입 체킹 표', style: textTheme.titleSmall),
              ),
              OkChip(
                label: '${table.days.length}일',
                color: AppColors.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.hairline),
          Text(
            '계약 때 약속한 등급별 인원이 전 기간 기본으로 깔립니다. '
            '바뀐 날만 그 칸을 고치고, 바뀐 날은 원래 숫자와 함께 보입니다.',
            style: textTheme.labelSmall!.copyWith(color: AppColors.textTertiary),
          ),
          const SizedBox(height: AppSpacing.sm),
          _TodayCard(table: table, textTheme: textTheme),
          const SizedBox(height: AppSpacing.xs),
          Text(
            table.tomorrowSummary,
            key: const Key('input-check-tomorrow'),
            style: textTheme.bodySmall!.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Divider(height: 1),
          _headerRow(textTheme),
          const Divider(height: 1),
          for (final day in table.days) _dayRow(context, day),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.xs),
          Text(
            table.totalsLine,
            key: const Key('input-check-totals'),
            style: textTheme.labelMedium!.copyWith(
              color: AppColors.gold,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            '전 기간 예정 ${MoneyFormat.poom(table.plannedPoom)}품 · '
            '오늘까지 ${MoneyFormat.won(table.cumulativeAmount)}',
            style: textTheme.labelSmall!.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
          if (table.changedDays.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '바뀐 날 ${table.changedDays.length}일 · '
              '${table.changedDays.map((d) => d.monthDayLabel).join(', ')}',
              style: textTheme.labelSmall!.copyWith(color: AppColors.warning),
            ),
          ],
        ],
      ),
    );
  }

  /// 오늘 투입 — 크게. 등급별 인원을 한눈에.
  Widget _TodayCard({
    required InputCheckTableData table,
    required TextTheme textTheme,
  }) {
    final today = table.today;
    return Container(
      key: const Key('input-check-today'),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.12),
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            today == null
                ? '오늘 투입 없음 (공사 기간 밖)'
                : '오늘 투입 · ${today.monthDayLabel}',
            style: textTheme.labelMedium!.copyWith(
              color: AppColors.gold,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (today != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Row(
              children: [
                for (final grade in table.grades)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          grade,
                          style: textTheme.labelSmall!.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          '${today.headcount(grade)}',
                          key: Key('input-check-today-$grade'),
                          style: textTheme.headlineMedium!.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          '약속 ${today.plannedHeadcount(grade)}',
                          style: textTheme.labelSmall!.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '${MoneyFormat.poom(today.poom)}품 · '
              '${MoneyFormat.won(today.amount)} · ${today.stage.label}',
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _headerRow(TextTheme textTheme) {
    final style = textTheme.labelSmall!.copyWith(
      color: AppColors.textTertiary,
      fontWeight: FontWeight.w700,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.n5),
      child: Row(
        children: [
          Expanded(flex: 2, child: Text('날짜', style: style)),
          for (final grade in kInputCheckGrades)
            Expanded(
              child: Text(
                grade,
                textAlign: TextAlign.center,
                style: style,
              ),
            ),
          Expanded(
            child: Text('기록', textAlign: TextAlign.right, style: style),
          ),
        ],
      ),
    );
  }

  Widget _dayRow(BuildContext context, InputCheckDay day) {
    final textTheme = Theme.of(context).textTheme;
    final base = day.isToday
        ? textTheme.bodySmall!.copyWith(
            color: AppColors.gold,
            fontWeight: FontWeight.w800,
          )
        : textTheme.bodySmall!;
    return Container(
      key: Key('input-check-day-${day.monthDayLabel}'),
      color: day.isToday ? AppColors.gold.withValues(alpha: 0.06) : null,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.hairline),
      child: Row(
        children: [
          Expanded(flex: 2, child: Text(day.monthDayLabel, style: base)),
          for (final grade in kInputCheckGrades)
            Expanded(
              child: Text(
                day.cells[grade]?.label ?? '-',
                key: Key('input-check-cell-${day.monthDayLabel}-$grade'),
                textAlign: TextAlign.center,
                style: (day.cells[grade]?.changed ?? false)
                    ? textTheme.bodySmall!.copyWith(
                        color: AppColors.warning,
                        fontWeight: FontWeight.w700,
                      )
                    : base,
              ),
            ),
          Expanded(
            child: Text(
              day.stage.label,
              textAlign: TextAlign.right,
              style: textTheme.labelSmall!.copyWith(
                color: switch (day.stage) {
                  InputDayStage.planned => AppColors.textTertiary,
                  InputDayStage.recorded => AppColors.info,
                  InputDayStage.locked => AppColors.success,
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
