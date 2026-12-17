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
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/widgets/register_select_chip.dart';
import 'package:order_king/features/employer/job_register/presentation/widgets/urgent_job_sheet.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/ok_chip.dart';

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
                        Text(
                          site.siteName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall,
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
        Text('필요 인원', style: textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        _HeadcountRow(
          label: '기공',
          value: process.seniorHeadcount,
          onChanged: (v) => notifier.updateProcessHeadcount(
            siteId: site.id,
            processId: process.id,
            senior: v,
          ),
        ),
        _HeadcountRow(
          label: '준공',
          value: process.midHeadcount,
          onChanged: (v) => notifier.updateProcessHeadcount(
            siteId: site.id,
            processId: process.id,
            mid: v,
          ),
        ),
        _HeadcountRow(
          label: '초공',
          value: process.juniorHeadcount,
          onChanged: (v) => notifier.updateProcessHeadcount(
            siteId: site.id,
            processId: process.id,
            junior: v,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // ── 구인 차수 — 1차 → 2차 → 3차…
        Row(
          children: [
            Expanded(child: Text('구인 차수', style: textTheme.titleSmall)),
            OutlinedButton.icon(
              onPressed: () => _openExtraRound(context, ref, site, process),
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
                  onPressed: () =>
                      _openExtraRound(context, ref, site, process, round: 1),
                  child: const Text('구인공고 올리기'),
                ),
              ],
            ),
          )
        else
          for (final job in jobs)
            _RoundCard(
              job: job,
              contracts: contracts.where((c) => c.jobId == job.id).toList(),
              onOpenApplicants: () =>
                  context.push('/jobs/${job.id}/applicants'),
            ),

        const SizedBox(height: AppSpacing.md),
        Text('배치된 인력', style: textTheme.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        if (contracts.isEmpty)
          Text(
            '아직 배치된 인력이 없습니다.\n구인 탭에서 지원자를 채용하면 여기에 들어옵니다.',
            style: textTheme.bodySmall,
          )
        else
          for (final contract in contracts)
            _PlacementRow(contract: contract, poom: poom),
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

  static String _poomLabel(double value) => value.toStringAsFixed(1);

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

  Future<void> _openExtraRound(
    BuildContext context,
    WidgetRef ref,
    EmployerSiteMock site,
    SiteProcessMock process, {
    int? round,
  }) async {
    final job = await showModalBottomSheet<JobPostingMock>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _RoundPostSheet(
        site: site,
        process: process,
        round:
            round ??
            ref
                .read(jobBoardJobsProvider.notifier)
                .nextRound(site.id, process.name),
      ),
    );
    if (job == null || !context.mounted) return;
    ref.read(jobBoardJobsProvider.notifier).addJob(job);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${job.round}차 구인 공고를 올렸습니다.')));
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
                child: Text('${job.round}차 구인', style: textTheme.titleSmall),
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
            onTap: () => _openPoomSheet(context, ref),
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
                if (contract.noShow) ...[
                  const SizedBox(width: AppSpacing.xxs),
                  Expanded(
                    child: TextButton(
                      onPressed: () async {
                        final job = await UrgentJobSheet.show(context);
                        if (job == null || !context.mounted) return;
                        ref.read(jobBoardJobsProvider.notifier).addJob(job);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('30초 급구 공고를 올렸습니다.')),
                        );
                      },
                      child: const Text('급구 연결'),
                    ),
                  ),
                ],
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
    for (final entry in entries) {
      ledger.setDay(
        contract: widget.contract,
        day: poomDayFromKey(entry.key),
        value: entry.value,
        reason: _reason,
      );
    }
    final latest = ref.read(poomLedgerProvider).logs;
    Navigator.of(context).pop();
    if (latest.isEmpty) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '${latest.first.workerName} · '
          '${latest.first.day.month}/${latest.first.day.day} · '
          '${latest.first.reason.label} · '
          '${latest.first.before.toStringAsFixed(1)}→'
          '${latest.first.after.toStringAsFixed(1)}품',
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

class _HeadcountRow extends StatelessWidget {
  const _HeadcountRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          SizedBox(
            width: AppSpacing.xxl,
            child: Text(label, style: textTheme.titleSmall),
          ),
          IconButton(
            onPressed: value > 0 ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove),
          ),
          Text('$value명', style: textTheme.titleMedium),
          IconButton(
            onPressed: value < 99 ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}

/// 추가 구인 차수 공고 — 1차·2차·3차… (인원·일당·지급 방식·개별/팀)
class _RoundPostSheet extends StatefulWidget {
  const _RoundPostSheet({
    required this.site,
    required this.process,
    required this.round,
  });

  final EmployerSiteMock site;
  final SiteProcessMock process;
  final int round;

  @override
  State<_RoundPostSheet> createState() => _RoundPostSheetState();
}

class _RoundPostSheetState extends State<_RoundPostSheet> {
  late int _senior;
  late int _mid;
  late int _junior;
  late int _seniorWageManwon;
  late int _midWageManwon;
  late int _juniorWageManwon;
  String _payment = Mocks.registerPaymentOptions.first;
  bool _team = false;

  @override
  void initState() {
    super.initState();
    final p = widget.process;
    _senior = p.seniorHeadcount;
    _mid = p.midHeadcount;
    _junior = p.juniorHeadcount;
    if (_senior + _mid + _junior == 0) _senior = 1;
    _seniorWageManwon =
        ((p.seniorWageWon > 0 ? p.seniorWageWon : 250000) / 10000).round();
    _midWageManwon = ((p.midWageWon > 0 ? p.midWageWon : 200000) / 10000)
        .round();
    _juniorWageManwon =
        ((p.juniorWageWon > 0 ? p.juniorWageWon : 150000) / 10000).round();
  }

  int get _totalHeadcount => _senior + _mid + _junior;

  /// 등급별 인원·일당을 그대로 유지합니다 — 합치지 않습니다.
  List<GradeRequirement> get _gradeRequirements => [
    if (_senior > 0)
      GradeRequirement(
        skillLevel: SkillLevel.senior,
        headcount: _senior,
        dailyWageWon: _seniorWageManwon * 10000,
      ),
    if (_mid > 0)
      GradeRequirement(
        skillLevel: SkillLevel.mid,
        headcount: _mid,
        dailyWageWon: _midWageManwon * 10000,
      ),
    if (_junior > 0)
      GradeRequirement(
        skillLevel: SkillLevel.junior,
        headcount: _junior,
        dailyWageWon: _juniorWageManwon * 10000,
      ),
  ];

  SkillLevel get _representativeSkill {
    if (_senior > 0) return SkillLevel.senior;
    if (_mid > 0) return SkillLevel.mid;
    return SkillLevel.junior;
  }

  int get _maxWageWon => _gradeRequirements.fold(
    0,
    (m, r) => r.dailyWageWon > m ? r.dailyWageWon : m,
  );

  void _submit() {
    final reqs = _gradeRequirements;
    if (reqs.isEmpty) return;
    final p = widget.process;
    final now = DateTime.now();
    final breakdown = reqs
        .map(
          (r) =>
              '${r.skillLevel.label} ${r.headcount}명'
              '(${MoneyFormat.won(r.dailyWageWon)})',
        )
        .join(' / ');
    Navigator.of(context).pop(
      JobPostingMock(
        id: 'job-${now.millisecondsSinceEpoch}',
        siteId: widget.site.id,
        siteName: widget.site.siteName,
        tradeName: p.name,
        region: widget.site.address.isEmpty
            ? Mocks.regionOptions.first
            : widget.site.address,
        skillLevel: _representativeSkill,
        headcount: _totalHeadcount,
        dailyWage: _maxWageWon,
        workStartDate: p.startDate,
        workEndDate: p.endDate,
        description: '${p.name} $breakdown · ${widget.round}차 구인',
        equipmentNeeded: const [],
        employer: Mocks.employers.first,
        gradeRequirements: reqs,
        recruitAsTeam: _team,
        paymentMethods: [_payment],
        employerName: Mocks.registerEmployerPrefill.name,
        employerPhone: Mocks.registerEmployerPrefill.phone,
        round: widget.round,
      ),
    );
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
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(
              '${widget.process.name} · ${widget.round}차 구인',
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '${widget.site.siteName} · '
              '${widget.process.startDate.month}/${widget.process.startDate.day}'
              '~${widget.process.endDate.month}/${widget.process.endDate.day}',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('등급별 인원·일당 — 등급마다 따로 정산합니다', style: textTheme.labelSmall),
            const SizedBox(height: AppSpacing.xs),
            _RoundGradeRow(
              label: '기공',
              headcount: _senior,
              onHeadcount: (v) => setState(() => _senior = v),
              wageManwon: _seniorWageManwon,
              onWage: (v) => setState(() => _seniorWageManwon = v),
            ),
            _RoundGradeRow(
              label: '준공',
              headcount: _mid,
              onHeadcount: (v) => setState(() => _mid = v),
              wageManwon: _midWageManwon,
              onWage: (v) => setState(() => _midWageManwon = v),
            ),
            _RoundGradeRow(
              label: '초공',
              headcount: _junior,
              onHeadcount: (v) => setState(() => _junior = v),
              wageManwon: _juniorWageManwon,
              onWage: (v) => setState(() => _juniorWageManwon = v),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text('지급 방식', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xxs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final p in Mocks.registerPaymentOptions)
                  RegisterSelectChip(
                    label: p,
                    selected: _payment == p,
                    onSelected: (_) => setState(() => _payment = p),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              children: [
                RegisterSelectChip(
                  label: '팀으로 구함',
                  selected: _team,
                  onSelected: (v) => setState(() => _team = v),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ElevatedButton(
              onPressed: _totalHeadcount > 0 ? _submit : null,
              child: Text('${widget.round}차 구인 공고 올리기'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 구인 시트 — 등급 한 줄의 인원·일당 stepper.
class _RoundGradeRow extends StatelessWidget {
  const _RoundGradeRow({
    required this.label,
    required this.headcount,
    required this.onHeadcount,
    required this.wageManwon,
    required this.onWage,
  });

  final String label;
  final int headcount;
  final ValueChanged<int> onHeadcount;
  final int wageManwon;
  final ValueChanged<int> onWage;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.hairline),
          Row(
            children: [
              _RoundStepper(
                label: '인원',
                value: headcount,
                suffix: '명',
                min: 0,
                max: 99,
                onChanged: onHeadcount,
              ),
              const Spacer(),
              _RoundStepper(
                label: '일당',
                value: wageManwon,
                suffix: '만원',
                min: 1,
                max: 99,
                onChanged: onWage,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoundStepper extends StatelessWidget {
  const _RoundStepper({
    required this.label,
    required this.value,
    required this.suffix,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final String suffix;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: textTheme.bodySmall),
        IconButton(
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          padding: EdgeInsets.zero,
          onPressed: value > min ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_circle_outline, size: 18),
        ),
        SizedBox(
          width: 48,
          child: Text(
            '$value$suffix',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          padding: EdgeInsets.zero,
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_circle_outline, size: 18),
        ),
      ],
    );
  }
}
