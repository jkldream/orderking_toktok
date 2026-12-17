import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/applications/application/contract_change_provider.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_input_check_table.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/widgets/register_select_chip.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/ok_chip.dart';
import 'package:order_king/shared/widgets/ok_number_field.dart';

/// 인력배치 전체화면 — 상단 뒤로가기만, 공종은 이 페이지에서 탭 전환.
///
/// 스펙 2.1.3:
/// - 공종 하단에 **1차 구인(공고 중/마감) + 체결 리스트 → 2차 → 3차…**
/// - `[추가 구인 올리기]`는 상시 가능
/// - 체결된 기술자 줄을 누르면 날짜별 품수를 칩(0·0.5·1·1.5·2·2.5·3)으로 수정
///   (사유 5종, 일괄 적용). 수정은 `exception_log`에 남고 달력에 `*`로 표시됩니다.
/// - 업체 `[미출역]`/`[미출역 정정]`, `[입금 완료]`(지급 방식 5종)
class SiteDispatchPage extends ConsumerStatefulWidget {
  const SiteDispatchPage({super.key, required this.siteId});

  final String siteId;

  @override
  ConsumerState<SiteDispatchPage> createState() => _SiteDispatchPageState();
}

class _SiteDispatchPageState extends ConsumerState<SiteDispatchPage> {
  String? _selectedProcessId;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final site = ref.watch(
      employerSitesProvider.select((s) => s.siteById(widget.siteId)),
    );

    if (site == null) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: const Text('인력배치'),
        ),
        body: const Center(child: Text('현장을 찾을 수 없습니다.')),
      );
    }

    final processes = site.processes;
    final selectedId =
        _selectedProcessId ??
        (processes.isNotEmpty ? processes.first.id : null);
    SiteProcessMock? selected;
    for (final p in processes) {
      if (p.id == selectedId) {
        selected = p;
        break;
      }
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xxs,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('인력배치', style: textTheme.titleLarge),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                site.siteName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            // 현장명 옆에 **총 공사 기간 날짜와 총 일수** (검수 7)
                            Text(
                              '${DateFormat('M/d').format(site.startDate)}'
                              '~${DateFormat('M/d').format(site.endDate)}'
                              ' · 총 ${site.durationDays}일',
                              key: const Key('dispatch-total-period'),
                              style: textTheme.bodySmall!.copyWith(
                                color: AppColors.gold,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (processes.isEmpty)
              Expanded(
                child: Center(
                  child: Text(
                    '등록된 공종이 없습니다. 현장 카드에서 공종추가를 먼저 해 주세요.',
                    style: textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else ...[
              // 시뮬레이션 — **현장명 아래, 공종 목록 위** (검수 11)
              _SiteSimulationCard(site: site),
              SizedBox(
                height: AppSpacing.xxl,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  itemCount: processes.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final p = processes[index];
                    final selectedChip = p.id == selected?.id;
                    final color = AppColors.resolveProcessColor(
                      p.name,
                      p.colorOverrideArgb,
                    );
                    return FilterChip(
                      label: Text(p.name),
                      selected: selectedChip,
                      showCheckmark: false,
                      selectedColor: color.withValues(alpha: 0.35),
                      onSelected: (_) =>
                          setState(() => _selectedProcessId = p.id),
                    );
                  },
                ),
              ),
              const Divider(),
              Expanded(
                child: selected == null
                    ? const SizedBox.shrink()
                    : _ProcessDispatchPanel(site: site, process: selected),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProcessDispatchPanel extends ConsumerWidget {
  const _ProcessDispatchPanel({required this.site, required this.process});

  final EmployerSiteMock site;
  final SiteProcessMock process;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final notifier = ref.read(employerSitesProvider.notifier);
    final color = AppColors.resolveProcessColor(
      process.name,
      process.colorOverrideArgb,
    );
    // 상태(공고 목록)를 watch해야 공고가 추가되는 즉시 차수 카드가 갱신된다.
    // (notifier만 watch하면 목록이 바뀌어도 다시 그리지 않습니다)
    final allJobs = ref.watch(jobBoardJobsProvider);
    final jobs =
        allJobs
            .where((j) => j.siteId == site.id && j.tradeName == process.name)
            .toList()
          ..sort((a, b) => a.round.compareTo(b.round));
    final contracts = ref
        .watch(contractsProvider)
        .where((c) => c.siteId == site.id && c.trade == process.name)
        .toList();
    final poomState = ref.watch(poomLedgerProvider);
    final logs = poomState.logs
        .where((l) => l.siteId == site.id)
        .take(6)
        .toList();
    final poom = ref.read(poomLedgerProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(AppSpacing.xs),
            border: Border.all(color: color),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${process.name} · '
                '${process.startDate.month}/${process.startDate.day}'
                ' ~ ${process.endDate.month}/${process.endDate.day}'
                ' · ${process.days}일',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.hairline),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '인건비 ${MoneyFormat.won(process.laborCostWon)}'
                          ' · 자재비 ${MoneyFormat.won(process.materialCostWon)}',
                          style: textTheme.labelSmall!.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          '총 공사 금액 ${MoneyFormat.won(process.totalCostWon)}'
                          ' (${process.days}일 기준)',
                          style: textTheme.labelSmall!.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _openCostSheet(context, ref),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                    ),
                    child: const Text('일당·자재비'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text('필요 인원 · 일당', style: textTheme.titleSmall),
        const SizedBox(height: AppSpacing.hairline),
        Text(
          '등급별 인원 옆에서 일당을 +/− 하거나 직접 고칠 수 있습니다. '
          '저장한 일당은 그대로 구인공고에 실립니다.',
          style: textTheme.labelSmall!.copyWith(
            color: AppColors.textTertiary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _HeadcountWageRow(
          label: '기공',
          value: process.seniorHeadcount,
          wageWon: process.seniorWageWon,
          onHeadcount: (v) => notifier.updateProcessHeadcount(
            siteId: site.id,
            processId: process.id,
            senior: v,
          ),
          onWage: (v) => notifier.updateProcessCosts(
            siteId: site.id,
            processId: process.id,
            seniorWageWon: v,
          ),
        ),
        _HeadcountWageRow(
          label: '준공',
          value: process.midHeadcount,
          wageWon: process.midWageWon,
          onHeadcount: (v) => notifier.updateProcessHeadcount(
            siteId: site.id,
            processId: process.id,
            mid: v,
          ),
          onWage: (v) => notifier.updateProcessCosts(
            siteId: site.id,
            processId: process.id,
            midWageWon: v,
          ),
        ),
        _HeadcountWageRow(
          label: '초공',
          value: process.juniorHeadcount,
          wageWon: process.juniorWageWon,
          onHeadcount: (v) => notifier.updateProcessHeadcount(
            siteId: site.id,
            processId: process.id,
            junior: v,
          ),
          onWage: (v) => notifier.updateProcessCosts(
            siteId: site.id,
            processId: process.id,
            juniorWageWon: v,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // ── 구인 차수 — 1차 → 2차 → 3차…
        // 공고가 없으면 [구인공고 올리기]만, 있으면 목록 위 [추가 구인 올리기]. (검수 10)
        if (jobs.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.navyElevated,
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('아직 구인 공고가 없습니다.', style: textTheme.bodySmall),
                const SizedBox(height: AppSpacing.xs),
                ElevatedButton(
                  key: const Key('dispatch-job-post'),
                  onPressed: () => _openJobPost(context, ref, site, process),
                  child: const Text('구인공고 올리기'),
                ),
              ],
            ),
          )
        else ...[
          Row(
            children: [
              Expanded(child: Text('구인 차수', style: textTheme.titleSmall)),
              OutlinedButton.icon(
                key: const Key('dispatch-add-round'),
                onPressed: () => _openJobPost(context, ref, site, process),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('추가 구인 올리기'),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final job in jobs)
            _RoundCard(
              job: job,
              contracts: contracts.where((c) => c.jobId == job.id).toList(),
              onOpenApplicants: () =>
                  context.push('/jobs/${job.id}/applicants'),
            ),
        ],

        const SizedBox(height: AppSpacing.md),
        Text('체결 리스트', style: textTheme.titleSmall),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          '차수별로 나눠 보여 줍니다. 기술자 줄을 누르면 그 자리에서 날짜별 품수를 고칠 수 있습니다.',
          style: textTheme.labelSmall!.copyWith(
            color: AppColors.textTertiary,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        if (contracts.isEmpty)
          Text(
            '아직 배치된 인력이 없습니다.\n구인 탭에서 지원자를 채용하면 여기에 들어옵니다.',
            style: textTheme.bodySmall,
          )
        else
          ..._contractGroups(context, site, process, jobs, contracts, poom),
        const SizedBox(height: AppSpacing.md),

        // ── 업체 투입 체킹 표 (스펙 2.1.3, 확정 2026-12-18)
        // 날짜가 행, 기공/준공/초공이 열. 오늘 투입 크게, 내일 예정 미리, 아래 누적·예상.
        EmployerInputCheckTable(siteId: site.id, processId: process.id),
        const SizedBox(height: AppSpacing.md),

        // ── 계약 중간 변경 기록 (스펙 1.3 느슨한 연동)
        Text('변경 통보 기록', style: textTheme.titleSmall),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          kLooseCouplingRule,
          style: textTheme.labelSmall!.copyWith(color: AppColors.textTertiary),
        ),
        Text(
          kShrinkGrowRule,
          style: textTheme.labelSmall!.copyWith(color: AppColors.textTertiary),
        ),
        const SizedBox(height: AppSpacing.xs),
        ..._changeLogRows(context, ref, site),
        const SizedBox(height: AppSpacing.md),
        Text('품수 조정 기록', style: textTheme.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        if (logs.isEmpty)
          Text(
            '수정된 품수가 없습니다. 체결된 전 기간은 1.0품으로 자동 채워집니다.',
            style: textTheme.bodySmall,
          )
        else
          for (final log in logs)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
              child: Text(
                '${log.workerName} · '
                '${log.day.month}/${log.day.day} · '
                '${log.reason.label} · '
                '${_poomLabel(log.before)}→${_poomLabel(log.after)}',
                style: textTheme.labelSmall,
              ),
            ),
      ],
    );
  }

  /// 체결 리스트 — **1차 / 2차 추가 / 3차 추가** 식으로 나누고
  /// 차수 옆에 그 공사의 기간(시작~끝·일수)을 적습니다 (검수 13·14).
  List<Widget> _contractGroups(
    BuildContext context,
    EmployerSiteMock site,
    SiteProcessMock process,
    List<JobPostingMock> jobs,
    List<ContractMock> contracts,
    PoomLedgerNotifier poom,
  ) {
    final groups = <({String label, DateTime start, DateTime end, List<ContractMock> rows})>[];
    for (final job in jobs) {
      final rows = contracts.where((c) => c.jobId == job.id).toList();
      if (rows.isEmpty) continue;
      final label = job.round <= 1 ? '1차' : '${job.round}차 추가';
      groups.add(
        (
          label: label,
          start: job.workStartDate,
          end: job.workEndDate,
          rows: rows,
        ),
      );
    }
    // 차수와 무관한 계약(공고 없이 들어온 체결)은 마지막 줄로.
    final known = {
      for (final job in jobs)
        if (contracts.any((c) => c.jobId == job.id)) job.id,
    };
    final rest = contracts.where((c) => !known.contains(c.jobId)).toList();
    if (rest.isNotEmpty) {
      final starts = rest.map((c) => c.startDate).toList()..sort();
      final ends = rest.map((c) => c.endDate).toList()..sort();
      groups.add(
        (
          label: '기타 체결',
          start: starts.first,
          end: ends.last,
          rows: rest,
        ),
      );
    }

    final widgets = <Widget>[];
    for (final group in groups) {
      final days = DateTime(group.end.year, group.end.month, group.end.day)
              .difference(
                DateTime(group.start.year, group.start.month, group.start.day),
              )
              .inDays +
          1;
      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(0, AppSpacing.xs, 0, AppSpacing.xxs),
          child: Text(
            '${group.label} · '
            '${DateFormat('M/d').format(group.start)}~'
            '${DateFormat('M/d').format(group.end)} · $days일 · '
            '${group.rows.length}명',
            key: ValueKey('contract-group-${group.label}'),
            style: Theme.of(context).textTheme.labelMedium!.copyWith(
              color: AppColors.gold,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
      for (final contract in group.rows) {
        widgets.add(_PlacementRow(contract: contract, poom: poom));
      }
    }
    return widgets;
  }

  static String _poomLabel(double value) => value.toStringAsFixed(1);

  /// 계약 중간 변경 기록 — 스펙 1.3.
  ///
  /// 줄어드는 변경은 '통보함', 늘어나는 변경은 '수락 대기'(수락 전에는 계약 값 그대로).
  /// 수락·거절은 상대 화면(기술자 내 스케줄의 계약 변경 카드)에서 합니다.
  List<Widget> _changeLogRows(
    BuildContext context,
    WidgetRef ref,
    EmployerSiteMock site,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final changes = ref.watch(contractChangeProvider);
    final rows = changes.where((c) => c.siteId == site.id).take(6).toList();
    if (rows.isEmpty) {
      return [
        Text(
          '아직 변경이 없습니다. 품수를 고치면 상대에게 통보만 가고, '
          '계약 기간을 늘리면 상대 수락을 받습니다.',
          style: textTheme.bodySmall,
        ),
      ];
    }
    return [
      for (final change in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  '${change.scopeLabel} · '
                  '${change.kind.label} · '
                  '${change.before}→${change.after}'
                  '${change.reason.isEmpty ? '' : ' · ${change.reason}'}',
                  key: Key('change-log-${change.id}'),
                  style: textTheme.labelSmall,
                ),
              ),
              OkChip(
                label: change.status.label,
                color: switch (change.status) {
                  ContractChangeStatus.notified => AppColors.info,
                  ContractChangeStatus.pending => AppColors.warning,
                  ContractChangeStatus.accepted => AppColors.success,
                  ContractChangeStatus.declined => AppColors.error,
                },
              ),
            ],
          ),
        ),
    ];
  }

  /// [구인공고 올리기] — **공고 작성 페이지**로 넘깁니다.
  /// 현장명·공종·인원·단가·기간이 입력된 상태로 열려 추가 작성만 하면 됩니다 (검수 9).
  void _openJobPost(
    BuildContext context,
    WidgetRef ref,
    EmployerSiteMock site,
    SiteProcessMock process,
  ) {
    ref.read(jobRegistrationPrefillProvider.notifier).state = JobPrefillData(
      siteId: site.id,
      siteName: site.siteName,
      trade: process.name,
      startDate: process.startDate,
      endDate: process.endDate,
      senior: process.seniorHeadcount,
      mid: process.midHeadcount,
      junior: process.juniorHeadcount,
      seniorWageWon: process.seniorWageWon,
      midWageWon: process.midWageWon,
      juniorWageWon: process.juniorWageWon,
    );
    if (GoRouter.maybeOf(context) == null) return;
    context.push('/jobs/register');
  }

  /// 저장된 공종의 등급별 일당·자재비 수정 (스펙 2.1.1 상세 설정)
  Future<void> _openCostSheet(BuildContext context, WidgetRef ref) async {
    final result = await showModalBottomSheet<List<int>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ProcessCostSheet(process: process),
    );
    if (result == null || !context.mounted) return;
    ref
        .read(employerSitesProvider.notifier)
        .updateProcessCosts(
          siteId: site.id,
          processId: process.id,
          seniorWageWon: result[0],
          midWageWon: result[1],
          juniorWageWon: result[2],
          materialCostWon: result[3],
        );
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('일당·자재비를 저장했습니다.')));
  }

}

/// 구인 1차·2차·3차 카드 — 상태(공고 중/마감) + 체결 리스트
class _RoundCard extends StatelessWidget {
  const _RoundCard({
    required this.job,
    required this.contracts,
    required this.onOpenApplicants,
  });

  final JobPostingMock job;
  final List<ContractMock> contracts;
  final VoidCallback onOpenApplicants;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final open = job.status == JobPostStatus.open;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(
          color: open
              ? AppColors.info.withValues(alpha: 0.5)
              : AppColors.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  // 차수 옆에 그 공사의 기간·일수 (검수 14)
                  '${job.round}차 구인 · '
                  '${DateFormat('M/d').format(job.workStartDate)}'
                  '~${DateFormat('M/d').format(job.workEndDate)}'
                  ' (${job.workEndDate.difference(job.workStartDate).inDays + 1}일)',
                  style: textTheme.titleSmall,
                ),
              ),
              OkChip(
                label: job.status.label,
                color: open ? AppColors.info : AppColors.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          // 등급별 인원·일당은 합치지 않고 각각 그대로 보여 줍니다 (정산 기준).
          for (final r in job.effectiveGradeRequirements.where(
            (r) => r.headcount > 0,
          ))
            Text(
              '${r.skillLevel.label} ${r.headcount}명 · '
              '일당 ${MoneyFormat.won(r.dailyWageWon)}',
              style: textTheme.bodySmall,
            ),
          Text(
            job.paymentMethods.isEmpty ? '지급 방식 미정' : job.paymentMethods.first,
            style: textTheme.labelSmall,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Row(
            children: [
              Expanded(
                child: Text(
                  '체결 ${contracts.length}명',
                  style: textTheme.labelSmall!.copyWith(
                    color: contracts.isEmpty
                        ? AppColors.textTertiary
                        : AppColors.success,
                  ),
                ),
              ),
              TextButton(
                onPressed: onOpenApplicants,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                ),
                child: const Text('지원자 보기'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 체결된 기술자 한 줄 — 누르면 날짜별 품수 조정 시트.
class _PlacementRow extends ConsumerWidget {
  const _PlacementRow({required this.contract, required this.poom});

  final ContractMock contract;
  final PoomLedgerNotifier poom;

  /// 품수 표기 — 1.0은 '1', 1.5는 '1.5'
  static String _poomLabel(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final total = poom.totalPoom(contract);
    final wage = poom.totalWage(contract);
    final today = DateTime.now();
    final locked = contract.lockedAt(today);
    final claim = contract.unpaidClaimStateOn(today);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.navyElevated,
        borderRadius: BorderRadius.circular(AppSpacing.xs),
        border: Border.all(
          color: contract.noShow ? AppColors.error : AppColors.divider,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              if (locked) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      '정산이 최종 확정되어 잠겼습니다. 품수는 더 고칠 수 없습니다.',
                    ),
                  ),
                );
                return;
              }
              _openPoomSheet(context, ref);
            },
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${contract.workerName}'
                          '${contract.techTier.isEmpty ? '' : ' · ${contract.techTier}'}'
                          '${contract.noShow ? ' · 미출역' : ''}',
                          style: textTheme.titleSmall,
                        ),
                        Text(
                          '${DateFormat('M/d').format(contract.startDate)}'
                          ' ~ ${DateFormat('M/d').format(contract.endDate)}'
                          ' · ${total.toStringAsFixed(1)}품'
                          ' · ${MoneyFormat.won(wage)}',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (contract.paymentSent) const OkChip(label: '입금 완료 전송'),
                  if (contract.autoConfirmedAt != null)
                    const OkChip(label: '무응답 자동 확정'),
                  if (locked) const OkChip(label: '최종 확정'),
                  if (claim == UnpaidClaimState.grace)
                    OkChip(
                      label: '이의 유예 ${contract.unpaidGraceDaysLeft(today)}일',
                      color: AppColors.warning,
                    )
                  else if (claim == UnpaidClaimState.confirmed)
                    OkChip(
                      label: '미지불 ${contract.overdueDaysOn(today)}일',
                      color: AppColors.error,
                    ),
                  Icon(
                    Icons.edit_note,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
            child: Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () {
                      final next = !contract.noShow;
                      ref
                          .read(contractsProvider.notifier)
                          .setNoShow(contract.id, next);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            next
                                ? '${contract.workerName} 님을 미출역으로 기록했습니다.'
                                : '미출역을 정정했습니다.',
                          ),
                        ),
                      );
                    },
                    child: Text(contract.noShow ? '미출역 정정' : '미출역'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xxs),
                Expanded(
                  child: TextButton(
                    onPressed: contract.paymentSent
                        ? () => _showPaymentAlreadySent(context)
                        : () => _openPaymentSheet(context, ref),
                    child: Text(contract.paymentSent ? '입금 완료 표시됨' : '입금 완료'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xxs),
                Expanded(
                  child: TextButton(
                    key: Key('contract-period-${contract.id}'),
                    onPressed: () => _openPeriodSheet(context, ref),
                    child: const Text('계약 기간'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openPoomSheet(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PoomAdjustSheet(contract: contract),
    );
  }

  /// 계약 기간 변경 — **줄이면 통보, 늘리면 상대 수락** (스펙 1.3).
  Future<void> _openPeriodSheet(BuildContext context, WidgetRef ref) async {
    final newEnd = await showModalBottomSheet<DateTime>(
      context: context,
      showDragHandle: true,
      builder: (_) => _PeriodAdjustSheet(contract: contract),
    );
    if (newEnd == null || !context.mounted) return;

    final outcome = ref
        .read(contractsProvider.notifier)
        .changeEndDate(contract.id, newEnd);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(switch (outcome) {
          ContractPeriodOutcome.shortened =>
            '기간을 ${newEnd.month}/${newEnd.day}로 줄였습니다 · 통보만 갑니다(단가 자동 조정)',
          ContractPeriodOutcome.pendingAccept =>
            '기간 연장은 돈이 늘어나는 변경입니다 · 상대 수락을 기다립니다',
          ContractPeriodOutcome.unchanged => '기간이 같습니다.',
          ContractPeriodOutcome.invalidRange => '시작일보다 앞으로는 줄일 수 없습니다.',
          ContractPeriodOutcome.locked => '정산이 최종 확정되어 기간을 바꿀 수 없습니다.',
          ContractPeriodOutcome.notFound => '계약을 찾을 수 없습니다.',
        }),
      ),
    );
  }

  /// 이미 입금 완료로 표시된 계약 — 금액·방식·날짜를 보여 주고 다시 표시하지 않게 합니다.
  void _showPaymentAlreadySent(BuildContext context) {
    final at = contract.paymentSentAt;
    final when = at == null
        ? ''
        : '${at.month}/${at.day} ${at.hour.toString().padLeft(2, '0')}:'
              '${at.minute.toString().padLeft(2, '0')}';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '이미 입금 완료로 표시했습니다 · '
          '${contract.paymentSentMethod} · $when · 기술자 확인을 기다립니다',
        ),
      ),
    );
  }

  /// [입금 완료] — 금액·대상 날짜(0품 제외)·지급 방식을 보여 주고, 확인을 받아 표시합니다.
  /// (구름이 검수: 금액·날짜·중복·확인 다이얼로그·0품 제외 검증 부족)
  Future<void> _openPaymentSheet(BuildContext context, WidgetRef ref) async {
    if (contract.paymentSent) {
      _showPaymentAlreadySent(context);
      return;
    }

    final poom = ref.read(poomLedgerProvider.notifier);
    final payableDays = contract.payableDays;
    final zeroDays = contract.days.length - payableDays.length;
    if (payableDays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('0품(휴무·우천)만 있는 계약은 정산 대상이 아닙니다.'),
        ),
      );
      return;
    }
    final totalPoom = payableDays.fold<double>(
      0,
      (sum, day) => sum + poom.poomFor(contract, day),
    );
    final amount = poom.totalWage(contract);

    final method = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '입금 완료 · ${contract.workerName}',
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '정산 ${payableDays.length}일 · ${_poomLabel(totalPoom)}품 · '
                '${MoneyFormat.won(amount)}',
                key: const Key('payment-sheet-amount'),
                style: Theme.of(sheetContext).textTheme.bodySmall,
              ),
              if (zeroDays > 0)
                Text(
                  '0품(휴무·우천) $zeroDays일은 정산에서 뺐습니다.',
                  style: Theme.of(sheetContext).textTheme.labelSmall,
                ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '지급 방식을 고르고 한 번 더 확인하면 기록과 알림이 썁입니다. '
                '최종 완료는 기술자의 [입금 확인]입니다.',
                style: Theme.of(sheetContext).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final m in Mocks.registerPaymentOptions)
                    RegisterSelectChip(
                      label: m,
                      selected: m == contract.payMethod,
                      onSelected: (_) => Navigator.pop(sheetContext, m),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (method == null || !context.mounted) return;

    // 한 번 더 확인 — 금액·날짜·방식을 그대로 보여 주고 눌러야 기록합니다.
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('입금 완료로 표시할까요?'),
        content: Text(
          '${contract.workerName} · ${contract.trade}\n'
          '정산 ${payableDays.length}일 · ${_poomLabel(totalPoom)}품\n'
          '금액 ${MoneyFormat.won(amount)} · $method 지급\n\n'
          '기술자가 [입금 확인]을 누르면 정산이 완료됩니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            key: const Key('payment-confirm-send'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('입금 완료로 표시'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;

    final outcome = ref
        .read(contractsProvider.notifier)
        .markPaymentSent(contract.id, method);
    if (outcome != PaymentMarkOutcome.sent) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(switch (outcome) {
            PaymentMarkOutcome.alreadySent =>
              '이미 입금 완료로 표시했습니다 · 기술자 확인을 기다립니다',
            PaymentMarkOutcome.noPayableDays =>
              '0품(휴무·우천)만 있는 계약은 정산 대상이 아닙니다.',
            _ => '계약을 찾을 수 없습니다.',
          }),
        ),
      );
      return;
    }
    ref
        .read(notificationCenterProvider.notifier)
        .emit(
          kind: AlertKind.paymentConfirm,
          title: '${contract.workerName} 님 입금 완료',
          body:
              '${contract.trade} · $method 지급 · ${MoneyFormat.won(amount)}'
              ' · 확인을 기다립니다',
          targetRoute: 'schedule',
          actionLabel: '확인',
          // 받는 쪽은 기술자 — 업체 알림함에는 쌓지 않습니다.
          audience: AlertAudience.worker,
        );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('입금 완료로 표시했습니다 · 기술자 확인을 기다립니다')),
    );
  }
}

/// 날짜별 품수 조정 — 칩 7개 + 사유 5종 + 일괄 적용 (스펙 1.4)
class _PoomAdjustSheet extends ConsumerStatefulWidget {
  const _PoomAdjustSheet({required this.contract});

  final ContractMock contract;

  @override
  ConsumerState<_PoomAdjustSheet> createState() => _PoomAdjustSheetState();
}

class _PoomAdjustSheetState extends ConsumerState<_PoomAdjustSheet> {
  late DateTime _selectedDay = widget.contract.startDate;
  bool _allDays = false;
  PoomReason _reason = PoomReason.other;

  /// [저장]을 누르기 전까지의 편집값 — 날짜 key → 품수.
  ///
  /// 칩을 누르는 동안에는 이 초안만 바뀌고 장부(poomLedgerProvider)는 그대로입니다.
  /// [저장]에서만 장부에 반영하고, [취소]하면 아무것도 바뀌지 않습니다.
  final Map<int, double> _pending = {};

  List<DateTime> get _days {
    final days = <DateTime>[];
    final c = widget.contract;
    final start = DateTime(
      c.startDate.year,
      c.startDate.month,
      c.startDate.day,
    );
    final end = DateTime(c.endDate.year, c.endDate.month, c.endDate.day);
    for (var d = start; !d.isAfter(end); d = d.add(const Duration(days: 1))) {
      days.add(d);
    }
    return days;
  }

  /// 저장된 장부 값 위에 저장 전 초안을 얹은 값.
  double _valueFor(PoomLedgerNotifier ledger, DateTime day) =>
      _pending[poomDayKey(day)] ?? ledger.poomFor(widget.contract, day);

  double _previewTotalPoom(PoomLedgerNotifier ledger) =>
      _days.fold<double>(0, (sum, d) => sum + _valueFor(ledger, d));

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // 상태를 watch해야 장부가 바뀐 뒤 선택 표시와 미리보기가 다시 그려진다.
    ref.watch(poomLedgerProvider);
    final ledger = ref.read(poomLedgerProvider.notifier);
    final current = _allDays
        ? _commonAllDaysPoom(ledger)
        : _valueFor(ledger, _selectedDay);
    final previewPoom = _previewTotalPoom(ledger);
    final previewWage = (previewPoom * widget.contract.dailyWage).round();

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          MediaQuery.of(context).viewInsets.bottom + AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '품수 조정 · ${widget.contract.workerName}',
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '기술자는 조회만 하고, 업체·팀장만 고칩니다. '
              '0.5품 단위 · 야간 연장 포함 최대 3.0품.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                ChoiceChip(
                  label: const Text('날짜 선택'),
                  selected: !_allDays,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _allDays = false),
                ),
                const SizedBox(width: AppSpacing.xs),
                ChoiceChip(
                  label: const Text('전 기간 일괄'),
                  selected: _allDays,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _allDays = true),
                ),
              ],
            ),
            if (!_allDays) ...[
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _days.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.xxs),
                  itemBuilder: (context, index) {
                    final day = _days[index];
                    final key = poomDayKey(day);
                    final changed =
                        ledger.changedDaysOf(widget.contract.id).contains(key) ||
                        _pending.containsKey(key);
                    final selected = day == _selectedDay;
                    return ChoiceChip(
                      label: Text(
                        '${day.month}/${day.day}'
                        '${changed ? ' *' : ''}',
                      ),
                      selected: selected,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _selectedDay = day),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Text(
              _allDays
                  ? (current == null
                        ? '전 기간에 적용할 품수를 고르세요'
                        : '전 기간 품수: ${current.toStringAsFixed(1)}품')
                  : '${_selectedDay.month}/${_selectedDay.day} 품수: '
                        '${current!.toStringAsFixed(1)}품',
              style: textTheme.labelMedium,
            ),
            const SizedBox(height: AppSpacing.hairline),
            Text(
              '합계 ${previewPoom.toStringAsFixed(1)}품'
              ' · '
              '${MoneyFormat.won(previewWage)}'
              '${_pending.isEmpty ? '' : ' · 저장 전'}',
              style: textTheme.labelSmall!.copyWith(
                color: _pending.isEmpty
                    ? AppColors.textSecondary
                    : AppColors.gold,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Wrap(
              spacing: AppSpacing.xxs,
              runSpacing: AppSpacing.xxs,
              children: [
                for (final value in kPoomChips)
                  ChoiceChip(
                    label: Text(value.toStringAsFixed(value % 1 == 0 ? 0 : 1)),
                    selected: current == value,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => _pick(value),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('사유', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xxs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              children: [
                for (final reason in PoomReason.values)
                  ChoiceChip(
                    label: Text(reason.label),
                    selected: _reason == reason,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _reason = reason),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '우천 0품은 휴무로 정산에서 빠지고, 공종 마감일은 밀리지 않습니다.',
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            if (_pending.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '저장을 누르면 ${_pending.length}일의 품수가 반영됩니다.',
                style: textTheme.labelSmall!.copyWith(color: AppColors.gold),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('poom-sheet-cancel'),
                    onPressed: _cancel,
                    child: const Text('취소'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: ElevatedButton(
                    key: const Key('poom-sheet-save'),
                    onPressed: _save,
                    child: const Text('저장'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 전 기간 품수가 모두 같으면 그 값, 다르면 null(혼합).
  double? _commonAllDaysPoom(PoomLedgerNotifier ledger) {
    final days = _days;
    if (days.isEmpty) return null;
    final first = _valueFor(ledger, days.first);
    for (final day in days.skip(1)) {
      if (_valueFor(ledger, day) != first) return null;
    }
    return first;
  }

  /// 칩 선택 — 장부가 아니라 초안만 바꿉니다(저장 전 미리보기).
  void _pick(double value) {
    final ledger = ref.read(poomLedgerProvider.notifier);
    setState(() {
      if (_allDays) {
        for (final day in _days) {
          final key = poomDayKey(day);
          if (ledger.poomFor(widget.contract, day) == value) {
            _pending.remove(key);
          } else {
            _pending[key] = value;
          }
        }
      } else {
        final key = poomDayKey(_selectedDay);
        if (ledger.poomFor(widget.contract, _selectedDay) == value) {
          _pending.remove(key);
        } else {
          _pending[key] = value;
        }
      }
    });
  }

  /// [취소] — 초안을 버리고 닫습니다. 장부는 바뀌지 않습니다.
  void _cancel() {
    Navigator.of(context).pop();
  }

  /// [저장] — 초안을 장부(exception_log)에 반영하고 닫습니다.
  void _save() {
    final messenger = ScaffoldMessenger.of(context);
    final ledger = ref.read(poomLedgerProvider.notifier);
    if (_pending.isEmpty) {
      Navigator.of(context).pop();
      messenger.showSnackBar(const SnackBar(content: Text('바뀐 품수가 없습니다.')));
      return;
    }
    final entries = _pending.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    var applied = 0;
    for (final entry in entries) {
      final ok = ledger.setDay(
        contract: widget.contract,
        day: poomDayFromKey(entry.key),
        value: entry.value,
        reason: _reason,
      );
      if (ok) applied++;
    }
    final latest = ref.read(poomLedgerProvider).logs;
    Navigator.of(context).pop();
    if (applied == 0) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('정산이 최종 확정되어 잠겼습니다. 품수는 더 고칠 수 없습니다.'),
        ),
      );
      return;
    }
    if (latest.isEmpty) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '${latest.first.workerName} · '
          '${latest.first.day.month}/${latest.first.day.day} · '
          '${latest.first.reason.label} · '
          '${latest.first.before.toStringAsFixed(1)}→'
          '${latest.first.after.toStringAsFixed(1)}품 · 상대에게 통보했습니다',
        ),
      ),
    );
  }
}

/// 계약 기간 조정 시트 — 스펙 1.3.
///
/// 종료일을 하루씩 옮겨 고르고, **늘리는지 줄이는지에 따라** 적용 방식이 달라집니다.
/// 줄이면 바로 반영하고 통보만, 늘리면 상대 수락을 기다립니다.
class _PeriodAdjustSheet extends StatefulWidget {
  const _PeriodAdjustSheet({required this.contract});

  final ContractMock contract;

  @override
  State<_PeriodAdjustSheet> createState() => _PeriodAdjustSheetState();
}

class _PeriodAdjustSheetState extends State<_PeriodAdjustSheet> {
  late DateTime _end = DateTime(
    widget.contract.endDate.year,
    widget.contract.endDate.month,
    widget.contract.endDate.day,
  );

  DateTime get _origin => DateTime(
    widget.contract.endDate.year,
    widget.contract.endDate.month,
    widget.contract.endDate.day,
  );

  int get _delta => _end.difference(_origin).inDays;

  String _label(DateTime d) => '${d.month}/${d.day}';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final kind = periodChangeKind(_origin, _end);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '계약 기간 · ${widget.contract.workerName}',
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '지금 종료일 ${_label(_origin)}',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                IconButton(
                  key: const Key('period-minus'),
                  onPressed: () => setState(
                    () => _end = _end.subtract(const Duration(days: 1)),
                  ),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Expanded(
                  child: Text(
                    _label(_end),
                    key: const Key('period-target'),
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall!.copyWith(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('period-plus'),
                  onPressed: () => setState(
                    () => _end = _end.add(const Duration(days: 1)),
                  ),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              _delta == 0
                  ? '바뀌는 기간이 없습니다.'
                  : '${_delta > 0 ? '+' : ''}$_delta일 · ${kind.label} · '
                      '${kind.effect.label}',
              key: const Key('period-rule'),
              style: textTheme.bodySmall!.copyWith(
                color: _delta == 0
                    ? AppColors.textSecondary
                    : (_delta > 0 ? AppColors.warning : AppColors.info),
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              _delta > 0
                  ? '기간 연장은 돈이 늘어나는 변경이라 상대 수락이 있어야 반영됩니다.\n'
                        '지금은 계약 값이 바뀌지 않고, 상대 화면에 수락 요청이 뜹니다.'
                  : '기간 단축은 통보만 갑니다. 단가는 자동으로 조정됩니다.\n'
                        '상대 달력에도 바로 반영됩니다.',
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ElevatedButton(
              key: const Key('period-apply'),
              onPressed: _delta == 0 ? null : () => Navigator.of(context).pop(_end),
              child: Text(_delta > 0 ? '상대에게 수락 요청' : '통보하고 적용'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProcessCostSheet extends StatefulWidget {
  const _ProcessCostSheet({required this.process});

  final SiteProcessMock process;

  @override
  State<_ProcessCostSheet> createState() => _ProcessCostSheetState();
}

class _ProcessCostSheetState extends State<_ProcessCostSheet> {
  late final _senior = TextEditingController(
    text: '${(widget.process.seniorWageWon / 10000).round()}',
  );
  late final _mid = TextEditingController(
    text: '${(widget.process.midWageWon / 10000).round()}',
  );
  late final _junior = TextEditingController(
    text: '${(widget.process.juniorWageWon / 10000).round()}',
  );
  late final _material = TextEditingController(
    text: '${(widget.process.materialCostWon / 10000).round()}',
  );

  final Map<String, String?> _errors = {};

  @override
  void dispose() {
    _senior.dispose();
    _mid.dispose();
    _junior.dispose();
    _material.dispose();
    super.dispose();
  }

  /// 만원 입력값 검증 — 오류 문구를 돌려줍니다(정상이면 null).
  String? _validateWage(TextEditingController c) {
    final text = c.text.trim();
    if (text.isEmpty) return '일당을 입력해 주세요.';
    final value = int.tryParse(text);
    if (value == null) return '숫자만 입력해 주세요.';
    if (value < SiteInputLimits.minDailyWageManwon) {
      return '일당은 1만원 이상이어야 합니다.';
    }
    if (value > SiteInputLimits.maxDailyWageManwon) {
      return '일당은 최대 1,000만원까지 입력할 수 있습니다.';
    }
    return null;
  }

  String? _validateMaterial(TextEditingController c) {
    final text = c.text.trim();
    if (text.isEmpty) return null; // 빈칸은 0원
    final value = int.tryParse(text);
    if (value == null) return '숫자만 입력해 주세요.';
    if (value < 0) return '0원 이상이어야 합니다.';
    if (value > SiteInputLimits.maxMaterialCostManwon) {
      return '자재비는 최대 10억원(100,000만원)까지 입력할 수 있습니다.';
    }
    return null;
  }

  void _submit() {
    final next = <String, String?>{
      'senior': _validateWage(_senior),
      'mid': _validateWage(_mid),
      'junior': _validateWage(_junior),
      'material': _validateMaterial(_material),
    };
    setState(() {
      _errors
        ..clear()
        ..addAll(next);
    });
    if (next.values.any((e) => e != null)) return;
    int won(TextEditingController c, {bool zeroWhenEmpty = false}) {
      final v = int.tryParse(c.text.trim());
      if (v == null) return zeroWhenEmpty ? 0 : widget.process.seniorWageWon;
      return v * 10000;
    }

    Navigator.pop(context, [
      won(_senior),
      won(_mid),
      won(_junior),
      won(_material, zeroWhenEmpty: true),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          MediaQuery.of(context).viewInsets.bottom + AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${widget.process.name} · 일당·자재비',
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '예상 일당은 만원 단위입니다. 여기 숫자로 인건비·총 공사 금액이 다시 계산됩니다.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            _CostField(
              label: '기공 일당',
              controller: _senior,
              errorText: _errors['senior'],
              onChanged: () => _clearError('senior'),
            ),
            _CostField(
              label: '준공 일당',
              controller: _mid,
              errorText: _errors['mid'],
              onChanged: () => _clearError('mid'),
            ),
            _CostField(
              label: '초공 일당',
              controller: _junior,
              errorText: _errors['junior'],
              onChanged: () => _clearError('junior'),
            ),
            _CostField(
              label: '자재비',
              controller: _material,
              errorText: _errors['material'],
              onChanged: () => _clearError('material'),
            ),
            const SizedBox(height: AppSpacing.md),
            ElevatedButton(
              key: const Key('process-cost-save'),
              onPressed: _submit,
              child: const Text('저장'),
            ),
          ],
        ),
      ),
    );
  }

  void _clearError(String key) {
    if (!_errors.containsKey(key) || _errors[key] == null) return;
    setState(() => _errors[key] = null);
  }
}

class _CostField extends StatelessWidget {
  const _CostField({
    required this.label,
    required this.controller,
    this.errorText,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final String? errorText;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        textAlign: TextAlign.end,
        onChanged: (_) => onChanged?.call(),
        decoration: InputDecoration(
          isDense: true,
          labelText: label,
          suffixText: '만원',
          errorText: errorText,
          errorMaxLines: 2,
        ),
      ),
    );
  }
}

class _HeadcountWageRow extends StatelessWidget {
  const _HeadcountWageRow({
    required this.label,
    required this.value,
    required this.wageWon,
    required this.onHeadcount,
    required this.onWage,
  });

  final String label;
  final int value;

  /// 그 등급의 하루 일당 (원) — 인력배치에서 고친 값이 그대로 저장됩니다.
  final int wageWon;
  final ValueChanged<int> onHeadcount;
  final ValueChanged<int> onWage;

  static const _stepManwon = 5; // 일당 +/− 는 5만원 단위

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final manwon = (wageWon / 10000).round();

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          SizedBox(
            width: AppSpacing.xxl,
            child: Text(label, style: textTheme.titleSmall),
          ),
          IconButton(
            onPressed: value > 0 ? () => onHeadcount(value - 1) : null,
            icon: const Icon(Icons.remove),
            visualDensity: VisualDensity.compact,
          ),
          Text('${value}명', style: textTheme.titleMedium),
          IconButton(
            onPressed: value < 99 ? () => onHeadcount(value + 1) : null,
            icon: const Icon(Icons.add),
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(width: AppSpacing.xxs),
          // 일당 +/− (5만원) — 누르면 바로 저장되어 구인공고에 실립니다.
          IconButton(
            key: ValueKey('wage-minus-$label'),
            tooltip: '일당 ${_stepManwon}만원 내리기',
            onPressed: manwon > SiteInputLimits.minDailyWageManwon
                ? () => onWage(((manwon - _stepManwon)
                          .clamp(
                            SiteInputLimits.minDailyWageManwon,
                            SiteInputLimits.maxDailyWageManwon,
                          )) *
                      10000)
                : null,
            icon: const Icon(Icons.remove_circle_outline, size: 20),
            visualDensity: VisualDensity.compact,
          ),
          SizedBox(
            width: 74,
            child: OkNumberField(
              key: ValueKey('dispatch-wage-$label'),
              initial: manwon,
              suffix: '만원',
              min: SiteInputLimits.minDailyWageManwon,
              max: SiteInputLimits.maxDailyWageManwon,
              emptyMessage: '일당을 입력해 주세요.',
              rangeMessage: '일당은 1만원 ~ 1,000만원까지 입력할 수 있습니다.',
              onChanged: (v) => onWage(v * 10000),
            ),
          ),
          IconButton(
            key: ValueKey('wage-plus-$label'),
            tooltip: '일당 ${_stepManwon}만원 올리기',
            onPressed: manwon < SiteInputLimits.maxDailyWageManwon
                ? () => onWage(((manwon + _stepManwon)
                          .clamp(
                            SiteInputLimits.minDailyWageManwon,
                            SiteInputLimits.maxDailyWageManwon,
                          )) *
                      10000)
                : null,
            icon: const Icon(Icons.add_circle_outline, size: 20),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

/// 현장 시뮬레이션 — 현장명 아래·공종 목록 위에 놓는 총 공사 금액 카드 (검수 11).
class _SiteSimulationCard extends StatelessWidget {
  const _SiteSimulationCard({required this.site});

  final EmployerSiteMock site;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final labor = site.plannedLaborWon;
    final material = site.plannedMaterialWon;
    final total = labor + material;
    final poom = site.plannedPoomTotal;

    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navyElevated,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('시뮬레이션', style: textTheme.titleSmall),
              ),
              Text(
                '공종 ${site.processes.length}개 · 계획 $poom품',
                style: textTheme.labelSmall!.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '계획 인건비 ${MoneyFormat.won(labor)} · 계획 자재비 ${MoneyFormat.won(material)}',
            style: textTheme.labelSmall!.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.hairline),
          Text(
            '총 공사 금액 ${MoneyFormat.won(total)}',
            key: const Key('dispatch-simulation-total'),
            style: textTheme.titleMedium!.copyWith(color: AppColors.gold),
          ),
        ],
      ),
    );
  }
}
