import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/applications/presentation/widgets/application_confirm_sheet.dart';
import 'package:order_king/features/common/applications/presentation/widgets/application_status_chip.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/ok_chip.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';
import 'package:url_launcher/url_launcher.dart';

/// 업체 — **지원자 관리**.
///
/// 업체 모드 '구인' 탭의 공고 카드 '지원자 N명'으로 들어옵니다.
/// 지원자 카드에는 이름·공종·등급(내 장부에 있으면 A/B/C)·함께 일한 횟수·
/// 한 줄 소개·지원한 시각이 뜨고, **전화번호는 찍지 않습니다** — '전화' 버튼만.
///
/// - 채용: 그 지원이 '확정'이 되고 계약이 생겨 업체 스케줄의 그 현장·날짜에
///   그 기술자가 배치됩니다. 정원이 차면 남은 지원은 '만료'로 내려갑니다.
/// - 거절: 확인 시트 한 번.
class ApplicantManagementPage extends ConsumerWidget {
  const ApplicantManagementPage({super.key, required this.jobId});

  final String jobId;

  static String _md(DateTime d) => '${d.month}/${d.day}';

  static String _two(int v) => v.toString().padLeft(2, '0');

  static String _appliedAt(DateTime d) =>
      '${_md(d)} ${_two(d.hour)}:${_two(d.minute)}';

  Future<void> _dial(String phone) async {
    final digits = phone.replaceAll(RegExp('[^0-9+]'), '');
    if (digits.isEmpty) return;
    try {
      await launchUrl(Uri(scheme: 'tel', path: digits));
    } catch (_) {
      // 걸 수 없는 환경(웹 미리보기 등)에서는 아무 일도 하지 않습니다.
    }
  }

  void _hire(BuildContext context, WidgetRef ref, JobApplication application) {
    final outcome =
        ref.read(applicationsProvider.notifier).hire(application.id);
    final message = switch (outcome) {
      HireOutcome.hired => '채용했습니다 · 스케줄에 이 기술자를 배치했습니다',
      HireOutcome.full => '정원이 이미 찼습니다',
      HireOutcome.notHireable => '이미 정리된 지원입니다',
      HireOutcome.jobMissing => '공고를 찾을 수 없습니다',
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _reject(
    BuildContext context,
    WidgetRef ref,
    JobApplication application,
  ) async {
    final ok = await showApplicationConfirmSheet(
      context,
      title: '지원 거절',
      message: '${application.workerName} 님의 지원을 거절할까요?\n'
          '지원자에게 거절 알림이 남습니다.',
      confirmLabel: '거절',
      confirmColor: AppColors.error,
    );
    if (!ok || !context.mounted) return;

    ref.read(applicationsProvider.notifier).reject(application.id);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('지원을 거절했습니다.')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final jobs = ref.watch(jobBoardJobsProvider);
    JobPostingMock? job;
    for (final candidate in jobs) {
      if (candidate.id == jobId) {
        job = candidate;
        break;
      }
    }

    final applications = ref
        .watch(applicationsProvider)
        .where((a) => a.jobId == jobId)
        .toList()
      ..sort((a, b) => b.appliedAt.compareTo(a.appliedAt));
    final hired = applications.where((a) => a.status.isHired).length;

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
                      const SizedBox(height: AppSpacing.hairline),
                      Text(
                        '${job.tradeName} · ${job.skillLevel.label} · '
                        '일당 ${MoneyFormat.won(job.dailyWage)}',
                        style: textTheme.bodySmall,
                      ),
                      Text(
                        '기간 ${_md(job.workStartDate)} ~ ${_md(job.workEndDate)}'
                        ' · 모집 ${job.headcount}명',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '지원 ${applications.length}명 · 확정 $hired명',
                        style: textTheme.labelMedium!.copyWith(
                          color: hired > 0 ? AppColors.success : AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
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
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.sm,
                            AppSpacing.md,
                            AppSpacing.xxl,
                          ),
                          itemCount: applications.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.xs),
                          itemBuilder: (context, index) {
                            final application = applications[index];
                            return _ApplicantCard(
                              application: application,
                              onCall: application.phone.isEmpty
                                  ? null
                                  : () => _dial(application.phone),
                              onHire: application.status.isOpen
                                  ? () => _hire(context, ref, application)
                                  : null,
                              onReject: application.status.isOpen
                                  ? () => _reject(context, ref, application)
                                  : null,
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

class _ApplicantCard extends StatelessWidget {
  const _ApplicantCard({
    required this.application,
    this.onCall,
    this.onHire,
    this.onReject,
  });

  final JobApplication application;
  final VoidCallback? onCall;
  final VoidCallback? onHire;
  final VoidCallback? onReject;

  Color _gradeColor(DirectoryGrade grade) => switch (grade) {
        DirectoryGrade.ace => AppColors.success,
        DirectoryGrade.reserve => AppColors.info,
        DirectoryGrade.normal => AppColors.textSecondary,
      };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // 내 장부(업체 인맥 → 기술자 인맥)에 있으면 등급과 함께 일한 횟수를 붙입니다.
    final ledger = Mocks.contactByName(application.workerName);
    final gradeColor = ledger == null ? null : _gradeColor(ledger.grade);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(
          color: application.status.isHired
              ? AppColors.success
              : AppColors.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: (gradeColor ?? AppColors.gold).withValues(alpha: 0.18),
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
                        if (ledger != null)
                          OkChip(
                            label: '${ledger.grade.label} ${ledger.grade.code}',
                            color: gradeColor,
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
              ApplicationStatusChip(status: application.status),
            ],
          ),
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
              // 연락처는 숫자로 찍지 않고 이 버튼 하나로만 겁니다.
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
          if (application.status.isHired) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '채용 확정 · 스케줄의 이 현장에 배치했습니다',
              style: textTheme.labelMedium!.copyWith(
                color: AppColors.success,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (onHire != null && onReject != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onReject,
                    child: const Text('거절'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onHire,
                    child: const Text('채용'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
