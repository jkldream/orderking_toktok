import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/providers/nav_provider.dart';

/// 업체 — **내 구인 현황** 별도 전체 화면 (2026-12-19 확정).
///
/// 워커의 `JobSeekingHistoryPage`(내 일감 현황)와 짝을 이루는 업체용 화면입니다.
/// 업체가 올린 공고·지원자·체결·정산을 네 단계 탭
/// `[모집중·지원 | 체결확정 | 입금대기 | 완료]`으로 모아 보여 주고,
/// 각 항목을 누르면 지원자 관리(`/jobs/:id/applicants`)나
/// 계약 문서(`/contract/:id`)·현장 인력배치(`/order/schedule/dispatch/:siteId`)로
/// 바로 이동합니다.
enum EmployerJobStage {
  recruiting('모집중·지원'),
  hired('체결확정'),
  paymentDue('입금대기'),
  done('완료');

  const EmployerJobStage(this.label);

  final String label;

  /// 계약의 정산 단계 → 업체 구인 현황 단계
  static EmployerJobStage fromSettlement(ContractSettlement settlement) =>
      switch (settlement) {
        ContractSettlement.scheduled => EmployerJobStage.hired,
        ContractSettlement.paymentDue => EmployerJobStage.paymentDue,
        ContractSettlement.done => EmployerJobStage.done,
        ContractSettlement.cancelled => EmployerJobStage.done,
      };
}

class EmployerJobStatusPage extends ConsumerStatefulWidget {
  const EmployerJobStatusPage({super.key});

  @override
  ConsumerState<EmployerJobStatusPage> createState() =>
      _EmployerJobStatusPageState();
}

class _EmployerJobStatusPageState extends ConsumerState<EmployerJobStatusPage> {
  EmployerJobStage _stage = EmployerJobStage.recruiting;

  static String _md(DateTime d) => '${d.month}/${d.day}';

  String _siteNameOf(ContractMock c, Map<String, EmployerSiteMock> sites) {
    final site = sites[c.siteId];
    final name = site?.siteName ?? c.snapshot?.siteName ?? '';
    return name.trim().isNotEmpty ? name : (c.trade.isNotEmpty ? c.trade : '현장');
  }

  void _openJobsBoard() {
    final menus = homeMenusFor(ref.read(modeProvider));
    final index = menus.indexWhere((m) => m.id == 'jobs');
    ref.read(navIndexProvider.notifier).select(index < 0 ? 0 : index);
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final today = DateTime.now();
    final jobs = ref.watch(jobBoardJobsProvider);
    final applications = ref.watch(applicationsProvider);
    final contracts = ref.watch(contractsProvider);
    final sites = ref.watch(employerSitesProvider).sites;
    final siteById = <String, EmployerSiteMock>{for (final s in sites) s.id: s};

    // 업체가 올린 공고 — 운영자가 내린 공고는 뺍니다.
    final myJobs = jobs.where((j) => !j.isHidden).toList();
    // 공고는 모집 중인 것이 먼저, 마감·지난 공고는 아래로.
    final openJobs = myJobs.where((j) => j.isRecruitActiveOn(today)).toList();
    final closedJobs = myJobs.where((j) => !j.isRecruitActiveOn(today)).toList()
      ..sort((a, b) => b.workStartDate.compareTo(a.workStartDate));

    // 업체 현장에 연결된 계약(체결·정산) — 내 현장 목록에 있는 현장의 계약.
    final siteContracts = contracts
        .where((c) => c.siteId.isEmpty || siteById.containsKey(c.siteId))
        .toList();
    final byStage = <EmployerJobStage, List<ContractMock>>{
      for (final s in EmployerJobStage.values) s: <ContractMock>[],
    };
    for (final c in siteContracts) {
      byStage[EmployerJobStage.fromSettlement(c.settlementOn(today))]!.add(c);
    }
    byStage[EmployerJobStage.hired]!.sort(
      (a, b) => a.startDate.compareTo(b.startDate),
    );
    byStage[EmployerJobStage.paymentDue]!.sort(
      (a, b) => a.endDate.compareTo(b.endDate),
    );
    byStage[EmployerJobStage.done]!.sort(
      (a, b) => b.endDate.compareTo(a.endDate),
    );

    final counts = <EmployerJobStage, int>{
      EmployerJobStage.recruiting: openJobs.length,
      EmployerJobStage.hired: byStage[EmployerJobStage.hired]!.length,
      EmployerJobStage.paymentDue: byStage[EmployerJobStage.paymentDue]!.length,
      EmployerJobStage.done: byStage[EmployerJobStage.done]!.length,
    };

    return Scaffold(
      backgroundColor: AppColors.darkNavy,
      appBar: AppBar(
        backgroundColor: AppColors.navySurface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('employer-job-status-back'),
          tooltip: '뒤로',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('내 구인 현황'),
        actions: [
          TextButton(
            key: const Key('employer-job-status-board'),
            onPressed: _openJobsBoard,
            child: const Text('구인 둘러보기'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                0,
              ),
              child: Text(
                '올린 공고·지원자·체결·정산이 단계별로 여기 한 곳에 모입니다. '
                '항목을 누르면 지원자 관리나 계약 문서·현장으로 바로 갑니다.',
                style: textTheme.bodySmall,
              ),
            ),
            _StageTabs(
              selected: _stage,
              counts: counts,
              onSelect: (stage) => setState(() => _stage = stage),
            ),
            Expanded(
              child: _stage == EmployerJobStage.recruiting
                  ? _recruitingList(
                      context,
                      openJobs: openJobs,
                      closedJobs: closedJobs,
                      applications: applications,
                      today: today,
                    )
                  : _contractList(
                      context,
                      rows: byStage[_stage]!,
                      siteById: siteById,
                      today: today,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyStage(EmployerJobStage stage) {
    final textTheme = Theme.of(context).textTheme;
    final (message, hint) = switch (stage) {
      EmployerJobStage.recruiting => (
        '모집 중인 구인 공고가 없습니다.',
        '구인 게시판에서 [구인공고 추가]로 첫 공고를 올려 보세요.',
      ),
      EmployerJobStage.hired => (
        '체결 확정된 계약이 없습니다.',
        '지원자를 채용하면 이 현장의 체결·정산이 여기에 쌓입니다.',
      ),
      EmployerJobStage.paymentDue => (
        '입금을 기다리는 계약이 없습니다.',
        '작업 종료일이 지나면 여기서 입금 확인을 요청합니다.',
      ),
      EmployerJobStage.done => (
        '끝난 계약이 아직 없습니다.',
        '입금 확인을 마친 계약이 여기에 남습니다.',
      ),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, style: textTheme.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xs),
            Text(
              hint,
              style: textTheme.bodySmall!.copyWith(
                color: AppColors.textTertiary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _recruitingList(
    BuildContext context, {
    required List<JobPostingMock> openJobs,
    required List<JobPostingMock> closedJobs,
    required List<JobApplication> applications,
    required DateTime today,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final all = [...openJobs, ...closedJobs];
    if (all.isEmpty) return _emptyStage(EmployerJobStage.recruiting);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      children: [
        for (final job in all) ...[
          _jobRow(context, job, applications, today, textTheme),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }

  Widget _jobRow(
    BuildContext context,
    JobPostingMock job,
    List<JobApplication> applications,
    DateTime today,
    TextTheme textTheme,
  ) {
    final counts = JobApplicantCounts.of(job.id, applications);
    final active = job.isRecruitActiveOn(today);
    final statusLabel = job.statusLabelOn(today);
    final statusColor = active ? AppColors.gold : AppColors.textSecondary;
    final days = job.workEndDate.difference(job.workStartDate).inDays + 1;

    return Material(
      color: AppColors.navySurface,
      borderRadius: AppRadii.borderMd,
      child: InkWell(
        key: Key('employer-status-job-${job.id}'),
        borderRadius: AppRadii.borderMd,
        onTap: () => context.push('/jobs/${job.id}/applicants'),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: AppRadii.borderMd,
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: AppSpacing.xxs,
                      runSpacing: AppSpacing.hairline,
                      children: [
                        _Badge(label: statusLabel, color: statusColor),
                        if (job.isPrivate)
                          _Badge(
                            label: '비공개',
                            color: AppColors.info,
                          ),
                        if (job.recruitAsTeam)
                          _Badge(label: '팀', color: AppColors.gold),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    '${_md(job.workStartDate)}~${_md(job.workEndDate)} · $days일',
                    style: textTheme.labelSmall,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                job.siteName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.hairline),
              Text(
                '${job.tradeName} · ${job.region} · 모집 ${job.headcount}명 · '
                '일당 ${MoneyFormat.won(job.dailyWage)}',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.hairline),
              Text(
                '지원 ${counts.total}명 · 대기 ${counts.waiting}명 · '
                '확정 ${counts.hired}명',
                key: Key('employer-status-job-counts-${job.id}'),
                style: textTheme.bodySmall!.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: Key('employer-status-applicants-${job.id}'),
                  onPressed: () => context.push('/jobs/${job.id}/applicants'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, AppSpacing.xl),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: AppColors.gold,
                  ),
                  icon: const Icon(Icons.people_alt_outlined,
                      size: AppSpacing.iconSm),
                  label: const Text(
                    '지원자 관리',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _contractList(
    BuildContext context, {
    required List<ContractMock> rows,
    required Map<String, EmployerSiteMock> siteById,
    required DateTime today,
  }) {
    if (rows.isEmpty) return _emptyStage(_stage);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) =>
          _contractRow(context, rows[index], siteById, today),
    );
  }

  Widget _contractRow(
    BuildContext context,
    ContractMock c,
    Map<String, EmployerSiteMock> siteById,
    DateTime today,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final siteName = _siteNameOf(c, siteById);
    final settlement = c.settlementOn(today);
    final locked = c.isDocumentLocked;
    final payLabel = switch (settlement) {
      ContractSettlement.scheduled => '체결확정',
      ContractSettlement.paymentDue => '입금대기',
      ContractSettlement.done => '완료',
      ContractSettlement.cancelled => '취소',
    };
    final payColor = switch (settlement) {
      ContractSettlement.scheduled => AppColors.gold,
      ContractSettlement.paymentDue => AppColors.warning,
      ContractSettlement.done => AppColors.success,
      ContractSettlement.cancelled => AppColors.textSecondary,
    };
    final days = c.endDate.difference(c.startDate).inDays + 1;
    final paidDays = c.confirmedPayDays.length;
    final payableDays = c.payableDays.length;
    final worker = c.workerName.trim().isEmpty
        ? (c.teamLeaderName.trim().isEmpty ? '팀 계약' : '팀 계약 · 팀장 ${c.teamLeaderName}')
        : '${c.workerName}${c.techTier.isEmpty ? '' : ' · ${c.techTier}'}';
    final hasSite = c.siteId.isNotEmpty && siteById.containsKey(c.siteId);

    return Material(
      color: AppColors.navySurface,
      borderRadius: AppRadii.borderMd,
      child: InkWell(
        key: Key('employer-status-contract-${c.id}'),
        borderRadius: AppRadii.borderMd,
        onTap: () => context.push('/contract/${c.id}'),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: AppRadii.borderMd,
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: AppSpacing.xxs,
                      runSpacing: AppSpacing.hairline,
                      children: [
                        _Badge(label: payLabel, color: payColor),
                        if (c.contractRound > 1)
                          _Badge(
                            label: '${c.contractRound}차',
                            color: AppColors.info,
                          ),
                        if (locked)
                          _Badge(
                            label: '최종 확정 · 수정 잠금',
                            color: AppColors.success,
                            icon: Icons.lock_outline,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    '${_md(c.startDate)}~${_md(c.endDate)} · $days일',
                    style: textTheme.labelSmall,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                siteName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.hairline),
              Text(
                '$worker · ${c.trade}',
                style: textTheme.bodySmall,
              ),
              Text(
                '${MoneyFormat.poom(c.totalPoom)}품 · '
                '${MoneyFormat.won(c.totalAmount)} · '
                '입금 확인 $paidDays/$payableDays일',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: AppSpacing.xxs,
                runSpacing: AppSpacing.xxs,
                children: [
                  if (hasSite)
                    OutlinedButton.icon(
                      key: Key('employer-status-site-${c.id}'),
                      onPressed: () =>
                          context.push('/order/schedule/dispatch/${c.siteId}'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, AppSpacing.xl),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        foregroundColor: AppColors.textSecondary,
                      ),
                      icon: const Icon(Icons.calendar_month_outlined,
                          size: AppSpacing.iconSm),
                      label: const Text('현장'),
                    ),
                  TextButton.icon(
                    key: Key('employer-status-doc-${c.id}'),
                    onPressed: () => context.push('/contract/${c.id}'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, AppSpacing.xl),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: AppColors.gold,
                    ),
                    icon: const Icon(Icons.description_outlined,
                        size: AppSpacing.iconSm),
                    label: const Text(
                      '계약 문서',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 네 단계 탭 — 폰 폭(360dp)에서도 네 칸이 나란히 서도록 같은 너비로 나눕니다.
class _StageTabs extends StatelessWidget {
  const _StageTabs({
    required this.selected,
    required this.counts,
    required this.onSelect,
  });

  final EmployerJobStage selected;
  final Map<EmployerJobStage, int> counts;
  final ValueChanged<EmployerJobStage> onSelect;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      padding: const EdgeInsets.all(AppSpacing.hairline),
      decoration: BoxDecoration(
        color: AppColors.navyElevated,
        borderRadius: AppRadii.borderSm,
      ),
      child: Row(
        children: [
          for (final stage in EmployerJobStage.values)
            Expanded(
              child: Semantics(
                selected: stage == selected,
                button: true,
                label: '${stage.label} ${counts[stage] ?? 0}건',
                child: InkWell(
                  borderRadius: AppRadii.borderXs,
                  onTap: () => onSelect(stage),
                  child: Container(
                    key: ValueKey<String>('employer-stage-${stage.name}'),
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: stage == selected
                          ? AppColors.goldSoft
                          : Colors.transparent,
                      borderRadius: AppRadii.borderXs,
                      border: stage == selected
                          ? Border.all(
                              color: AppColors.gold,
                              width: AppSpacing.hairline,
                            )
                          : null,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            stage.label,
                            maxLines: 1,
                            softWrap: false,
                            style: textTheme.labelSmall!.copyWith(
                              color: stage == selected
                                  ? AppColors.gold
                                  : AppColors.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${counts[stage] ?? 0}',
                          style: textTheme.labelMedium!.copyWith(
                            color: stage == selected
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.hairline,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: AppRadii.borderXs,
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: AppSpacing.xs + AppSpacing.hairline, color: color),
            const SizedBox(width: AppSpacing.n3),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall!.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
