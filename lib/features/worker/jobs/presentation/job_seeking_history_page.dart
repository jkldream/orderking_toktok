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
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/providers/nav_provider.dart';
import 'package:order_king/shared/widgets/ok_chip.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';

/// 기술자 — **내 지원 현황**.
///
/// 일감 탭 맨 위 '내 지원 현황' 줄로 들어오고, '체결 요청' 알림을 누르면
/// 그 공고 카드가 강조된 채로 이 화면이 바로 열립니다.
/// 공고 제목·업체명·공종·일당·기간·상태 배지·지원한 날을 상태별로 묶어 보여 주고,
/// '확정'은 일감이 잡힌 것이라 그 공고의 **시작일 한 줄**을 붙입니다.
///
/// - '제안 받음'(체결 요청) 카드는 금색 테두리 + 배지로 강조하고
///   **「체결하기」 / 「거절」** 두 버튼을 줍니다.
/// - '체결하기'를 누른 **그 순간** 정원을 다시 세어 판정합니다.
///   자리가 있으면 확정(계약·스케줄 배치) · 이미 찼으면 '이미 체결된 건입니다'.
///   제안 받은 지 얼마나 지났는지는 보지 않습니다.
/// - 지원 취소는 '지원'에서만 됩니다. (확정·거절·만료는 되돌리지 않습니다)
class JobSeekingHistoryPage extends ConsumerWidget {
  const JobSeekingHistoryPage({super.key, this.highlightJobId = ''});

  /// 알림에서 들어올 때 강조할 공고 — 그 '제안 받음' 카드를 금색으로 폅니다.
  final String highlightJobId;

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

    final canceled = ref
        .read(applicationsProvider.notifier)
        .cancel(application.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(canceled ? '지원을 취소했습니다.' : '이미 확정된 지원은 취소할 수 없습니다.'),
      ),
    );
  }

  /// '체결하기'(YES) — 누른 순간의 남은 자리로 판정합니다.
  Future<void> _accept(
    BuildContext context,
    WidgetRef ref,
    JobApplication application,
    JobPostingMock job,
  ) async {
    final outcome = ref
        .read(applicationsProvider.notifier)
        .acceptOffer(application.id);
    if (!context.mounted) return;

    switch (outcome) {
      case OfferAcceptOutcome.confirmed:
        await _showResultDialog(
          context,
          title: '체결되었습니다',
          message:
              '${job.siteName}\n'
              '${_startLine(job.workStartDate)} · 일당 ${MoneyFormat.won(job.dailyWage)}\n'
              '내 스케줄에 올렸습니다.',
          accent: AppColors.success,
          icon: Icons.task_alt_rounded,
        );
      case OfferAcceptOutcome.alreadyFilled:
        await _showResultDialog(
          context,
          title: '이미 체결된 건입니다',
          message:
              '${job.siteName}\n'
              '다른 지원자가 먼저 자리를 가져갔습니다.\n다른 일감을 확인해 보세요.',
          accent: AppColors.warning,
          icon: Icons.block_rounded,
        );
      case OfferAcceptOutcome.notOfferable:
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('이미 정리된 제안입니다.')));
      case OfferAcceptOutcome.jobMissing:
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('공고를 찾을 수 없습니다.')));
    }
  }

  /// '거절' — 답을 빨리 받으려고 둔 길입니다.
  Future<void> _decline(
    BuildContext context,
    WidgetRef ref,
    JobApplication application,
    JobPostingMock job,
  ) async {
    final ok = await showApplicationConfirmSheet(
      context,
      title: '체결 제안 거절',
      message:
          '${job.siteName} 체결 제안을 거절할까요?\n'
          '업체는 다른 지원자에게 제안합니다.',
      confirmLabel: '거절',
      confirmColor: AppColors.error,
    );
    if (!ok || !context.mounted) return;

    final outcome = ref
        .read(applicationsProvider.notifier)
        .declineOffer(application.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          outcome == OfferDeclineOutcome.declined
              ? '제안을 거절했습니다.'
              : '이미 정리된 제안입니다.',
        ),
      ),
    );
  }

  Future<void> _showResultDialog(
    BuildContext context, {
    required String title,
    required String message,
    required Color accent,
    required IconData icon,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final textTheme = Theme.of(dialogContext).textTheme;
        return AlertDialog(
          backgroundColor: AppColors.navySurface,
          shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
          icon: Icon(icon, color: accent, size: AppSpacing.xl),
          title: Text(
            title,
            textAlign: TextAlign.center,
            style: textTheme.titleMedium!.copyWith(
              color: accent,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Text(
            message,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('확인'),
            ),
          ],
        );
      },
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
      final byStatus = a.application.status.groupOrder.compareTo(
        b.application.status.groupOrder,
      );
      if (byStatus != 0) return byStatus;
      return b.application.appliedAt.compareTo(a.application.appliedAt);
    });

    final hired = rows.where((r) => r.application.status.isHired).length;
    final offers = rows
        .where((r) => r.application.status == ApplicationStatus.offered)
        .length;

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
          ? OkEmptyState(
              message: '아직 지원한 공고가 없습니다.',
              hint: '일감 탭에서 공고를 열고 [지원하기]를 누르면\n여기서 상태(지원·제안·확정)를 볼 수 있습니다.',
              icon: Icons.assignment_turned_in_outlined,
              actionLabel: '일감 둘러보기',
              onAction: () {
                // 일감 탭으로 돌아갑니다. (모드에 따라 자리 번호가 다름)
                final menus = homeMenusFor(ref.read(modeProvider));
                final index = menus.indexWhere((m) => m.id == 'jobs');
                ref
                    .read(navIndexProvider.notifier)
                    .select(index < 0 ? 0 : index);
                Navigator.of(context).maybePop();
              },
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
                if (offers > 0) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    '체결 요청 $offers건 · 자리가 남아 있는 동안 먼저 수락한 사람이 확정됩니다',
                    style: textTheme.labelMedium!.copyWith(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                for (final row in rows) ...[
                  _ApplicationTile(
                    application: row.application,
                    job: row.job,
                    highlighted:
                        highlightJobId.isNotEmpty &&
                        row.application.jobId == highlightJobId &&
                        row.application.status == ApplicationStatus.offered,
                    onAccept:
                        row.application.status == ApplicationStatus.offered
                        ? () => _accept(context, ref, row.application, row.job)
                        : null,
                    onDecline:
                        row.application.status == ApplicationStatus.offered
                        ? () => _decline(context, ref, row.application, row.job)
                        : null,
                    onCancel:
                        row.application.status == ApplicationStatus.applied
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
    this.highlighted = false,
    this.onAccept,
    this.onDecline,
    this.onCancel,
  });

  final JobApplication application;
  final JobPostingMock job;

  /// 알림에서 들어온 그 '제안 받음' 카드인가.
  final bool highlighted;

  final VoidCallback? onAccept;
  final VoidCallback? onDecline;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hired = application.status.isHired;
    final offered = application.status == ApplicationStatus.offered;
    final expired = application.status == ApplicationStatus.expired;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: highlighted ? AppColors.navyElevated : AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(
          color: highlighted
              ? AppColors.gold
              : hired
              ? AppColors.success
              : offered
              ? AppColors.info.withValues(alpha: 0.6)
              : AppColors.divider,
          width: highlighted ? AppSpacing.hairline : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ApplicationStatusChip(status: application.status),
              if (highlighted) ...[
                const SizedBox(width: AppSpacing.xxs),
                OkChip(label: '체결 요청', color: AppColors.gold),
              ],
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
          if (offered) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              '업체가 체결을 요청했습니다 · 자리가 남아 있는 동안 먼저 수락한 사람이 확정됩니다',
              style: textTheme.labelMedium!.copyWith(
                color: AppColors.gold,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: onAccept,
                    child: const Text('체결하기'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onDecline,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                    ),
                    child: const Text('거절'),
                  ),
                ),
              ],
            ),
          ],
          if (expired) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              '만료 · ${application.expireReason?.label ?? '모집 마감'}',
              style: textTheme.labelMedium!.copyWith(
                color: AppColors.textSecondary,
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
