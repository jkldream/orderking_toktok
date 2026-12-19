import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// **공고 복제** — 구인 `⋯ > 공고 복제` (2026-12-19 v1 기능).
///
/// 기존 공고의 조건을 그대로 불러와 날짜만 바꿔 새 공고로 다시 올립니다.
/// (원 공고는 그대로 두고 새 공고가 하나 더 생깁니다)
Future<void> openJobDuplicate(
  BuildContext context,
  WidgetRef ref,
  JobPostingMock job,
) async {
  ref.read(jobRegistrationPrefillProvider.notifier).state =
      JobPrefillData.fromJob(job);
  await context.push('/jobs/register');
}

/// **공고 수정 · 마감 후 재게시** (스펙 1.1, 2026-12-19 팀장 확정).
///
/// 내 업체가 올린 **모집 중** 공고의 `⋯ > 공고 수정`에서 부릅니다.
///
/// - **지원자 0명**: 기존 조건(현장·공종·날짜·등급·일당·메모 등)을 그대로 채운
///   `JobRegistrationPage`(수정 모드)로 가서 같은 공고를 업데이트합니다.
/// - **지원자 1명 이상**: 핵심 조건을 바로 고칠 수 없으므로 안내 다이얼로그를
///   띄웁니다. `[마감하고 새로 올리기]`를 누르면 기존 공고를 **조용히 마감**
///   (지원자에게 별도 마감 알림을 보내지 않음 — 팀장 확정)하고, 같은 조건을
///   복사한 **새 공고 등록 화면**으로 이동합니다.
Future<void> openJobEditOrRepublish(
  BuildContext context,
  WidgetRef ref,
  JobPostingMock job, {
  required int applicantCount,
}) async {
  final prefill = ref.read(jobRegistrationPrefillProvider.notifier);

  if (applicantCount <= 0) {
    prefill.state = JobPrefillData.fromJob(job, editingJobId: job.id);
    await context.push('/jobs/register');
    return;
  }

  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('지원자가 있는 공고입니다'),
      content: Text(
        '지원자가 있어 조건을 바로 수정할 수 없습니다.\n'
        '기존 공고를 마감하고 같은 조건을 복사해 새 공고로 다시 올릴까요?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('취소'),
        ),
        TextButton(
          key: const Key('job-repost-confirm'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('마감하고 새로 올리기'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;

  // **조용히 마감** — closeJob은 상태만 바꾸고 알림을 보내지 않습니다.
  ref.read(jobBoardJobsProvider.notifier).closeJob(job.id);
  prefill.state = JobPrefillData.fromJob(job);
  await context.push('/jobs/register');
}
