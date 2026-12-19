import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/core/utils/tel_launcher.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/applications/application/offer_rules.dart';
import 'package:order_king/features/common/applications/presentation/widgets/application_confirm_sheet.dart';
import 'package:order_king/features/common/applications/presentation/widgets/application_status_chip.dart';
import 'package:order_king/features/common/contacts/application/directory_providers.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/employer/job_manage/application/network_offer_queue.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/ok_chip.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';
import 'package:order_king/features/employer/job_manage/presentation/widgets/team_contract_exposure_card.dart';

/// 업체 — **지원자 관리** (스펙 2.2·1.2·1.8).
///
/// - 맨 위 **인맥 제안 구역** — A/B 등급 표시와 함께. 아직 응답 없는 순번은
///   목록 밖 '대기'로 두고 `[다음 순번에게]`로 넘깁니다.
/// - 그 아래 일반 지원자. 인맥 장부 C(제외) 기술자가 다시 지원하면 **빨간 경고**.
/// - 여러 명 선택 → 1.5배수(올림) 다중 제안 + **등급별 잔여 정원** 체크.
/// - 보낸 제의는 `[제의 회수]`로 되돌릴 수 있습니다.
/// - `[인맥에게 제안]` — 등급별 자리 확인 → 복수 체크 후 순번 1·2·3 수동 지정
///   → `[1순번에게 보내기]`.
class ApplicantManagementPage extends ConsumerStatefulWidget {
  const ApplicantManagementPage({super.key, required this.jobId});

  final String jobId;

  static String _md(DateTime d) => '${d.month}/${d.day}';

  static String _two(int v) => v.toString().padLeft(2, '0');

  static String _appliedAt(DateTime d) =>
      '${_md(d)} ${_two(d.hour)}:${_two(d.minute)}';

  /// 인맥 등급 코드(A/B/C) → 화면 표기(한글만, 스펙 2.3 검수 32)
  static String gradeLabelOf(String code) => switch (code) {
    'A' => '최우선',
    'B' => '예비',
    _ => '제외',
  };

  @override
  ConsumerState<ApplicantManagementPage> createState() =>
      _ApplicantManagementPageState();
}

class _ApplicantManagementPageState
    extends ConsumerState<ApplicantManagementPage> {
  bool _selecting = false;
  final Set<String> _selected = <String>{};

  /// 전화 버튼 — `tel:` 로 다이얼을 열고, 열 수 없는 환경(웹·테스트 등)에서는
  /// 전화번호가 담긴 안내 다이얼로그를 띄웁니다. ([TelLauncher] 한 곳에서 처리)
  Future<void> _dial(String phone, {String? name}) =>
      TelLauncher.call(context, phone, name: name);

  Future<void> _hire(JobApplication application) async {
    final notifier = ref.read(applicationsProvider.notifier);
    final job = _jobOf();
    var allowGradeMismatch = false;
    if (job != null &&
        notifier.isHireGradeMismatch(job, application.techTier)) {
      // 2026-12-19 조민2 검수 8 (팀장 확정) — 공고 모집 등급과 다른 등급 지원자는
      // 바로 확정하지 않고 확인 경고를 띄운 뒤, 확인하면 채용합니다.
      // (문구는 팀장 확정 용어인 `모집 등급`으로 통일 — 재검수 P3)
      final desired = job.recruitedGradeLevels
          .map((l) => l.label)
          .toSet()
          .join('·');
      final desiredLabel = desired.isEmpty ? job.skillLevel.label : desired;
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('등급이 다른 지원자입니다'),
          content: Text(
            '모집 등급($desiredLabel)과 다른 등급(${application.techTier}) '
            '지원자입니다. 그래도 채용할까요?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('취소'),
            ),
            TextButton(
              key: const Key('grade-mismatch-hire-confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('채용'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      allowGradeMismatch = true;
    }
    final outcome = ref
        .read(applicationsProvider.notifier)
        .hire(application.id, allowGradeMismatch: allowGradeMismatch);
    if (!mounted) return;
    final message = switch (outcome) {
      HireOutcome.hired => '채용했습니다 · 스케줄에 이 워커를 배치했습니다',
      HireOutcome.full => '정원이 이미 찼습니다',
      HireOutcome.gradeFull => '${application.techTier} 자리가 이미 찼습니다',
      HireOutcome.gradeNotRecruited =>
        '이 공고는 ${application.techTier} 등급을 모집하지 않습니다 · 채용하지 못했습니다',
      HireOutcome.offerPending => '수락 대기 중인 제안입니다 · 워커가 수락해야 확정됩니다',
      HireOutcome.jobClosed => '모집 마감된 공고입니다 · 채용할 수 없습니다',
      HireOutcome.notHireable => '이미 거절·만료된 지원입니다',
      HireOutcome.jobMissing => '공고를 찾을 수 없습니다',
    };
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _reject(JobApplication application) async {
    final ok = await showApplicationConfirmSheet(
      context,
      title: '지원 거절',
      message:
          '${application.workerName} 님의 지원을 거절할까요?\n'
          '지원자에게 거절 알림이 남습니다.',
      confirmLabel: '거절',
      confirmColor: AppColors.error,
    );
    if (!ok || !mounted) return;

    ref.read(applicationsProvider.notifier).reject(application.id);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('지원을 거절했습니다.')));
  }

  void _withdrawOffer(JobApplication application) {
    final ok = ref
        .read(applicationsProvider.notifier)
        .withdrawOffer(application.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? '제의를 회수했습니다.' : '회수할 제의가 없습니다.')),
    );
  }

  Future<void> _sendOffers(List<JobApplication> targets) async {
    if (targets.isEmpty) return;
    final names = targets.map((a) => a.workerName).join('·');
    final job = _jobOf();
    final grades = <String>{for (final t in targets) t.techTier};
    final overGrade = job == null
        ? null
        : grades
              .map((g) {
                final left = ref
                    .read(applicationsProvider.notifier)
                    .seatsLeftForGrade(job, g);
                final count = targets.where((t) => t.techTier == g).length;
                return count > left ? '$g 자리 $left명인데 $count명' : null;
              })
              .whereType<String>()
              .firstOrNull;

    final base = targets.length == 1
        ? '$names 님에게 체결 제안을 보냅니다.\n'
              '자리가 남아 있는 동안 먼저 수락한 사람부터 확정됩니다.'
        : '$names ${targets.length}명에게 체결 제안을 보냅니다.\n'
              '자리가 남아 있는 동안 먼저 수락한 사람부터 확정됩니다.';
    final message = overGrade == null
        ? base
        : '$base\n\n$overGrade 에게 제안합니다 · 등급별 자리를 넘기면 먼저 수락한 사람만 확정됩니다.';

    final ok = await showApplicationConfirmSheet(
      context,
      title: '체결 제안',
      message: message,
      confirmLabel: '제안 보내기',
    );
    if (!ok || !mounted) return;

    final sent = ref
        .read(applicationsProvider.notifier)
        .sendOffers(widget.jobId, targets.map((a) => a.id));
    if (!mounted) return;

    setState(() {
      _selecting = false;
      _selected.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent.isEmpty
              ? '제안을 보낼 수 있는 지원이 없습니다'
              : '${sent.length}명에게 체결 제안을 보냈습니다 · 먼저 수락한 사람이 확정됩니다',
        ),
      ),
    );
  }

  JobPostingMock? _jobOf() {
    for (final candidate in ref.read(jobBoardJobsProvider)) {
      if (candidate.id == widget.jobId) return candidate;
    }
    return null;
  }

  /// 인맥 순차 제의 — 고른 순서대로 대기 줄에 넣고 1순번에게만 보냅니다.
  Future<void> _openNetworkProposal() async {
    final job = _jobOf();
    if (job == null) return;
    final result = await showModalBottomSheet<List<NetworkQueueEntry>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _NetworkProposalSheet(job: job),
    );
    if (result == null || result.isEmpty || !mounted) return;
    _sendNetworkEntry(job, result.first, rest: result.skip(1).toList());
  }

  void _sendNetworkEntry(
    JobPostingMock job,
    NetworkQueueEntry entry, {
    List<NetworkQueueEntry> rest = const [],
  }) {
    final created = ref
        .read(applicationsProvider.notifier)
        .offerToNetwork(
          job: job,
          workerName: entry.workerName,
          trade: job.tradeName,
          techTier: entry.techTier,
          phone: entry.phone,
          gradeCode: entry.gradeCode,
        );
    if (created == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('제안할 수 없습니다 · 자리나 상태를 확인해 주세요')),
      );
      return;
    }
    final queue = ref.read(networkOfferQueueProvider.notifier);
    // 1순번까지 포함해 줄을 세운 뒤, 방금 보낸 1순번만 줄에서 뺍니다.
    queue.enqueue(job.id, [entry, ...rest]);
    queue.removeFirst(job.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${entry.workerName} 님(${ApplicantManagementPage.gradeLabelOf(entry.gradeCode)})에게 인맥 제안을 보냈습니다.',
        ),
      ),
    );
  }

  void _sendNextInQueue(JobPostingMock job) {
    final queue = ref.read(networkOfferQueueProvider.notifier);
    final entry = queue.firstFor(job.id);
    if (entry == null) return;
    final created = ref
        .read(applicationsProvider.notifier)
        .offerToNetwork(
          job: job,
          workerName: entry.workerName,
          trade: job.tradeName,
          techTier: entry.techTier,
          phone: entry.phone,
          gradeCode: entry.gradeCode,
        );
    if (created == null) return;
    queue.removeFirst(job.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${entry.workerName} 님(다음 순번)에게 제안했습니다.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final job = _jobOf();

    final applications =
        ref
            .watch(applicationsProvider)
            .where((a) => a.jobId == widget.jobId)
            .toList()
          ..sort((a, b) => b.appliedAt.compareTo(a.appliedAt));
    // 지원자 수는 한 곳에서 계산합니다 — 카드·현장 카드와 같은 숫자 (검수 2).
    final counts = JobApplicantCounts.of(widget.jobId, applications);
    final hired = counts.hired;
    final seatsLeft = job == null
        ? 0
        : (job.headcount - hired) < 0
        ? 0
        : job.headcount - hired;
    // 업체가 모집을 마감한 공고·정원이 차 자동 마감된 공고·근무일이 지나 자동 마감된
    // 공고 — 마감 표시를 분명히 하고 남은 지원자 액션을 막습니다
    // (2026-12-19 조민2 검수 3 · 팀장 확정: 정원 충족 자동 마감 통일).
    // 마감·정원 충족 시 미확정 지원은 `만료 · 모집 마감`으로 정리됩니다.
    final jobClosed =
        job != null &&
        (job.status == JobPostStatus.closed ||
            job.status == JobPostStatus.filled ||
            job.isPastOn(DateTime.now()));

    final networkApplications =
        applications.where((a) => a.fromNetwork).toList()
          ..sort((a, b) => (a.offerOrder ?? 99).compareTo(b.offerOrder ?? 99));
    final generalApplications = applications
        .where((a) => !a.fromNetwork)
        .toList();

    final queue = job == null
        ? const <NetworkQueueEntry>[]
        : ref.watch(networkOfferQueueProvider)[job.id] ?? const [];

    final openApplications = applications
        .where((a) => a.status.isOpen)
        .toList();
    final selectableIds = applications
        .where((a) => a.status == ApplicationStatus.applied)
        .map((a) => a.id)
        .toSet();
    _selected.removeWhere((id) => !selectableIds.contains(id));

    final selectedRows = applications
        .where((a) => _selected.contains(a.id))
        .toList();
    final warning = job == null
        ? null
        : offerVolumeWarning(
            headcount: job.headcount,
            selected: _selected.length,
          );

    return Scaffold(
      backgroundColor: AppColors.darkNavy,
      appBar: AppBar(
        backgroundColor: AppColors.navySurface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: '뒤로',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('지원자 관리'),
      ),
      body: job == null
          ? const Center(child: Text('공고를 찾을 수 없습니다.'))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(job.siteName, style: textTheme.titleMedium),
                      if (jobClosed) ...[
                        const SizedBox(height: AppSpacing.xxs),
                        Container(
                          key: const Key('applicant-job-closed-badge'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: AppSpacing.xxs,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.14),
                            borderRadius: AppRadii.borderSm,
                            border: Border.all(color: AppColors.warning),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.lock_outline_rounded,
                                size: 16,
                                color: AppColors.warning,
                              ),
                              const SizedBox(width: AppSpacing.xxs),
                              Expanded(
                                child: Text(
                                  '모집 마감 · 마감된 공고는 제안·채용·거절을 할 수 없습니다',
                                  style: textTheme.labelSmall!.copyWith(
                                    color: AppColors.warning,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.hairline),
                      Text(
                        '${job.tradeName} · ${job.recruitGradeLabel} · '
                        '일당 ${MoneyFormat.won(job.dailyWage)}',
                        style: textTheme.bodySmall,
                      ),
                      Text(
                        '기간 ${ApplicantManagementPage._md(job.workStartDate)}'
                        ' ~ ${ApplicantManagementPage._md(job.workEndDate)}'
                        ' · 모집 ${job.headcount}명',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Row(
                        children: [
                          Text(
                            '모집 등급',
                            key: const Key('applicant-desired-mix-label'),
                            style: textTheme.labelSmall!.copyWith(
                              color: AppColors.gold,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          // 등급별 자리 — 초공/준공/기공을 따로 셉니다 (스펙 1.2)
                          // 복수 등급 공개 모집은 등급별 정원이 없어 총 인원 하나로 셉니다.
                          // 마감·정원 충족 공고에서는 `기공 0/1`처럼 남은 자리 수가 남아
                          // 마감 안 된 것처럼 보이지 않도록 모집 마감 한 줄로 바꿉니다
                          // (2026-12-19 조민2 검수 6).
                          Expanded(
                            child: Wrap(
                              spacing: AppSpacing.xxs,
                              runSpacing: AppSpacing.xxs,
                              children: jobClosed
                                  ? [
                                      OkChip(
                                        key: const Key(
                                          'applicant-closed-grade-chip',
                                        ),
                                        // `모집 마감 · 기공 1명` 은 확정된 워커 등급처럼
                                        // 읽혀 모집 기준임이 드러나게 `모집:`을 붙입니다
                                        // (2026-12-19 재검수 6).
                                        label:
                                            '모집 마감 · 모집: '
                                            '${job.recruitGradeLabel} '
                                            '${job.headcount}명',
                                        color: AppColors.textSecondary,
                                      ),
                                    ]
                                  : job.isOpenGradePool
                                  ? [
                                      OkChip(
                                        key: const Key(
                                          'applicant-pool-grade-chip',
                                        ),
                                        label:
                                            '${job.recruitGradeLabel} '
                                            '${ref.read(applicationsProvider.notifier).hiredCountForJob(job.id)}'
                                            '/${job.headcount}',
                                        color: AppColors.info,
                                      ),
                                    ]
                                  : [
                                      for (final req
                                          in job.effectiveGradeRequirements)
                                        if (req.headcount > 0)
                                          OkChip(
                                            label:
                                                '${req.skillLevel.label} '
                                                '${ref.read(applicationsProvider.notifier).hiredCountForJobByGrade(job.id, req.skillLevel.label)}'
                                                '/${req.headcount}',
                                            color: AppColors.info,
                                          ),
                                    ],
                            ),
                          ),
                        ],
                      ),
                      if (job.recruitAsTeam) ...[
                        const SizedBox(height: AppSpacing.xxs),
                        TeamContractExposureCard(jobId: job.id),
                      ],
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '지원 ${counts.total}명 · 확정 $hired명'
                              '${counts.closed > 0 ? ' · 거절·만료 ${counts.closed}명' : ''}',
                              style: textTheme.labelMedium!.copyWith(
                                color: hired > 0
                                    ? AppColors.success
                                    : AppColors.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            jobClosed
                                ? '모집 마감'
                                : (seatsLeft > 0
                                      ? '남은 자리 $seatsLeft명'
                                      : '모집이 끝났습니다'),
                            key: const Key('applicant-job-status-label'),
                            style: textTheme.labelMedium!.copyWith(
                              color: seatsLeft > 0 && !jobClosed
                                  ? AppColors.info
                                  : AppColors.warning,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: seatsLeft > 0 && !jobClosed
                                  ? _openNetworkProposal
                                  : null,
                              icon: const Icon(Icons.people_outline, size: 18),
                              label: const Text('인맥에게 제안'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 38),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                          ),
                          if (openApplications.isNotEmpty &&
                              seatsLeft > 0 &&
                              !jobClosed) ...[
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: TextButton.icon(
                                onPressed: () => setState(() {
                                  _selecting = !_selecting;
                                  _selected.clear();
                                }),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.gold,
                                  minimumSize: const Size(0, 38),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                icon: Icon(
                                  _selecting
                                      ? Icons.close_rounded
                                      : Icons.checklist_rounded,
                                  size: AppSpacing.iconMd,
                                ),
                                label: Text(_selecting ? '선택 취소' : '여러 명 선택'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                if (_selecting)
                  _SelectionBar(
                    selectedCount: _selected.length,
                    warning: warning,
                    onSend: selectedRows.isEmpty
                        ? null
                        : () => _sendOffers(selectedRows),
                  ),
                if (queue.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.xs,
                    ),
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.navyElevated,
                      borderRadius: AppRadii.borderMd,
                      border: Border.all(
                        color: AppColors.info.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '인맥 순차 대기 ${queue.length}명 · 다음 ${queue.first.workerName}'
                            '(${ApplicantManagementPage.gradeLabelOf(queue.first.gradeCode)})',
                            style: textTheme.labelMedium,
                          ),
                        ),
                        TextButton(
                          onPressed: () => _sendNextInQueue(job),
                          child: const Text('다음 순번에게'),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 1),
                Expanded(
                  child: applications.isEmpty
                      ? const OkEmptyState(
                          message: '아직 지원자가 없습니다',
                          icon: Icons.people_outline_rounded,
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.sm,
                            AppSpacing.md,
                            AppSpacing.xxl,
                          ),
                          children: [
                            if (networkApplications.isNotEmpty) ...[
                              Text('인맥 제안', style: textTheme.titleSmall),
                              const SizedBox(height: AppSpacing.xxs),
                              for (final application in networkApplications)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.xs,
                                  ),
                                  child: _ApplicantCard(
                                    application: application,
                                    seatsLeft: seatsLeft,
                                    actionsClosed: jobClosed,
                                    gradeSeatsLeft: ref
                                        .read(applicationsProvider.notifier)
                                        .seatsLeftForGrade(
                                          job,
                                          application.techTier,
                                        ),
                                    selectable: false,
                                    selected: false,
                                    onToggleSelect: null,
                                    onCall: application.phone.isEmpty
                                        ? null
                                        : () => _dial(
                                            application.phone,
                                            name: application.workerName,
                                          ),
                                    onOffer: null,
                                    // 인맥 제안은 기술자 수락(=확정) 전에는 채용 불가
                                    onHire: jobClosed
                                        ? null
                                        : application.status ==
                                              ApplicationStatus.offered
                                        ? null
                                        : application.status.isOpen &&
                                              seatsLeft > 0
                                        ? () => _hire(application)
                                        : null,
                                    onReject:
                                        !jobClosed && application.status.isOpen
                                        ? () => _reject(application)
                                        : null,
                                    onWithdraw:
                                        !jobClosed &&
                                            application.status ==
                                                ApplicationStatus.offered
                                        ? () => _withdrawOffer(application)
                                        : null,
                                  ),
                                ),
                              const SizedBox(height: AppSpacing.sm),
                            ],
                            Text(
                              '일반 지원자 ${generalApplications.length}명',
                              style: textTheme.titleSmall,
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            for (final application in generalApplications)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: _ApplicantCard(
                                  application: application,
                                  seatsLeft: seatsLeft,
                                  actionsClosed: jobClosed,
                                  gradeSeatsLeft: ref
                                      .read(applicationsProvider.notifier)
                                      .seatsLeftForGrade(
                                        job,
                                        application.techTier,
                                      ),
                                  selectable:
                                      _selecting &&
                                      application.status ==
                                          ApplicationStatus.applied,
                                  selected: _selected.contains(application.id),
                                  onToggleSelect:
                                      _selecting &&
                                          application.status ==
                                              ApplicationStatus.applied
                                      ? () => setState(() {
                                          if (!_selected.remove(
                                            application.id,
                                          )) {
                                            _selected.add(application.id);
                                          }
                                        })
                                      : null,
                                  onCall: application.phone.isEmpty
                                      ? null
                                      : () => _dial(
                                          application.phone,
                                          name: application.workerName,
                                        ),
                                  onOffer:
                                      !jobClosed &&
                                          application.status ==
                                              ApplicationStatus.applied &&
                                          seatsLeft > 0
                                      ? () => _sendOffers([application])
                                      : null,
                                  onHire:
                                      !jobClosed &&
                                          application.status.isOpen &&
                                          seatsLeft > 0
                                      ? () => _hire(application)
                                      : null,
                                  onReject:
                                      !jobClosed && application.status.isOpen
                                      ? () => _reject(application)
                                      : null,
                                  onWithdraw:
                                      !jobClosed &&
                                          application.status ==
                                              ApplicationStatus.offered
                                      ? () => _withdrawOffer(application)
                                      : null,
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
    );
  }
}

/// 여러 명 선택 중일 때 목록 위에 붙는 줄 — 경고 한 줄 + 보내기 버튼.
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.selectedCount,
    required this.warning,
    required this.onSend,
  });

  final int selectedCount;
  final String? warning;
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navyElevated,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            selectedCount == 0 ? '제안할 지원자를 고르세요' : '$selectedCount명 선택',
            style: textTheme.labelMedium!.copyWith(
              fontWeight: FontWeight.w700,
              color: selectedCount == 0
                  ? AppColors.textSecondary
                  : AppColors.gold,
            ),
          ),
          if (warning != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              warning!,
              style: textTheme.labelSmall!.copyWith(color: AppColors.warning),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          ElevatedButton(
            onPressed: onSend,
            child: Text('선택한 $selectedCount명에게 체결 제안'),
          ),
        ],
      ),
    );
  }
}

class _ApplicantCard extends ConsumerWidget {
  const _ApplicantCard({
    required this.application,
    required this.seatsLeft,
    this.gradeSeatsLeft,
    this.actionsClosed = false,
    this.selectable = false,
    this.selected = false,
    this.onToggleSelect,
    this.onCall,
    this.onOffer,
    this.onHire,
    this.onReject,
    this.onWithdraw,
  });

  final JobApplication application;
  final int seatsLeft;

  /// 마감된 공고 — 대기 지원자에게 제안·채용·거절·제의 회수 버튼을 내지 않습니다
  /// (2026-12-19 조민2 검수 3).
  final bool actionsClosed;

  /// 그 지원자 등급의 남은 자리 (스펙 1.2 — 등급별 정원 체크)
  final int? gradeSeatsLeft;

  final bool selectable;
  final bool selected;
  final VoidCallback? onToggleSelect;
  final VoidCallback? onCall;
  final VoidCallback? onOffer;
  final VoidCallback? onHire;
  final VoidCallback? onReject;
  final VoidCallback? onWithdraw;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final ledger = ref
        .watch(employerDirectoryProvider)
        .byName(application.workerName);
    final gradeCode = application.gradeCode ?? ledger?.grade.code;
    final gradeLabel = application.gradeCode != null
        ? _gradeLabel(application.gradeCode!)
        : ledger?.grade.label;
    final gradeColor = gradeCode == null
        ? null
        : _gradeColorFromCode(gradeCode);
    final open = application.status.isOpen;
    // 인맥 제안은 기술자가 수락하기 전(제안 보냄)에는 채용·제안 버튼을 내지 않고
    // '수락 대기 중' 배지와 [제의 회수]만 보여 줍니다.
    final pendingNetworkOffer =
        application.fromNetwork &&
        application.status == ApplicationStatus.offered;
    final seatsGone = open && (seatsLeft <= 0 || (gradeSeatsLeft ?? 1) <= 0);
    final excludedResubmit =
        ledger?.grade == DirectoryGrade.normal && !application.fromNetwork;
    // 이 지원에 붙은 계약 — 있으면 계약 확정 문서 보기 버튼을 보여 줍니다.
    // (목업의 오래된 채용 건처럼 계약 행이 없는 경우 누를 수 없는 버튼을 두지 않습니다)
    ContractMock? docContract;
    if (application.status.isHired) {
      for (final c in ref.watch(contractsProvider)) {
        if (c.id == 'contract-${application.id}' ||
            (application.jobId.isNotEmpty &&
                c.jobId == application.jobId &&
                c.workerName == application.workerName)) {
          docContract = c;
          break;
        }
      }
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(
          color: application.status.isHired
              ? AppColors.success
              : excludedResubmit
              ? AppColors.error
              : application.status == ApplicationStatus.offered
              ? AppColors.info.withValues(alpha: 0.6)
              : AppColors.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (selectable) ...[
                SizedBox(
                  width: AppSpacing.xl,
                  height: AppSpacing.xl,
                  child: Checkbox(
                    value: selected,
                    onChanged: (_) => onToggleSelect?.call(),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                const SizedBox(width: AppSpacing.xxs),
              ] else ...[
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: (gradeColor ?? AppColors.gold).withValues(
                      alpha: 0.18,
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    application.workerName.substring(0, 1),
                    style: textTheme.titleSmall!.copyWith(
                      color: gradeColor ?? AppColors.gold,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.xxs,
                      runSpacing: AppSpacing.xxs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          application.workerName,
                          style: textTheme.titleSmall,
                        ),
                        if (gradeCode != null)
                          OkChip(label: '$gradeLabel', color: gradeColor),
                        if (application.fromNetwork)
                          OkChip(
                            label: '인맥 ${application.offerOrder ?? 1}순번',
                            color: AppColors.info,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '${application.trade} · ${application.techTier}',
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.hairline),
                    Text(
                      ledger == null
                          ? '내 장부에 없음 · 함께 일한 기록 없음'
                          : '함께 일한 ${ledger.contractCount}회',
                      style: textTheme.bodySmall!.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              ApplicationStatusChip(
                status: application.status,
                employerSide: true,
                labelOverride: pendingNetworkOffer ? '수락 대기 중' : null,
              ),
            ],
          ),
          if (excludedResubmit) ...[
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.xxs,
              ),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.14),
                borderRadius: AppRadii.borderSm,
                border: Border.all(color: AppColors.error),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: AppColors.error,
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Expanded(
                    child: Text(
                      '제외 등록 워커입니다 · 재지원 경고',
                      style: textTheme.labelSmall!.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (application.intro.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(application.intro, style: textTheme.bodyMedium),
          ],
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: Text(
                  '지원 ${ApplicantManagementPage._appliedAt(application.appliedAt)}',
                  style: textTheme.labelSmall,
                ),
              ),
              if (onCall != null)
                IconButton(
                  tooltip: '전화',
                  onPressed: onCall,
                  iconSize: 20,
                  color: AppColors.textPrimary,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(40, 40),
                    backgroundColor: AppColors.navyElevated,
                    shape: const CircleBorder(),
                  ),
                  icon: const Icon(Icons.call_outlined),
                ),
            ],
          ),
          if (application.status == ApplicationStatus.offered &&
              !pendingNetworkOffer &&
              !actionsClosed) ...[
            const SizedBox(height: AppSpacing.xxs),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '제안 보냄 · 답을 기다리는 중',
                    style: textTheme.labelMedium!.copyWith(
                      color: AppColors.info,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (onWithdraw != null)
                  TextButton(
                    onPressed: onWithdraw,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('제의 회수'),
                  ),
              ],
            ),
          ],
          if (pendingNetworkOffer && onWithdraw != null && !actionsClosed) ...[
            const SizedBox(height: AppSpacing.xxs),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onWithdraw,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('제의 회수'),
              ),
            ),
          ],
          if (application.hasProposedMix) ...[
            const SizedBox(height: AppSpacing.xs),
            _ProposalBox(application: application),
          ],
          if (application.status.isHired) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '채용 확정 · 스케줄의 이 현장에 배치했습니다',
              style: textTheme.labelMedium!.copyWith(
                color: AppColors.success,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            // 계약 방식·최종 확정 문서 한 장 (스펙 1.2, v1.10.0) — 계약이 있을 때만
            if (docContract != null)
              SizedBox(
                height: AppSpacing.xxl - AppSpacing.xs,
                child: OutlinedButton.icon(
                  key: Key('application-contract-doc-${application.id}'),
                  onPressed: () => context.push('/contract/${docContract!.id}'),
                  icon: const Icon(Icons.description_outlined, size: 16),
                  label: const Text('계약 문서 보기'),
                ),
              ),
          ],
          if (application.status == ApplicationStatus.expired) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '만료 · ${application.expireReason?.label ?? '모집 마감'}',
              style: textTheme.labelMedium!.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (open &&
              !selectable &&
              !pendingNetworkOffer &&
              !actionsClosed) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onOffer,
                    child: const Text('제안'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onHire,
                    child: const Text('채용'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onReject,
                    child: const Text('거절'),
                  ),
                ),
              ],
            ),
            if (seatsGone) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                seatsLeft <= 0
                    ? '모집이 끝났습니다 · 남은 자리가 없어 제안·채용을 할 수 없습니다'
                    : '${application.techTier} 자리가 찼습니다 · 다른 등급 자리는 남아 있을 수 있습니다',
                style: textTheme.labelSmall!.copyWith(color: AppColors.warning),
              ),
            ],
          ],
        ],
      ),
    );
  }

  static Color _gradeColorFromCode(String code) => switch (code) {
    'A' => AppColors.success,
    'B' => AppColors.info,
    _ => AppColors.textSecondary,
  };

  static String _gradeLabel(String code) => switch (code) {
    'A' => '최우선',
    'B' => '예비',
    _ => '제외',
  };
}

/// 모집 등급과 다르게 낸 **제안 등급 구성** + 메모 (스펙 1.2, v1.10.0).
///
/// 업체는 제안 구성을 보고 [제안 구성 수락]을 누르면 그 구성이 계약 확정 구성이
/// 됩니다. 금액 차이 표시는 두지 않습니다.
class _ProposalBox extends ConsumerWidget {
  const _ProposalBox({required this.application});

  final JobApplication application;

  static String _mixLabel(Map<String, int> mix) {
    final parts = [
      for (final g in const ['기공', '준공', '초공'])
        if ((mix[g] ?? 0) > 0) '$g ${mix[g]}',
    ];
    return parts.isEmpty ? '없음' : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final proposed = application.proposedGradeMix ?? const <String, int>{};
    final confirmed = application.confirmedGradeMix;
    final slot = ref
        .watch(applicationsProvider)
        .where((a) => a.id == application.id)
        .firstOrNull;
    final current = slot ?? application;
    final accepted = current.confirmedGradeMix != null;

    return Container(
      key: Key('application-proposal-${application.id}'),
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.goldSoft,
        borderRadius: AppRadii.borderSm,
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            accepted
                ? '확정 구성 · ${_mixLabel(confirmed!)}'
                : '제안 등급 구성 · ${_mixLabel(proposed)}',
            key: Key('application-proposal-mix-${application.id}'),
            style: textTheme.labelMedium!.copyWith(
              color: AppColors.gold,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (current.proposalMemo.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.hairline),
            Text(
              '메모 · ${current.proposalMemo.trim()}',
              style: textTheme.bodySmall,
            ),
          ],
          if (!accepted) ...[
            const SizedBox(height: AppSpacing.xxs),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '모집 등급과 다릅니다. 수락하면 이 구성이 계약 확정 구성이 됩니다. 금액 차이 표시는 없습니다.',
                    style: textTheme.labelSmall!.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                SizedBox(
                  height: AppSpacing.xl + AppSpacing.xxs,
                  child: ElevatedButton(
                    key: Key('application-confirm-proposal-${application.id}'),
                    onPressed: () {
                      final ok = ref
                          .read(applicationsProvider.notifier)
                          .confirmProposal(application.id);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? '제안 등급 구성을 수락했습니다 · 계약 확정 구성이 됩니다'
                                : '이미 처리된 제안입니다',
                          ),
                        ),
                      );
                    },
                    child: const Text('제안 구성 수락'),
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: AppSpacing.hairline),
            Text(
              '업체 컨펌 완료 · 계약 확정 구성이 되었습니다',
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.success,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 인맥에게 제안 — 등급별 자리 확인 → 복수 체크 → 순번 1·2·3 수동 지정
/// → [1순번에게 보내기] (스펙 1.8)
class _NetworkProposalSheet extends ConsumerStatefulWidget {
  const _NetworkProposalSheet({required this.job});

  final JobPostingMock job;

  @override
  ConsumerState<_NetworkProposalSheet> createState() =>
      _NetworkProposalSheetState();
}

class _NetworkProposalSheetState extends ConsumerState<_NetworkProposalSheet> {
  String _grade = '기공';
  final List<DirectoryContactMock> _ordered = [];

  List<String> get _grades =>
      widget.job.recruitedGradeLevels.map((l) => l.label).toList();

  int _seatsLeft(String grade) => ref
      .read(applicationsProvider.notifier)
      .seatsLeftForGrade(widget.job, grade);

  List<DirectoryContactMock> get _contacts {
    final list =
        ref
            .watch(employerDirectoryProvider)
            .contacts
            .where((c) => c.techTier == _grade)
            .toList()
          ..sort((a, b) => a.grade.code.compareTo(b.grade.code));
    return list;
  }

  @override
  void initState() {
    super.initState();
    final grades = widget.job.recruitedGradeLevels.map((l) => l.label).toList();
    if (grades.isNotEmpty) _grade = grades.first;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final grades = _grades.isEmpty ? ['기공', '준공', '초공'] : _grades;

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
            Text('인맥에게 제안', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '기본은 공고 먼저입니다. 등급을 고르면 그 등급의 인맥만 A→B→C 순으로 보입니다.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              children: [
                for (final grade in grades)
                  ChoiceChip(
                    label: Text('$grade ${_seatsLeft(grade)}자리'),
                    selected: _grade == grade,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _grade = grade),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              height: 200,
              child: _contacts.isEmpty
                  ? Center(
                      child: Text(
                        '이 등급의 인맥이 없습니다.',
                        style: textTheme.bodySmall,
                      ),
                    )
                  : ListView(
                      children: [
                        for (final contact in _contacts)
                          CheckboxListTile(
                            dense: true,
                            value: _ordered.any(
                              (c) => c.workerId == contact.workerId,
                            ),
                            onChanged: (checked) {
                              setState(() {
                                if (checked == true) {
                                  if (!_ordered.any(
                                    (c) => c.workerId == contact.workerId,
                                  )) {
                                    _ordered.add(contact);
                                  }
                                } else {
                                  _ordered.removeWhere(
                                    (c) => c.workerId == contact.workerId,
                                  );
                                }
                              });
                            },
                            title: Text(
                              '${contact.nickname} · ${contact.grade.label}',
                            ),
                            subtitle: Text(
                              '${contact.tradeCode} · ${contact.techTier}'
                              ' · 함께 ${contact.contractCount}회'
                              '${contact.memo.isEmpty ? '' : ' · ${contact.memo}'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
            ),
            if (_ordered.isNotEmpty) ...[
              const Divider(),
              Text('보낼 순번', style: textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xxs),
              for (var i = 0; i < _ordered.length; i++)
                Row(
                  children: [
                    Text('${i + 1}순번', style: textTheme.labelMedium),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(child: Text(_ordered[i].nickname)),
                    IconButton(
                      onPressed: i == 0
                          ? null
                          : () => setState(() {
                              final item = _ordered.removeAt(i);
                              _ordered.insert(i - 1, item);
                            }),
                      icon: const Icon(Icons.arrow_upward, size: 18),
                      visualDensity: VisualDensity.compact,
                    ),
                    IconButton(
                      onPressed: i == _ordered.length - 1
                          ? null
                          : () => setState(() {
                              final item = _ordered.removeAt(i);
                              _ordered.insert(i + 1, item);
                            }),
                      icon: const Icon(Icons.arrow_downward, size: 18),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
            ],
            const SizedBox(height: AppSpacing.sm),
            ElevatedButton(
              onPressed: _ordered.isEmpty
                  ? null
                  : () {
                      final entries = [
                        for (var i = 0; i < _ordered.length; i++)
                          NetworkQueueEntry(
                            workerName: _ordered[i].nickname,
                            trade: widget.job.tradeName,
                            techTier: _ordered[i].techTier,
                            phone: _ordered[i].phone,
                            gradeCode: _ordered[i].grade.code,
                            order: i + 1,
                          ),
                      ];
                      Navigator.of(context).pop(entries);
                    },
              child: Text(
                _ordered.isEmpty
                    ? '1순번에게 보내기'
                    : '[1순번 ${_ordered.first.nickname}]에게 보내기',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
