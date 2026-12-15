import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/applications/presentation/widgets/application_confirm_sheet.dart';
import 'package:order_king/features/common/applications/presentation/widgets/application_status_chip.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';

/// 기술자 — **내 지원 현황**.
///
/// 일감 탭 맨 위 '내 지원 현황' 줄로 들어옵니다.
/// 공고 제목·업체명·공종·일당·기간·상태 배지·지원한 날을 상태별로 묶어 보여 주고,
/// '확정'은 일감이 잡힌 것이라 그 공고의 **시작일 한 줄**을 붙입니다.
///
/// 지원 취소는 '지원'·'제안 받음'에서만 됩니다. (확정·거절은 되돌리지 않습니다)
class JobSeekingHistoryPage extends ConsumerWidget {
  const JobSeekingHistoryPage({super.key});

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  static String _md(DateTime d) => '${d.month}/${d.day}';

  static String _startLine(DateTime d) =>
      '${_md(d)}(${_weekdays[d.weekday - 1]}) 시작';

  Future<void> _cancel(
    BuildContext context,
    WidgetRef ref,
    JobApplication application,
    String siteName,
  ) async {
    final ok = await showApplicationConfirmSheet(
      context,
      title: '지원 취소',
      message: '"$siteName" 지원을 취소할까요?\n업체 지원자 목록에서도 빠집니다.',
      confirmLabel: '지원 취소',
      confirmColor: AppColors.error,
    );
    if (!ok || !context.mounted) return;

    final canceled =
        ref.read(applicationsProvider.notifier).cancel(application.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(canceled ? '지원을 취소했습니다.' : '이미 확정된 지원은 취소할 수 없습니다.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final applications = ref.watch(applicationsProvider);
    final jobs = ref.watch(jobBoardJobsProvider);

    // 공고가 사라진 지원은 그리지 않습니다.
    final rows = <({JobApplication application, JobPostingMock job})>[];
    for (final application in applications) {
      for (final job in jobs) {
        if (job.id == application.jobId) {
          rows.add((application: application, job: job));
          break;
        }
      }
    }
    rows.sort((a, b) {
      final byStatus = a.application.status.groupOrder
          .compareTo(b.application.status.groupOrder);
      if (byStatus != 0) return byStatus;
      return b.application.appliedAt.compareTo(a.application.appliedAt);
    });

    final hired =
        rows.where((r) => r.application.status.isHired).length;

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
        title: const Text('내 지원 현황'),
      ),
      body: rows.isEmpty
          ? const OkEmptyState(
              message: '아직 지원한 공고가 없습니다.\n일감 탭에서 공고를 열고 지원해 보세요.',
              icon: Icons.assignment_turned_in_outlined,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xxl,
              ),
              children: [
                Text(
                  '지원 ${rows.length}건 · 확정 $hired건',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final row in rows) ...[
                  _ApplicationTile(
                    application: row.application,
                    job: row.job,
                    onCancel: row.application.status.isOpen
                        ? () => _cancel(
                              context,
                              ref,
                              row.application,
                              row.job.siteName,
                            )
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
              ],
            ),
    );
  }
}

class _ApplicationTile extends StatelessWidget {
  const _ApplicationTile({
    required this.application,
    required this.job,
    this.onCancel,
  });

  final JobApplication application;
  final JobPostingMock job;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hired = application.status.isHired;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(
          color: hired ? AppColors.success : AppColors.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ApplicationStatusChip(status: application.status),
              const Spacer(),
              Text(
                '지원 ${JobSeekingHistoryPage._md(application.appliedAt)}',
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
            '${job.employer.nickname} · ${application.trade} · '
            '일당 ${MoneyFormat.won(job.dailyWage)}',
            style: textTheme.bodySmall,
          ),
          Text(
            '기간 ${JobSeekingHistoryPage._md(job.workStartDate)}'
            ' ~ ${JobSeekingHistoryPage._md(job.workEndDate)}',
            style: textTheme.bodySmall,
          ),
          if (hired) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              '확정 · ${JobSeekingHistoryPage._startLine(job.workStartDate)} · '
              '${job.region}',
              style: textTheme.labelMedium!.copyWith(
                color: AppColors.success,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (onCancel != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onCancel,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  minimumSize: const Size(0, 40),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('지원 취소'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
