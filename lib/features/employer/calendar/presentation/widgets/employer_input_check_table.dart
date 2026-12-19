import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/employer/calendar/application/employer_site_contracts.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/application/input_check_table.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/poom_adjust_sheet.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/ok_chip.dart';

/// 업체 **투입 체킹 표** — 스펙 2.1.3 (확정 2026-12-18).
///
/// - 날짜가 행, 기공/준공/초공이 열입니다.
/// - 계약 때 약속한 등급별 인원수가 전 기간 기본으로 깔리고,
///   변경이 생긴 날만 그 칸이 계획과 달라집니다(`2→1`처럼 원래 숫자와 함께).
/// - **오늘 투입은 크게, 내일 예정은 미리** 보여 주고,
///   표 아래에 누적 품수·예상 정산액을 적습니다.
/// - **칸을 누르면 그 날짜·등급 기술자의 품수 조정으로 바로 갑니다** (검수 3).
///   팀 계약 인원은 업체가 품수를 고치지 않으므로(팀장 몫) 안내만 띄웁니다.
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

    // 개인 계약 + **팀원 배치(비공개 계약)** 를 함께 셉니다 — 현장 카드·인력배치와 같은 묶음.
    final contracts = ref
        .watch(employerSiteContractsProvider(siteId))
        .where((c) => c.trade == process!.name)
        .toList();
    final poomState = ref.watch(poomLedgerProvider);
    final today = DateTime.now();
    final table = buildInputCheckTable(
      process: process,
      contracts: contracts,
      poomValues: poomState.values,
      today: today,
    );
    final locked =
        contracts.isNotEmpty && contracts.every((c) => c.lockedAt(today));
    final hasTeam = contracts.any(
      (c) => c.contractType == ContractType.teamMember,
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
              if (locked)
                OkChip(
                  label: '최종 확정 · 수정 잠금',
                  color: AppColors.success,
                ),
              const SizedBox(width: AppSpacing.xxs),
              OkChip(
                label: '${table.days.length}일',
                color: AppColors.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.hairline),
          Text(
            '계약 때 약속한 등급별 인원이 전 기간 기본으로 깔립니다. '
            '바뀐 날만 그 칸이 달라지고(원래 숫자→바뀐 숫자), '
            '칸을 누르면 그 날짜·등급 워커의 품수 조정으로 갑니다.',
            style: textTheme.labelSmall!.copyWith(color: AppColors.textTertiary),
          ),
          const SizedBox(height: AppSpacing.n5),
          Text(
            '기록 단계 — 예정 → 당일 기록 → 최종 확정(잠금)',
            key: const Key('input-check-stage-legend'),
            style: textTheme.labelSmall!.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
          if (locked) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '최종 확정됨 · 수정 잠금 — 양쪽 확인(또는 3일 무응답 자동 확정)으로 '
              '품수·기간을 더 고칠 수 없습니다.',
              key: const Key('input-check-locked'),
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.success,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (hasTeam) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '팀 계약 인원은 팀장이 배치·품수를 맡습니다. '
              '업체는 팀장과 등급별 인원수만 봅니다.',
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          _TodayCard(
            table: table,
            textTheme: textTheme,
            processName: process.name,
          ),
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
          for (final day in table.days)
            _dayRow(
              context,
              ref,
              day,
              contracts: contracts,
              today: today,
              locked: locked,
            ),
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

  /// 칸을 눌렀을 때 — 그 날짜·등급 기술자의 품수 조정 시트로 (검수 3).
  Future<void> _openCell(
    BuildContext context,
    WidgetRef ref, {
    required InputCheckDay day,
    required String grade,
    required List<ContractMock> contracts,
    required DateTime today,
    required bool locked,
  }) async {
    if (locked) {
      _say(context, '최종 확정(잠금)된 공종입니다. 품수를 더 고칠 수 없습니다.');
      return;
    }
    final ledger = ref.read(poomLedgerProvider.notifier);
    final onDay = contracts
        .where((c) => c.coversDay(day.day) && _gradeOf(c) == grade)
        .toList();
    final editable = onDay
        .where(
          (c) =>
              c.contractType != ContractType.teamMember &&
              ledger.poomFor(c, day.day) > 0,
        )
        .toList();

    if (editable.isEmpty) {
      if (onDay.any((c) => c.contractType == ContractType.teamMember)) {
        _say(context, '팀 계약 인원의 배치·품수는 팀장이 맡습니다.');
      } else {
        _say(
          context,
          '${day.monthDayLabel} $grade 칸에는 투입된 워커가 없습니다. '
          '워커 줄에서 계약기간·품수를 확인해 주세요.',
        );
      }
      return;
    }

    if (editable.length == 1) {
      await showPoomAdjustSheet(context, editable.first, day: day.day);
      return;
    }

    final picked = await showModalBottomSheet<ContractMock>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                '${day.monthDayLabel} · $grade — 누구 품수를 고칠까요?',
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
            ),
            for (final contract in editable)
              ListTile(
                key: Key('input-check-pick-${contract.id}'),
                title: Text(contract.workerName),
                subtitle: Text(
                  '${_gradeOf(contract)} · '
                  '${ledger.poomFor(contract, day.day).toStringAsFixed(1)}품 · '
                  '${MoneyFormat.won(contract.dailyWage)}',
                ),
                trailing: const Icon(Icons.edit_note),
                onTap: () => Navigator.of(sheetContext).pop(contract),
              ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    await showPoomAdjustSheet(context, picked, day: day.day);
  }

  static String _gradeOf(ContractMock contract) =>
      contract.techTier.trim().isEmpty ? '기공' : contract.techTier.trim();

  static void _say(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// 오늘 투입 — 크게. 등급별 인원을 한눈에. **이 공종 하나의** 숫자입니다.
  Widget _TodayCard({
    required InputCheckTableData table,
    required TextTheme textTheme,
    required String processName,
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
                ? '오늘 투입 없음 (공사 기간 밖) · $processName'
                : '오늘 투입 · ${today.monthDayLabel} · $processName 공종',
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

  Widget _dayRow(
    BuildContext context,
    WidgetRef ref,
    InputCheckDay day, {
    required List<ContractMock> contracts,
    required DateTime today,
    required bool locked,
  }) {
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
              child: InkWell(
                key: Key('input-check-cell-tap-${day.monthDayLabel}-$grade'),
                borderRadius: AppRadii.borderXs,
                onTap: () => _openCell(
                  context,
                  ref,
                  day: day,
                  grade: grade,
                  contracts: contracts,
                  today: today,
                  locked: locked,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.hairline,
                  ),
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
