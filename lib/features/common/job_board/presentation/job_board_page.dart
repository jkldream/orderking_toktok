import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/common/job_board/presentation/widgets/site_comment_section.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/job_card.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';
import 'package:order_king/shared/widgets/ok_filter_bar.dart';
import 'package:order_king/shared/widgets/ok_section_header.dart';

/// 공통 모드 — 구인공고 (목업 + 필터/아코디언 상호작용)
class JobBoardPage extends ConsumerWidget {
  const JobBoardPage({super.key, this.readOnly = false});

  /// 관리자 열람용 — 필터바와 지원하기 버튼을 숨깁니다.
  final bool readOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(jobBoardFilterProvider);
    final jobs = ref.watch(filteredJobsProvider);
    final expandedId = ref.watch(expandedJobIdProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!readOnly)
          OkFilterBar(
            filter: filter,
            tradeOptions: Mocks.tradeOptions,
            regionOptions: Mocks.regionOptions,
            onChanged: (next) =>
                ref.read(jobBoardFilterProvider.notifier).update(next),
          ),
        OkSectionHeader(
          title: '구인공고 ${jobs.length}건',
          actionLabel: !readOnly &&
                  (filter.trade != null || filter.region != null)
              ? '필터 초기화'
              : null,
          onAction: () => ref
              .read(jobBoardFilterProvider.notifier)
              .update(const JobBoardFilter()),
        ),
        Expanded(
          child: jobs.isEmpty
              ? OkEmptyState(
                  message: '조건에 맞는 구인공고가 없습니다.\n필터를 바꿔 보세요.',
                  actionLabel: '필터 초기화',
                  onAction: () => ref
                      .read(jobBoardFilterProvider.notifier)
                      .update(const JobBoardFilter()),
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
                    return JobCard(
                      job: job,
                      expanded: expanded,
                      onToggle: () {
                        ref.read(expandedJobIdProvider.notifier).state =
                            expanded ? null : job.id;
                      },
                      onApply: readOnly
                          ? null
                          : () {
                              final message = applyToJobPending(job.id);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(message)),
                              );
                            },
                      showApply: !readOnly,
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
}
