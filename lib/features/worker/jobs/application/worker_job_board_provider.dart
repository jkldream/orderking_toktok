import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/worker/jobs/application/worker_job_status.dart';

export 'package:order_king/features/worker/jobs/application/worker_job_status.dart';

/// 기술자 **내 일감 현황** — 지원·계약·공고를 4단계로 묶은 목록 (스펙 3.1).
///
/// 지원·입금 확인·채용은 모두 [applicationsProvider]·[contractsProvider]에서
/// 바뀌므로, 어느 화면에서 누르든 이 목록이 **즉시** 따라 바뀝니다.
/// (내 스케줄 월 달력도 같은 계약을 봅니다 — 양방향 동기화)
final workerJobBoardProvider = Provider<WorkerJobBoard>((ref) {
  return buildWorkerJobBoard(
    applications: ref.watch(applicationsProvider),
    contracts: ref.watch(contractsProvider),
    jobs: ref.watch(jobBoardJobsProvider),
    today: DateTime.now(),
  );
});

/// 지금 보고 있는 단계 — null이면 '손이 필요한 단계'를 스스로 고릅니다.
final workerJobStageProvider = StateProvider<WorkerJobStage?>((ref) => null);
