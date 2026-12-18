import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/worker/jobs/application/worker_job_status.dart';
import 'package:order_king/features/worker/team/application/team_role_provider.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';

export 'package:order_king/features/worker/jobs/application/worker_job_status.dart';

/// 기술자 **개인 구인구직** — 개인으로 지원·체결한 건만 4단계로 묶은 목록.
///
/// 지원·입금 확인·채용은 모두 [applicationsProvider]·[contractsProvider]에서
/// 바뀌므로, 어느 화면에서 누르든 이 목록이 **즉시** 따라 바뀝니다.
/// (내 스케줄 월 달력도 같은 계약을 봅니다 — 양방향 동기화)
///
/// 팀으로 구하는 공고(`recruitAsTeam`)에서 생긴 지원·계약은 여기 섞지 않고
/// [workerTeamJobBoardProvider]로 보냅니다 (2026-12-19 `구인구직` 개인·팀 분리).
///
/// 품수·금액·일수는 **업체 현장과 품수 조정 장부까지 함께** 읽어 계산합니다.
/// 그래야 업체가 현장명을 바꾸거나 0.5품·0품으로 고친 날이 구인구직과
/// 내 스케줄에 **같은 숫자**로 보입니다 (2026-12-18 기술자 2차 검수 2).
final workerJobBoardProvider = Provider<WorkerJobBoard>((ref) {
  return buildWorkerJobBoard(
    applications: ref.watch(applicationsProvider),
    contracts: ref.watch(contractsProvider),
    jobs: ref.watch(jobBoardJobsProvider),
    sites: ref.watch(employerSitesProvider).sites,
    poomValues: ref.watch(poomLedgerProvider).values,
    today: DateTime.now(),
    scope: JobSeekingScope.personal,
  );
});

/// 기술자 **팀 구인구직** — 우리 팀으로 지원·체결한 공고와 팀 계약 현황만.
///
/// 팀 공고 지원(`teamJobsProvider`) · 팀 계약(`teamCalendarProvider.contracts`) ·
/// 팀 정산 확인 단계(`teamSettlementProvider`)를 개인과 같은 4단계로 묶습니다.
/// 팀원 화면이면 단가·총액을 가립니다 (스펙 3.3 공유 비대칭).
final workerTeamJobBoardProvider = Provider<WorkerJobBoard>((ref) {
  final role = ref.watch(workerTeamRoleProvider);
  return buildWorkerTeamJobBoard(
    applications: ref.watch(applicationsProvider),
    contracts: ref.watch(contractsProvider),
    jobs: ref.watch(jobBoardJobsProvider),
    sites: ref.watch(employerSitesProvider).sites,
    poomValues: ref.watch(poomLedgerProvider).values,
    teamJobs: ref.watch(teamJobsProvider),
    teamContracts: ref.watch(teamCalendarProvider).contracts,
    teamMembers: ref.watch(teamSettlementProvider),
    today: DateTime.now(),
    hideAmounts: role == WorkerTeamRole.member,
  );
});

/// 지금 보고 있는 단계 — null이면 '손이 필요한 단계'를 스스로 고릅니다.
final workerJobStageProvider = StateProvider<WorkerJobStage?>((ref) => null);
