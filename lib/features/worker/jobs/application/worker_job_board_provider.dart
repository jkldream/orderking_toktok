import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/worker/jobs/application/worker_job_status.dart';

export 'package:order_king/features/worker/jobs/application/worker_job_status.dart';

/// 기술자 **내 일감 현황** — 지원·계약·공고를 4단계로 묶은 목록 (스펙 3.1).
///
/// 지원·입금 확인·채용은 모두 [applicationsProvider]·[contractsProvider]에서
/// 바뀌므로, 어느 화면에서 누르든 이 목록이 **즉시** 따라 바뀝니다.
/// (내 스케줄 월 달력도 같은 계약을 봅니다 — 양방향 동기화)
///
/// 품수·금액·일수는 **업체 현장과 품수 조정 장부까지 함께** 읽어 계산합니다.
/// 그래야 업체가 현장명을 바꾸거나 0.5품·0품으로 고친 날이 내 일감 현황과
/// 내 스케줄에 **같은 숫자**로 보입니다 (2026-12-18 기술자 2차 검수 2).
final workerJobBoardProvider = Provider<WorkerJobBoard>((ref) {
  return buildWorkerJobBoard(
    applications: ref.watch(applicationsProvider),
    contracts: ref.watch(contractsProvider),
    jobs: ref.watch(jobBoardJobsProvider),
    sites: ref.watch(employerSitesProvider).sites,
    poomValues: ref.watch(poomLedgerProvider).values,
    today: DateTime.now(),
  );
});

/// 지금 보고 있는 단계 — null이면 '손이 필요한 단계'를 스스로 고릅니다.
final workerJobStageProvider = StateProvider<WorkerJobStage?>((ref) => null);
