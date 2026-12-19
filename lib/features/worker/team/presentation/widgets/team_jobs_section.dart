import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/employer/calendar/application/employer_site_contracts.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';

/// 팀 공고 — 팀장 단독 지원 → 체결 후 팀원 달력 배치 (스펙 3.3).
///
/// - 팀은 **1인당 일당 × 인원**으로 등록합니다(개인 공고와 같은 산식).
/// - 지원 시점에는 등록 팀원 수를 업체에 보여 주지 않습니다.
/// - 체결 직후 업체에는 팀(팀장·인원수)만, 팀장 배치 확정 후 실제 팀원의
///   **이름·등급·투입 날짜만** 보입니다. 연락처와 내부 일당은 비공개입니다.
class TeamJobsSection extends ConsumerWidget {
  const TeamJobsSection({super.key, this.readOnly = false});

  /// 팀원 화면 — 팀장 오더 일정은 보되 업체 단가·총액은 감춥니다 (스펙 3.3 공유 비대칭).
  final bool readOnly;

  static String _md(DateTime d) => '${d.month}/${d.day}';

  /// 팀 공고 지원 — **조건을 보여 주고 한 번 더 받은 뒤** 지원합니다.
  /// (2026-12-18 구름이 기술자 2차 검수 1: 지원 확인 단계)
  Future<void> _confirmApply(
    BuildContext context,
    WidgetRef ref,
    TeamJob job,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final textTheme = Theme.of(dialogContext).textTheme;
        return AlertDialog(
          backgroundColor: AppColors.navySurface,
          title: const Text('팀으로 지원할까요?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                job.siteName,
                key: const Key('team-apply-confirm-site'),
                style: textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '${job.employerName} · 공종 ${job.trade} · ${job.region}',
                style: textTheme.bodySmall,
              ),
              Text(
                '${_md(job.startDate)}~${_md(job.endDate)} · '
                '1인당 ${MoneyFormat.won(job.dailyWage)} × ${job.headcount}명 = '
                '총 ${MoneyFormat.won(job.totalAmount)}',
                key: const Key('team-apply-confirm-terms'),
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '지원할 때는 팀원 수가 업체에 보이지 않습니다. '
                '체결되면 팀원 배치로 이어집니다.',
                style: textTheme.bodySmall!.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('취소'),
            ),
            TextButton(
              key: const Key('team-apply-confirm-submit'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('팀으로 지원'),
            ),
          ],
        );
      },
    );
    if (ok != true || !context.mounted) return;

    final applied = ref.read(teamJobsProvider.notifier).apply(job.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          applied
              ? '팀 공고에 지원했습니다 · 팀원 수는 업체에 보이지 않습니다'
              : '이미 지원했거나 지원할 수 없는 공고입니다.',
        ),
      ),
    );
  }

  /// 달력에 팀원 배치 — 토글 배치 화면으로 이동합니다 (스펙 3.3, v1.10.0).
  Future<void> _openPlacement(
    BuildContext context,
    WidgetRef ref,
    TeamJob job,
  ) async {
    final result = await context.push<Object?>('/team/dispatch/${job.id}');
    if (result == null || !context.mounted) return;
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('팀원 배치를 저장했습니다 · 확정 알림을 누르면 팀원에게 알림이 갑니다')),
      );
    }
    ref;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final jobs = ref.watch(teamJobsProvider);
    final team = ref.watch(teamSettlementProvider);
    final members = team.where((m) => m.membership.isMember).toList();
    final calendar = ref.watch(teamCalendarProvider);
    final info = ref.watch(teamInfoProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '팀 공고',
          style: textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          '팀 공고 지원은 팀장 단독입니다. 지원할 때 등록 팀원 수는 업체에 보이지 않고, '
          '팀 금액은 1인당 일당 × 인원입니다.',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final job in jobs)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Container(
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
                        child: Text(
                          job.siteName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall!.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xxs),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.n3,
                        ),
                        decoration: BoxDecoration(
                          color: _stageColor(job.stage).withValues(alpha: 0.16),
                          borderRadius: AppRadii.borderPill,
                        ),
                        child: Text(
                          readOnly && job.stage == TeamJobStage.open
                              ? '팀장 지원 가능'
                              : job.stage.label,
                          style: textTheme.labelSmall!.copyWith(
                            color: _stageColor(job.stage),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    readOnly
                        ? '${job.employerName} · 공종 ${job.trade} · ${job.region}'
                        : '${job.employerName} · 공종 ${job.trade} · ${job.region}',
                    style: textTheme.bodySmall,
                  ),
                  // 업체 단가·총액은 팀원 화면에서 감춥니다 (공유 비대칭, 스펙 3.3).
                  if (!readOnly)
                    Text(
                      '${_md(job.startDate)}–${_md(job.endDate)} · '
                      '1인당 ${MoneyFormat.won(job.dailyWage)} × ${job.headcount}명 = '
                      '총 ${MoneyFormat.won(job.totalAmount)}',
                      style: textTheme.bodySmall,
                    )
                  else
                    Text(
                      '${_md(job.startDate)}–${_md(job.endDate)} · ${job.headcount}명'
                      ' · 단가·총액 비공개',
                      style: textTheme.bodySmall,
                    ),
                  const SizedBox(height: AppSpacing.xs),
                  if (readOnly)
                    Text(
                      '팀원 화면에서는 팀장 현장 일정과 내 일정만 보이고 지원·배치 버튼은 팀장 전용입니다.',
                      style: textTheme.labelSmall!.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    )
                  else if (job.stage == TeamJobStage.open) ...[
                    SizedBox(
                      height: AppSpacing.xxl - AppSpacing.xs,
                      child: ElevatedButton.icon(
                        key: Key('team-job-apply-${job.id}'),
                        onPressed: () => _confirmApply(context, ref, job),
                        icon: const Icon(Icons.send_rounded, size: 16),
                        label: const Text(
                          '팀으로 지원',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ] else if (job.stage == TeamJobStage.applied) ...[
                    Text(
                      '업체가 체결을 확정하면 여기에서 팀원 달력 배치로 이어집니다.',
                      style: textTheme.bodySmall,
                    ),
                  ] else if (job.stage == TeamJobStage.hired) ...[
                    SizedBox(
                      height: AppSpacing.xxl - AppSpacing.xs,
                      child: OutlinedButton.icon(
                        key: Key('team-job-place-${job.id}'),
                        onPressed: () => _openPlacement(context, ref, job),
                        icon: const Icon(
                          Icons.calendar_month_outlined,
                          size: 16,
                        ),
                        label: const Text(
                          '달력에 팀원 배치',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ] else ...[
                    Text(
                      '달력에 팀원 배치를 확정했습니다 · 팀원에게 알림을 보냈고 '
                      '팀 정산에 반영됩니다.',
                      style: textTheme.bodySmall!.copyWith(
                        color: AppColors.success,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        _employerCard(context, ref, jobs, members, calendar, info.currentLeader),
      ],
    );
  }

  Color _stageColor(TeamJobStage stage) => switch (stage) {
    TeamJobStage.open => AppColors.info,
    TeamJobStage.applied => AppColors.warning,
    TeamJobStage.hired => AppColors.gold,
    TeamJobStage.placed => AppColors.success,
  };

  /// 업체에 보이는 팀 카드 — 노출 범위 확인용 (스펙 3.3·1.5).
  ///
  /// 내용은 **업체가 실제로 보는 [EmployerTeamExposure]와 같은 셈**으로 만듭니다 —
  /// 등급별 인원수는 배치된 팀원을 **사람마다 한 번만** 셉니다
  /// (2026-12-19 정다현 님 피클 P1: 근무일수만큼 곱해져 부풀리던 버그).
  Widget _employerCard(
    BuildContext context,
    WidgetRef ref,
    List<TeamJob> jobs,
    List<TeamMember> members,
    TeamCalendarState calendar,
    String teamLeader,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final placedContracts = calendar.contracts
        .where((c) => c.placementConfirmed)
        .toList()
        .reversed
        .toList();
    final hiredNotPlaced = jobs
        .where((j) => j.stage == TeamJobStage.hired)
        .toList();
    final poomLedger = ref.read(poomLedgerProvider.notifier);

    return Container(
      key: const Key('team-employer-card'),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '업체에 보이는 팀 카드',
            style: textTheme.titleSmall!.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xxs),
          for (final j in hiredNotPlaced)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
              child: Text(
                '${j.siteName} · 팀(팀장 $teamLeader · ${j.headcount}명) · 배치 전',
                style: textTheme.bodySmall!.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          for (final c in placedContracts.take(3)) ...[
            Builder(
              builder: (context) {
                final exposure = EmployerTeamExposure.of(
                  team: c,
                  calendar: calendar,
                  members: members,
                  poomLedger: poomLedger,
                );
                // 등급별 인원수는 배치된 팀원을 memberId 마다 **한 번만** 셉니다.
                // (예전에는 날마다 쌓인 배치 행을 전부 세어 근무일수만큼 부풀었습니다)
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${c.siteName} · 팀장 $teamLeader · ${exposure.headcount}명',
                      key: Key('team-preview-title-${c.id}'),
                      style: textTheme.bodySmall!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    // 스펙 3.3(2026-12-18 개정): 업체에게는 **등급별 인원수만** 보입니다.
                    // 팀원 이름·연락처·내부 일당은 배치 뒤에도 열리지 않습니다.
                    Wrap(
                      spacing: AppSpacing.xxs,
                      runSpacing: AppSpacing.xxs,
                      children: [
                        for (final grade in kTeamGrades)
                          if ((exposure.gradeCounts[grade] ?? 0) > 0)
                            Container(
                              key: Key('team-preview-grade-${c.id}-$grade'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                                vertical: AppSpacing.n3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.chipBackground,
                                borderRadius: AppRadii.borderPill,
                              ),
                              child: Text(
                                '$grade ${exposure.gradeCounts[grade]}명',
                                style: textTheme.labelSmall,
                              ),
                            ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                  ],
                );
              },
            ),
          ],
          Text(
            '체결 직후에는 팀(팀장·인원수)만, 배치 확정 뒤에는 '
            '팀장과 등급별(기공·준공·초공) 인원수만 보입니다. '
            '팀원 이름·연락처·받는 일당은 업체에 보이지 않습니다.',
            style: textTheme.labelSmall!.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

