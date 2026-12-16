import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/common/job_board/presentation/widgets/site_comment_section.dart';
import 'package:order_king/features/employer/job_register/presentation/widgets/urgent_job_sheet.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/widgets/job_card.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';
import 'package:order_king/shared/widgets/ok_filter_bar.dart';
import 'package:order_king/shared/widgets/ok_section_header.dart';

/// 공통 모드 — 구인공고 (목업 + 필터/아코디언 상호작용)
///
/// - 기술자 모드(일감): 카드의 '지원하기'가 **실제 지원을 남기고**,
///   맨 위 '내 지원 현황' 줄에서 내가 낸 지원을 봅니다.
/// - 업체 모드(구인): 카드에 '지원자 N명'이 붙어 지원자 관리로 들어갑니다.
///   (업체는 자기 공고에 지원하지 않으므로 '지원하기'는 없습니다)
class JobBoardPage extends ConsumerWidget {
  const JobBoardPage({super.key, this.readOnly = false});

  /// 관리자 열람용 — 필터바·지원하기·지원자 버튼을 숨깁니다.
  final bool readOnly;

  /// 30초 급구 — 현장 등록 없이 바로 공고를 올립니다 (스펙 1.1)
  Future<void> _openUrgent(BuildContext context, WidgetRef ref) async {
    final job = await UrgentJobSheet.show(context);
    if (job == null || !context.mounted) return;
    ref.read(jobBoardJobsProvider.notifier).addJob(job);
    ref.read(expandedJobIdProvider.notifier).state = job.id;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('급구 공고를 올렸습니다: ${job.siteName}')));
  }

  void _apply(BuildContext context, WidgetRef ref, JobPostingMock job) {
    final outcome = ref.read(applicationsProvider.notifier).apply(job);
    final message = switch (outcome) {
      ApplyOutcome.applied => '지원했습니다 · 내 지원 현황에서 확인할 수 있습니다',
      ApplyOutcome.alreadyApplied => '이미 지원한 공고입니다',
      ApplyOutcome.full => '정원이 차서 지원할 수 없습니다',
    };
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// `⋯ > 신고` — 사유를 고른 뒤 확인 다이얼로그에서 [신고 접수]를 눌러야
  /// 실제로 접수됩니다. 메뉴 선택 한 번으로 바로 접수되지 않습니다.
  Future<void> _confirmReport(
    BuildContext context,
    WidgetRef ref,
    JobPostingMock job,
    String reason,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('신고 접수'),
        content: Text(
          '${job.siteName} 공고를\n'
          '「$reason」 사유로 신고할까요?\n'
          '신고 내용은 운영자에게 전달됩니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('신고 접수'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final now = DateTime.now();
    ref
        .read(jobReportsProvider.notifier)
        .add(
          JobReport(
            id: 'report-${now.microsecondsSinceEpoch}',
            jobId: job.id,
            jobTitle: job.siteName,
            reason: reason,
            reportedAt: now,
          ),
        );
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('신고가 접수되었습니다 · $reason')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(jobBoardFilterProvider);
    final jobs = ref.watch(filteredJobsProvider);
    final expandedId = ref.watch(expandedJobIdProvider);
    final mode = ref.watch(modeProvider);
    final applications = ref.watch(applicationsProvider);

    final isWorker = mode == AppMode.worker;
    final canApply = !readOnly && isWorker;
    final isEmployer = !readOnly && !isWorker;
    final hasFilter = filter.trade != null || filter.region != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 업체 — 30초 급구 진입 (스펙 1.1·2.2: 구인 탭 상단)
        if (isEmployer) _UrgentEntry(onTap: () => _openUrgent(context, ref)),
        // 기술자 — 내가 낸 지원으로 가는 줄 (탭 구성은 그대로, 진입점만 더합니다)
        if (canApply) _MyApplicationsBar(applications: applications),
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
            order: ref.watch(jobSortOrderProvider),
            onChanged: (order) =>
                ref.read(jobSortOrderProvider.notifier).select(order),
          ),
        OkSectionHeader(
          title: '구인공고 ${jobs.length}건',
          actionLabel:
              !readOnly && (filter.trade != null || filter.region != null)
              ? '필터 초기화'
              : null,
          onAction: () => ref
              .read(jobBoardFilterProvider.notifier)
              .update(const JobBoardFilter()),
        ),
        Expanded(
          child: jobs.isEmpty
              ? _emptyJobs(
                  context,
                  ref,
                  isWorker: isWorker,
                  hasFilter: hasFilter,
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.xxl,
                  ),
                  itemCount: jobs.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final job = jobs[index];
                    final expanded = expandedId == job.id;
                    final jobApplications = applications
                        .where((a) => a.jobId == job.id)
                        .toList();
                    return JobCard(
                      job: job,
                      expanded: expanded,
                      onToggle: () {
                        ref.read(expandedJobIdProvider.notifier).state =
                            expanded ? null : job.id;
                      },
                      onApply: canApply
                          ? () => _apply(context, ref, job)
                          : null,
                      showApply: canApply,
                      applied: canApply && jobApplications.isNotEmpty,
                      // 카드의 '지원 N'도 실제 지원 건수로 — 지원하면 바로 늘어납니다.
                      supportCountOverride: readOnly
                          ? null
                          : jobApplications.length,
                      applicantCount: isEmployer
                          ? jobApplications.length
                          : null,
                      onOpenApplicants: isEmployer
                          ? () => context.push('/jobs/${job.id}/applicants')
                          : null,
                      onReport: readOnly
                          ? null
                          : (reason) =>
                                _confirmReport(context, ref, job, reason),
                      // 관리자 읽기 전용에서는 '현장 한마디' 입력도 숨긴다.
                      afterApply: expanded && !readOnly
                          ? SiteCommentSection(jobId: job.id)
                          : null,
                    );
                  },
                ),
        ),
      ],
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
        hint: '공종이나 지역 필터를 바꿔 보세요.',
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
            '내 지원 현황은 상단 줄에서 언제든 볼 수 있습니다.',
        icon: Icons.work_outline_rounded,
      );
    }

    return OkEmptyState(
      message: '아직 쓴 구인공고가 없습니다.',
      hint: '첫 구인글을 쓰면 기술자에게 보이고, 지원자가 여기로 모입니다.',
      icon: Icons.post_add_rounded,
      actionLabel: '구인글 쓰기',
      onAction: () => context.push('/jobs/register'),
    );
  }
}

/// 업체 구인 탭 맨 위 — 30초 급구 진입.
class _UrgentEntry extends StatelessWidget {
  const _UrgentEntry({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        0,
      ),
      child: Material(
        color: AppColors.gold.withValues(alpha: 0.14),
        borderRadius: AppRadii.borderMd,
        child: InkWell(
          borderRadius: AppRadii.borderMd,
          onTap: onTap,
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            decoration: BoxDecoration(
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Icon(Icons.bolt_rounded, color: AppColors.gold, size: 22),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('30초 급구', style: textTheme.titleSmall),
                      Text('현장 세팅 없이 바로 사람 부르기', style: textTheme.labelSmall),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 정렬 — 기본은 근무 시작일 가까운 순, 최신순은 옵션 (스펙 1.1)
class _SortBar extends StatelessWidget {
  const _SortBar({required this.order, required this.onChanged});

  final JobSortOrder order;
  final ValueChanged<JobSortOrder> onChanged;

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
              child: ChoiceChip(
                label: Text(value.label),
                selected: order == value,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => onChanged(value),
              ),
            ),
        ],
      ),
    );
  }
}

/// 기술자 일감 맨 위 — 내 지원 현황으로 가는 줄.
class _MyApplicationsBar extends StatelessWidget {
  const _MyApplicationsBar({required this.applications});

  final List<JobApplication> applications;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hired = applications.where((a) => a.status.isHired).length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        0,
      ),
      child: Material(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        child: InkWell(
          borderRadius: AppRadii.borderMd,
          onTap: () => context.push('/jobs/my-applications'),
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            decoration: BoxDecoration(
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.assignment_turned_in_outlined,
                  size: 20,
                  color: AppColors.gold,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    '내 지원 현황',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall,
                  ),
                ),
                Text(
                  applications.isEmpty
                      ? '아직 지원 없음'
                      : '지원 ${applications.length} · 확정 $hired',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(width: AppSpacing.xxs),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
