import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/common/job_board/presentation/widgets/site_comment_section.dart';
import 'package:order_king/features/employer/job_manage/presentation/job_edit_actions.dart';
import 'package:order_king/features/worker/jobs/presentation/widgets/worker_apply_info_sheet.dart';
import 'package:order_king/features/worker/profile/application/worker_profile_provider.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/widgets/job_card.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';
import 'package:order_king/shared/widgets/ok_filter_bar.dart';
import 'package:order_king/shared/widgets/ok_section_header.dart';

/// 공통 모드 — 구인공고 (목업 + 필터/아코디언 상호작용)
///
/// - 기술자 모드(일감): 카드의 '지원하기'가 **실제 지원을 남기고**,
///   내 지원 현황은 `개인`·`팀` 탭의 **구인구직**에서 봅니다 (2026-12-19 확정 —
///   일감 게시판에서는 현황 버튼을 빼 개인·팀장·팀원 혼선을 없앴습니다).
/// - 업체 모드(구인): 카드에 '지원자 N명'이 붙어 지원자 관리로 들어갑니다.
///   (업체는 자기 공고에 지원하지 않으므로 '지원하기'는 없습니다)
///   정렬 줄 오른쪽 `내 구인 현황` 버튼은 그대로 유지합니다.
class JobBoardPage extends ConsumerWidget {
  const JobBoardPage({super.key, this.readOnly = false});

  /// 관리자 열람용 — 필터바·지원하기·지원자 버튼을 숨깁니다.
  final bool readOnly;

  /// 급구 공고(현장 세팅 없이 바로 올리기)는 2026-12-18 팀장 직접 검수 24로
  /// 삭제했습니다 — 진입 버튼·시트·목업 경로를 모두 없앴습니다.
  void _apply(BuildContext context, WidgetRef ref, JobPostingMock job) async {
    final profile = ref.read(workerProfileProvider);

    // 지원에는 전화번호·공종·등급만 있으면 됩니다 (스펙 0.3 — 이 순간에만 확인).
    // 이미 있으면 정보 시트는 건너뛰고, **확인 시트만** 거칩니다.
    var phone = profile.phone;
    var tier = '';
    if (!profile.isApplyReady) {
      final info = await showWorkerApplyInfoSheet(
        context,
        job: job,
        profile: profile,
      );
      if (info == null || !context.mounted) return;
      phone = info.phone;
      tier = info.techTier;
      // 다음 지원부터는 묻지 않도록 프로필에 남겨 둡니다.
      await ref
          .read(workerProfileProvider.notifier)
          .save(profile.copyWith(phone: info.phone, trade: info.trade));
      if (!context.mounted) return;
    }

    // **지원 전 확인 단계** — 현장·기간·일당·등급을 보여 주고 한 번 더 받습니다.
    // (2026-12-18 구름이 기술자 2차 검수 1: 확인 없이 바로 처리되던 경로)
    // 이 시트에서 워커는 **지원할 등급을 고르고**(자기 등급 이하로 낮춰 지원 가능 —
    // 2026-12-19 팀장 지시), 팀장은 희망 구성과 다른 **제안 등급 구성**을 적을 수 있습니다 (스펙 1.2).
    final proposal = await showWorkerApplyConfirmSheet(
      context,
      job: job,
      profileTier: profile.skillTier,
      initialTier: tier.trim().isNotEmpty ? tier.trim() : '',
    );
    if (proposal == null || !context.mounted) return;

    final chosenTier = proposal.techTier;
    final outcome = ref
        .read(applicationsProvider.notifier)
        .apply(
          job,
          phone: phone,
          techTier: chosenTier,
          proposedGradeMix: proposal.proposedGradeMix,
          proposalMemo: proposal.proposalMemo,
        );
    final message = switch (outcome) {
      ApplyOutcome.applied =>
        proposal.hasProposal
            ? '지원했습니다 · 제안 등급 구성으로 지원했습니다'
            : '지원했습니다 · 구인·구직 현황에 바로 올라갑니다',
      ApplyOutcome.alreadyApplied => '이미 지원한 공고입니다',
      ApplyOutcome.full => '정원이 차서 지원할 수 없습니다',
      ApplyOutcome.closed => '근무일이 지나 모집이 끝난 공고입니다',
      ApplyOutcome.gradeNotRecruited => '이 공고는 $chosenTier 등급을 모집하지 않습니다',
      ApplyOutcome.gradeAboveProfile =>
        '내 등급(${profile.skillTier})보다 높은 등급으로는 지원할 수 없습니다',
    };
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// `⋯ > 공고 마감` — 업체가 자기 공고 모집을 끝냅니다 (스펙 1.1).
  Future<void> _closeJob(
    BuildContext context,
    WidgetRef ref,
    JobPostingMock job,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('공고를 마감할까요?'),
        content: Text(
          '${job.siteName} · ${job.tradeName} ${job.round}차 공고를 마감합니다.\n'
          '마감한 공고는 활성 구인 목록에서 빠지고, 지원자에게는 새 지원을 받지 않습니다.\n'
          '대기 중인 지원·제안은 만료(모집 마감)로 정리됩니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            key: const Key('job-close-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('마감'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    ref.read(jobBoardJobsProvider.notifier).closeJob(job.id);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('공고를 마감했습니다.')));
  }

  /// `⋯ > 신고` — 사유 3종 중 고르고 상세 사유를 적은 뒤 확인 다이얼로그에서
  /// [신고 접수]를 눌러야 실제로 접수됩니다. 메뉴 선택 한 번으로 바로 접수되지 않습니다.
  Future<void> _confirmReport(
    BuildContext context,
    WidgetRef ref,
    JobPostingMock job,
    String reason,
  ) async {
    final result = await showDialog<({String reason, String detail})>(
      context: context,
      builder: (_) =>
          _ReportDialog(jobTitle: job.siteName, initialReason: reason),
    );
    if (result == null || !context.mounted) return;
    final now = DateTime.now();
    ref
        .read(jobReportsProvider.notifier)
        .add(
          JobReport(
            id: 'report-${now.microsecondsSinceEpoch}',
            jobId: job.id,
            jobTitle: job.siteName,
            reason: result.reason,
            detail: result.detail,
            reportedAt: now,
          ),
        );
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('신고가 접수되었습니다 · ${result.reason}')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(jobBoardFilterProvider);
    var jobs = ref.watch(filteredJobsProvider);
    // 마감·지난 공고도 **같은 필터 기준**으로 셉니다 (2026-12-19 구름이 검수 6).
    final archived = ref.watch(archivedJobsFilteredProvider);
    // 정원 충족으로 체결 마감된 공고 — 양쪽 게시판 카드에 `체결 마감` 도장을 찍습니다.
    final filled = ref.watch(filledJobsFilteredProvider);
    final expandedId = ref.watch(expandedJobIdProvider);
    final mode = ref.watch(modeProvider);
    final applications = ref.watch(applicationsProvider);
    final sortOrder = ref.watch(jobSortOrderProvider);

    final isWorker = mode == AppMode.worker;
    final canApply = !readOnly && isWorker;
    final isEmployer = !readOnly && !isWorker;

    final hasFilter = filter.hasAny;
    // 정렬도 기본(최신순)이 아니면 초기화 대상입니다 — 버튼 이름으로 무엇이 풀리는지 알립니다.
    final sortChanged = sortOrder != JobSortOrder.latest;
    final resetLabel = sortChanged
        ? (hasFilter ? '필터·정렬 초기화' : '정렬 초기화')
        : (hasFilter ? '필터 초기화' : null);
    void resetAll() {
      ref.read(jobBoardFilterProvider.notifier).update(const JobBoardFilter());
      ref.read(jobSortOrderProvider.notifier).select(JobSortOrder.latest);
    }

    // 지원자 총 인원 — 목록에 보이는 공고들의 지원자 수 합 (검수 22)
    final totalApplicants = isEmployer
        ? jobs.fold<int>(
            0,
            (sum, j) => sum + JobApplicantCounts.of(j.id, applications).total,
          )
        : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // `내 구인글만 보기` 체크박스는 2026-12-19 확정으로 제거했습니다 —
        // 구인 게시판은 순수 전체 게시판으로 두고, 내 공고·지원자·체결 현황은
        // 정렬 줄 오른쪽 `내 구인 현황` 별도 페이지에서 봅니다.
        // 유입 명분 (스펙 0.1, v1.9.0): 회원가입 무료 · 구인구직 글 등록 무료.
        // 업체·기술자 양쪽 모두 첫 화면(게시판)에서 무료·무장벽을 먼저 봅니다.
        if (!readOnly) _WelcomeLine(isWorker: isWorker),
        if (!readOnly)
          OkFilterBar(
            filter: filter,
            tradeOptions: Mocks.tradeOptions,
            regionOptions: Mocks.regionOptions,
            onChanged: (next) =>
                ref.read(jobBoardFilterProvider.notifier).update(next),
          ),
        if (!readOnly)
          _SortBar(
            order: sortOrder,
            onChanged: (order) =>
                ref.read(jobSortOrderProvider.notifier).select(order),
            // 정렬 줄 오른쪽 끝 — 업체만 `내 구인 현황` 버튼을 둡니다.
            // 워커(일감)는 2026-12-19 확정으로 버튼을 뺐습니다 — 개인·팀 현황은
            // `개인`·`팀` 탭 안의 `구인구직` 버튼에서 봅니다.
            trailing: isWorker ? null : _employerStatusButton(context),
          ),
        OkSectionHeader(
          title:
              '구인공고 ${jobs.length}건'
              '${isEmployer ? ' · 지원자 총 $totalApplicants명' : ''}'
              '${filled.isNotEmpty ? ' · 체결 마감 ${filled.length}건' : ''}'
              '${isEmployer && archived.isNotEmpty ? ' · 마감 ${archived.length}건' : ''}',
          actionLabel: !readOnly ? resetLabel : null,
          onAction: resetAll,
          // 360px 폰에서 `체결 마감 1건 · 마감 5건`이 `마` / `감` 으로 쪼개지지
          // 않도록 ` · ` 토막 단위로만 줄을 바꿉니다 (2026-12-19 재검수 2).
          tokenWrap: true,
        ),
        Expanded(
          child:
              jobs.isEmpty &&
                  filled.isEmpty &&
                  !(isEmployer && archived.isNotEmpty)
              ? _emptyJobs(
                  context,
                  ref,
                  isWorker: isWorker,
                  hasFilter: hasFilter,
                )
              : ListView(
                  key: const ValueKey('job-board-list'),
                  // 아래 FAB('구인공고 추가')가 카드 텍스트·마감·지난 공고 행을
                  // 가리지 않게 여유를 둡니다 (2026-12-19 조민2 검수 12, 재검수 5
                  // — 360px에서 맨 아래 행 우측 화살표까지 FAB 위로 올라오게 확보).
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    isEmployer ? 184 : AppSpacing.xxl,
                  ),
                  children: [
                    for (final job in jobs) ...[
                      _jobCard(
                        context,
                        ref,
                        job,
                        isWorker: isWorker,
                        isEmployer: isEmployer,
                        canApply: canApply,
                        expandedId: expandedId,
                        applications: applications,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    // 체결 마감 공고 — 정원을 다 채워 완전히 체결된 공고에만
                    // `체결 마감` 워터마크 도장 + 체결자 닉네임을 보여 줍니다 (양쪽 게시판).
                    for (final job in filled) ...[
                      _jobCard(
                        context,
                        ref,
                        job,
                        isWorker: isWorker,
                        isEmployer: isEmployer,
                        canApply: canApply,
                        expandedId: expandedId,
                        applications: applications,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    if (isEmployer && archived.isNotEmpty)
                      _ArchivedJobsSection(
                        jobs: archived,
                        applications: applications,
                        onOpenApplicants: (job) =>
                            context.push('/jobs/${job.id}/applicants'),
                      ),
                  ],
                ),
        ),
        // 360px에서 FAB(`구인공고 추가`)가 어느 스크롤 위치에서도 카드를 덮지
        // 않도록 FAB가 서는 자리만큼 목록 아래 빈 띠를 둡니다
        // (2026-12-19 조민2 검수 12 — 하단 패딩만으로는 중간 카드가 가려졌습니다).
        // 재검수 5: 맨 아래 `마감·지난 공고` 행 우측 화살표가 FAB에 닿지 않도록
        // 띠 높이에 여유를 더합니다.
        if (isEmployer)
          const SizedBox(
            height:
                AppSpacing.iconHero +
                AppSpacing.md +
                AppSpacing.xs +
                AppSpacing.xxs,
          ),
      ],
    );
  }

  /// 카드 한 장 — 지원자 수는 [JobApplicantCounts] 한 곳에서 세어
  /// 목록·지원자 관리·홈 현장 카드가 같은 숫자를 씁니다 (검수 2).
  Widget _jobCard(
    BuildContext context,
    WidgetRef ref,
    JobPostingMock job, {
    required bool isWorker,
    required bool isEmployer,
    required bool canApply,
    required String? expandedId,
    required List<JobApplication> applications,
  }) {
    final expanded = expandedId == job.id;
    final counts = JobApplicantCounts.of(job.id, applications);
    // 내 업체(봉담 인테리어) 공고인가 — 메뉴·배지 분기 기준.
    final isMyJob = job.employer.profileId == Mocks.myEmployerBundle.profileId;
    // 정원 충족으로 체결 마감된 공고 — 상태가 `filled`이거나, 채용 수가 정원을 채운 경우.
    final filledNow =
        job.status == JobPostStatus.filled ||
        (job.headcount > 0 && counts.hired >= job.headcount);
    return JobCard(
      job: job,
      filled: filledNow,
      filledNames: hiredWorkerNamesFor(job.id, applications),
      expanded: expanded,
      onToggle: () {
        ref.read(expandedJobIdProvider.notifier).state = expanded
            ? null
            : job.id;
      },
      onApply: canApply ? () => _apply(context, ref, job) : null,
      showApply: canApply,
      // `지원함`은 **내가** 지원한 공고만 — 목업의 다른 작업자 지원은 세지 않습니다 (P1).
      applied:
          canApply &&
          applications.any(
            (a) =>
                a.jobId == job.id &&
                a.workerName.trim() == Mocks.myProfile.nickname.trim(),
          ),
      // 카드의 '지원 N'도 같은 계산값 — 지원하면 바로 늘어납니다.
      supportCountOverride: readOnly ? null : counts.total,
      applicantCount: isEmployer ? counts.total : null,
      onOpenApplicants: isEmployer
          ? () => context.push('/jobs/${job.id}/applicants')
          : null,
      onReport: readOnly || (isEmployer && isMyJob)
          ? null
          : (reason) => _confirmReport(context, ref, job, reason),
      // 업체 — **내 공고에만** 공고 마감·수정·복제 메뉴를 둡니다.
      // 남의 공고에는 신고 메뉴만 남습니다 (2026-12-19 조민2 검수 4).
      onCloseJob: isEmployer && isMyJob
          ? () => _closeJob(context, ref, job)
          : null,
      onEditJob: isEmployer && isMyJob && job.isOpen
          ? () => openJobEditOrRepublish(
              context,
              ref,
              job,
              applicantCount: counts.total,
            )
          : null,
      onDuplicateJob: isEmployer && isMyJob && !readOnly
          ? () => openJobDuplicate(context, ref, job)
          : null,
      isMyJob: isEmployer && isMyJob && !readOnly,
      // 관리자 읽기 전용에서는 '현장 한마디' 입력도 숨긴다.
      afterApply: expanded && !readOnly
          ? SiteCommentSection(jobId: job.id)
          : null,
    );
  }

  /// 정렬 줄 오른쪽 끝의 **업체** 현황 진입 버튼 — `내 구인 현황` 별도 전체 화면.
  ///
  /// 워커(일감) 게시판에는 이 버튼을 두지 않습니다 (2026-12-19 확정) —
  /// 워커의 개인·팀 현황은 `개인`·`팀` 탭 안의 `구인구직` 버튼에서 봅니다.
  Widget _employerStatusButton(BuildContext context) {
    return TextButton.icon(
      key: const Key('job-board-employer-status'),
      onPressed: () => context.push('/employer/job-status'),
      style: TextButton.styleFrom(
        minimumSize: const Size(0, AppSpacing.xl),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: AppColors.gold,
      ),
      icon: const Icon(Icons.assignment_outlined, size: AppSpacing.iconSm),
      label: const Text(
        '내 구인 현황',
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }

  /// 공고가 하나도 없을 때 — 모드마다 다음 행동이 다릅니다.
  ///
  /// - 업체: 아직 쓴 공고가 없음 → [구인글 쓰기] (등록 화면으로)
  /// - 기술자: 지금 올라온 일감이 없음 → 안내만 (기다리면 됨)
  /// - 필터로 좁힌 결과가 없음 → [필터 초기화]
  Widget _emptyJobs(
    BuildContext context,
    WidgetRef ref, {
    required bool isWorker,
    required bool hasFilter,
  }) {
    void resetFilter() => ref
        .read(jobBoardFilterProvider.notifier)
        .update(const JobBoardFilter());

    if (hasFilter) {
      return OkEmptyState(
        message: '조건에 맞는 구인공고가 없습니다.',
        hint: '공종·지역·등급·팀 단위 조건을 바꿔 보세요.',
        icon: Icons.filter_alt_off_outlined,
        actionLabel: '필터 초기화',
        onAction: resetFilter,
      );
    }

    if (isWorker) {
      return const OkEmptyState(
        message: '지금은 올라온 일감이 없습니다.',
        hint:
            '업체가 구인글을 올리면 여기에 보입니다.\n'
            '내 지원 현황은 [개인] 탭의 구인·구직에서 언제든 볼 수 있습니다.',
        icon: Icons.work_outline_rounded,
      );
    }

    return OkEmptyState(
      message: '아직 쓴 구인공고가 없습니다.',
      hint: '첫 구인글을 쓰면 워커에게 보이고, 지원자가 여기로 모입니다.',
      icon: Icons.post_add_rounded,
      actionLabel: '구인글 쓰기',
      onAction: () => context.push('/jobs/register'),
    );
  }
}

/// 신고 접수 다이얼로그 — 사유 3종 선택 + 상세 사유 입력란(TextField).
class _ReportDialog extends StatefulWidget {
  const _ReportDialog({required this.jobTitle, required this.initialReason});

  final String jobTitle;
  final String initialReason;

  static const reasons = ['허위 공고', '스팸 공고', '금전요구'];

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  late String _reason = widget.initialReason;
  final _detailController = TextEditingController();

  @override
  void dispose() {
    _detailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text('신고 접수'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${widget.jobTitle} 공고를 신고합니다.\n'
              '사유를 고르고 상세 내용을 적어 주세요. 신고 내용은 운영자에게 전달됩니다.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              children: [
                for (final reason in _ReportDialog.reasons)
                  ChoiceChip(
                    key: Key('report-reason-$reason'),
                    label: Text(reason),
                    selected: _reason == reason,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _reason = reason),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              key: const Key('report-detail-field'),
              controller: _detailController,
              maxLines: 3,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: '상세 사유 (선택)',
                hintText: '예) 공고와 다른 현장이거나 연락이 되지 않습니다',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        TextButton(
          onPressed: () => Navigator.of(
            context,
          ).pop((reason: _reason, detail: _detailController.text.trim())),
          child: const Text('신고 접수'),
        ),
      ],
    );
  }
}

/// 정렬 — 기본은 최신순, 근무 시작일 가까운 순은 옵션 (스펙 1.1, v1.12.0)
/// 오른쪽 끝에는 현황 별도 페이지로 가는 진입 버튼([trailing])이 붙습니다.
class _SortBar extends StatelessWidget {
  const _SortBar({required this.order, required this.onChanged, this.trailing});

  final JobSortOrder order;
  final ValueChanged<JobSortOrder> onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xxs,
        AppSpacing.md,
        0,
      ),
      child: Row(
        children: [
          for (final value in JobSortOrder.values)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              // Material ChoiceChip은 웹 첫 로드(한글 긴급 폰트가 늦게 올 때)에서
              // 글자 폭을 잘못 캐싱해 라벨이 `최`·`시작`처럼 잘렸습니다
              // (2026-12-19 구름이 검수 — 업체 구인 갔다 오면 그때는 정상).
              // 글자를 직접 그리는 버튼으로 바꿔 첫 실행부터 끝까지 보이게 합니다.
              child: _SortChip(
                key: Key('job-sort-${value.name}'),
                label: value.label,
                selected: order == value,
                onTap: () => onChanged(value),
              ),
            ),
          // 남은 폭을 전부 오른쪽 진입 버튼 자리에 주어, 360dp에서도 라벨이
          // 두 줄로 꺾이지 않고 한 줄로 오른쪽 끝에 붙습니다 (2026-12-19).
          if (trailing != null)
            Expanded(
              child: Align(alignment: Alignment.centerRight, child: trailing!),
            ),
        ],
      ),
    );
  }
}

/// 정렬 버튼(최신순·시작일순) — Material Chip을 쓰지 않고 직접 그립니다.
///
/// Chip은 글자 폭을 한 번 재서 저장해 두는데, 웹 첫 로드에서 한글 폴백 폰트가
/// 늦게 내려오면 예전에 잰 좁은 폭으로 라벨을 잘라 버립니다. 일반 Text는 폰트가
/// 올라오면 다시 재므로, 첫 실행부터 같은 모양으로 보입니다.
class _SortChip extends StatelessWidget {
  const _SortChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final fg = selected ? AppColors.textOnGold : AppColors.textPrimary;
    return Material(
      color: selected ? AppColors.gold : AppColors.chipBackground,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.borderPill,
        side: BorderSide(color: selected ? AppColors.gold : AppColors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xxs + AppSpacing.hairline,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(Icons.check_rounded, size: AppSpacing.iconSm, color: fg),
                const SizedBox(width: AppSpacing.xxs),
              ],
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: textTheme.labelMedium!.copyWith(
                  color: fg,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 첫 화면(게시판) 맨 위 — **무료·무장벽 유입 명분** 한 줄 (스펙 0.1, v1.9.0).
///
/// "기술자의 정직한 땀방울엔 손대지 않습니다. 마음껏 구인·구직하세요. 무료입니다."
class _WelcomeLine extends StatelessWidget {
  const _WelcomeLine({required this.isWorker});

  final bool isWorker;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xxs,
        AppSpacing.md,
        AppSpacing.xxs,
      ),
      child: Container(
        key: const Key('job-board-free-line'),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xxs,
        ),
        decoration: BoxDecoration(
          color: AppColors.goldSoft,
          borderRadius: AppRadii.borderSm,
        ),
        child: Row(
          children: [
            Icon(
              Icons.campaign_outlined,
              size: AppSpacing.iconSm,
              color: AppColors.gold,
            ),
            const SizedBox(width: AppSpacing.xxs),
            Expanded(
              child: Text(
                isWorker
                    ? '회원가입 무료 · 지원 무료 · 수수료 0% — 가입은 자유, 지원할 때 전화번호·공종·등급만 입력하면 됩니다'
                    : '회원가입 무료 · 구인글 등록 무료 · 수수료 0% — 지금 바로 공고를 올려 보세요',
                style: textTheme.labelSmall!.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 마감·지난 공고 — 업체 구인 탭 맨 아래. 접어 두었다가 펼쳐 봅니다.
/// (날짜가 지난 공고가 활성 목록에 섞이지 않게 하되, 이력은 남깁니다 — 검수 10)
class _ArchivedJobsSection extends StatelessWidget {
  const _ArchivedJobsSection({
    required this.jobs,
    required this.applications,
    required this.onOpenApplicants,
  });

  final List<JobPostingMock> jobs;
  final List<JobApplication> applications;
  final ValueChanged<JobPostingMock> onOpenApplicants;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              key: const ValueKey('archived-jobs-section'),
              // 행 위아래 여유 — 맨 아래 행의 우측 화살표가 FAB에 닿지 않게 하고
              // 누르기 쉬운 높이를 둡니다 (2026-12-19 재검수 5).
              tilePadding: const EdgeInsets.symmetric(
                vertical: AppSpacing.xs,
                horizontal: AppSpacing.xxs,
              ),
              childrenPadding: EdgeInsets.zero,
              title: Text(
                '마감·지난 공고 ${jobs.length}건',
                style: textTheme.titleSmall,
              ),
              subtitle: Text(
                '근무일이 지난 공고는 자동으로 마감됩니다. 누르면 지원자를 다시 봅니다.',
                style: textTheme.labelSmall!.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              children: [
                for (final job in jobs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Opacity(
                      opacity: 0.72,
                      child: JobCard(
                        job: job,
                        expanded: false,
                        onToggle: () => onOpenApplicants(job),
                        showApply: false,
                        // 카드 `지원자 N명`을 지원자 관리·내 구인 현황과 같은 셈으로
                        // 맞춥니다 (2026-12-19 조민2 — 지원자 0명 불일치 수정).
                        applicantCount: JobApplicantCounts.of(
                          job.id,
                          applications,
                        ).total,
                        supportCountOverride: JobApplicantCounts.of(
                          job.id,
                          applications,
                        ).total,
                        onOpenApplicants: () => onOpenApplicants(job),
                      ),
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
