import 'package:flutter/foundation.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/worker/dashboard/application/worker_shift_builder.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// **구인구직** 화면의 범위 — 개인 / 팀 (2026-12-19 확정).
///
/// - [personal]: **개인**으로 지원·체결·입금대기·완료한 건만 (`개인` 탭 → 구인구직)
/// - [team]: **우리 팀**으로 지원·체결·입금대기·완료한 건과 팀 계약 현황
///   (`팀` 탭 → 구인구직)
///
/// 버튼 라벨 `구인·구직 현황`과 같은 이름을 씁니다 (2026-12-19 재검수 8).
enum JobSeekingScope {
  personal('구인·구직 현황'),
  team('팀 구인·구직 현황');

  const JobSeekingScope(this.title);

  /// 화면 제목 — `구인·구직 현황` / `팀 구인·구직 현황`
  final String title;
}

/// 기술자 **구인구직**(구 내 일감 현황)의 네 단계 (스펙 3.1 확정).
///
/// `[지원·제안 | 체결확정 | 입금대기 | 완료]`
/// — 원본은 `applications`·`contracts`·`contract_days` 그대로 두고, 화면이 보는
/// 단계만 여기서 만듭니다 (DB의 조회 뷰 `post_view.stage`와 같은 구분).
enum WorkerJobStage {
  applied('지원·제안'),
  hired('체결확정'),
  paymentDue('입금대기'),
  done('완료');

  const WorkerJobStage(this.label);

  final String label;

  /// 계약의 정산 단계 → 내 일감 단계
  static WorkerJobStage fromSettlement(ContractSettlement settlement) =>
      switch (settlement) {
        ContractSettlement.scheduled => WorkerJobStage.hired,
        ContractSettlement.paymentDue => WorkerJobStage.paymentDue,
        ContractSettlement.done => WorkerJobStage.done,
        ContractSettlement.cancelled => WorkerJobStage.done,
      };
}

/// 내 일감 한 줄 — 지원 한 건 또는 체결 한 건.
///
/// 화면은 이 값만 그리고, 상태를 바꾸는 일은 [ApplicationsNotifier]가 합니다.
/// **공고가 마감·종료돼도 줄은 남습니다** — 지원·체결 당시 조건 스냅샷을 들고
/// 있기 때문입니다 (스펙 3.1).
@immutable
class WorkerJobRow {
  const WorkerJobRow({
    required this.stage,
    required this.id,
    required this.jobId,
    required this.siteName,
    required this.employerName,
    required this.trade,
    required this.region,
    required this.startDate,
    required this.endDate,
    required this.dailyWage,
    required this.techTier,
    this.applicationId,
    this.contractId,
    this.applicationStatus,
    this.settlement,
    this.snapshot,
    this.poom = 0,
    this.amount = 0,
    this.paidDays = 0,
    this.totalDays = 0,
    this.workDays = 0,
    this.paidAmount = 0,
    this.pendingAmount = 0,
    this.overdueDays = 0,
    this.claimState = UnpaidClaimState.none,
    this.canClaimUnpaid = false,
    this.employerPhone = '',
    this.jobClosed = false,
    this.jobStatusLabel = '',
    this.contractRound = 1,
    this.isTeam = false,
    this.teamLabel = '',
    this.teamNote = '',
    this.headcount = 0,
    this.hideMoney = false,
    this.payDueNote = '',
  });

  final WorkerJobStage stage;

  /// 목록 키 — 지원이면 지원 id, 체결이면 계약 id
  final String id;

  final String jobId;
  final String? applicationId;
  final String? contractId;

  /// 지원 당시(지원 줄) 또는 체결 당시(체결 줄) 공고 조건 스냅샷
  final JobConditionSnapshot? snapshot;

  final String siteName;
  final String employerName;

  /// 공종 — UI 명칭은 '공종' 하나로 통일합니다.
  final String trade;
  final String region;
  final DateTime startDate;
  final DateTime endDate;
  final int dailyWage;
  final String techTier;

  final ApplicationStatus? applicationStatus;
  final ContractSettlement? settlement;

  /// 계약 전 기간 누적 품수·금액 (체결 줄만) — 업체·팀장 조정 장부까지 반영한 값
  final double poom;
  final int amount;

  /// 입금 확인이 끝난 날 / 정산 대상 날 (0품 휴무일은 분모에서 빠집니다)
  final int paidDays;
  final int totalDays;

  /// 계약이 잡은 날 수 (0품 휴무일 포함) — '출역 N일'
  final int workDays;

  /// 입금 확인 완료 금액 / 아직 남은 금액
  final int paidAmount;
  final int pendingAmount;

  /// 지급 기한이 지난 날 수 (스펙 1.4 — **미지불이 확인된 건만**)
  final int overdueDays;

  /// 미입금 이의 제기 상태 — none / 3일 유예 / 미지불 (스펙 1.4, 2026-12-18)
  final UnpaidClaimState claimState;

  /// 지금 미입금 이의를 제기할 수 있나 — 기한이 지났고 확인·이의가 없을 때
  final bool canClaimUnpaid;

  /// 체결 뒤에만 채워집니다 (스펙 1.5)
  final String employerPhone;

  /// 공고가 마감됐거나 운영자가 내렸거나 사라졌나 — 스냅샷으로 계속 봅니다.
  final bool jobClosed;

  /// '공고 중' / '마감' / '정원 충족' / '공고 종료'
  final String jobStatusLabel;

  /// 계약 차수 — 원 계약은 1, 추가 계약(2차·3차…)은 2 이상
  final int contractRound;

  /// **팀 구인구직**의 줄인가 — `팀` 범위에서만 보입니다 (팀 계약·팀 공고).
  final bool isTeam;

  /// 팀 줄의 상태 배지 글자 — `체결확정 · 배치 전`·`입금대기`·`완료` 등
  final String teamLabel;

  /// 팀 줄의 한 줄 설명 — 계약 등급 구성·정산 확인 인원 등
  final String teamNote;

  /// 팀 공고·팀 계약의 인원 (팀 계약이면 등급별 인원 합)
  final int headcount;

  /// 팀원 화면 — 업체에서 받는 단가·총액은 가립니다 (스펙 3.3 공유 비대칭)
  final bool hideMoney;

  /// 지급 기한 안내 — `지급 기한이 3일 지났습니다` / `지급 기한이 오늘입니다` /
  /// `지급 기한이 2일 남았습니다` (기한 전). 기한이 없는 줄은 빈 문자열.
  final String payDueNote;

  bool get isAdditionalContract => contractRound > 1;

  bool get isContract => contractId != null && contractId!.isNotEmpty;

  bool get canCall => isContract && employerPhone.trim().isNotEmpty;

  /// 기술자 [입금 확인] — 작업 종료일부터, 아직 확인 안 된 날이 있을 때만.
  bool get canConfirmPayment =>
      settlement == ContractSettlement.paymentDue && paidDays < totalDays;

  bool get canAcceptOffer => applicationStatus == ApplicationStatus.offered;

  bool get canDeclineOffer => applicationStatus == ApplicationStatus.offered;

  bool get canCancelApplication =>
      applicationStatus == ApplicationStatus.applied;

  /// 배지 글자 — 색과 글자를 함께 씁니다 (스펙 1.15).
  /// 계약 줄은 위 탭과 **같은 말**(체결확정·입금대기·완료)을 써서 탭과 배지가
  /// 어긋나지 않게 합니다.
  String get statusLabel {
    if (teamLabel.isNotEmpty) return teamLabel;
    if (settlement != null) {
      // '미지불'은 이의 제기 + 3일 유예가 지난 건만 표시합니다 (스펙 1.4).
      if (settlement == ContractSettlement.paymentDue) {
        if (claimState == UnpaidClaimState.confirmed && overdueDays > 0) {
          return '미지불 $overdueDays일';
        }
        if (claimState == UnpaidClaimState.grace) return '미지불 유예 중';
      }
      return WorkerJobStage.fromSettlement(settlement!).label;
    }
    return applicationStatus?.label ?? '';
  }
}

/// 내 일감 현황 전체 — 단계별 목록과 건수.
@immutable
class WorkerJobBoard {
  const WorkerJobBoard({required this.rows, required this.today});

  final List<WorkerJobRow> rows;
  final DateTime today;

  List<WorkerJobRow> of(WorkerJobStage stage) =>
      rows.where((r) => r.stage == stage).toList();

  int countOf(WorkerJobStage stage) =>
      rows.where((r) => r.stage == stage).length;

  bool get isEmpty => rows.isEmpty;

  /// 열었을 때 먼저 볼 단계 — 손이 필요한 순서(입금대기 → 체결확정 → 지원·제안 → 완료)
  WorkerJobStage get suggestedStage {
    if (countOf(WorkerJobStage.paymentDue) > 0)
      return WorkerJobStage.paymentDue;
    if (countOf(WorkerJobStage.hired) > 0) return WorkerJobStage.hired;
    if (countOf(WorkerJobStage.applied) > 0) return WorkerJobStage.applied;
    return WorkerJobStage.done;
  }
}

/// 지원 등급의 일당 — 공고 대표 일당(가장 높은 등급)이 아니라
/// **내가 골라서 지원한 등급의 일당** (2026-12-19 정다현 님 피클 P2).
///
/// 예: `기공·준공` 공고에 `기공 250,000원 · 준공 200,000원`일 때 기공이 준공으로
/// 하향 지원하면 지원 카드·조건 보기 시트에는 `준공 · 200,000원`이 보여야 합니다.
/// 스냅샷(지원 당시 등급별 일당) → 현재 공고 → 공고 대표 일당 순으로 찾습니다.
int workerApplicationDailyWage({
  required String techTier,
  JobConditionSnapshot? snapshot,
  JobPostingMock? job,
}) {
  final tier = techTier.trim();
  if (tier.isNotEmpty) {
    for (final g in snapshot?.grades ?? const <GradeRequirement>[]) {
      if (g.skillLevel.label == tier && g.dailyWageWon > 0) {
        return g.dailyWageWon;
      }
    }
    if (job != null) {
      final wage = job.dailyWageForGrade(tier);
      if (wage > 0) return wage;
    }
  }
  return snapshot?.dailyWage ?? job?.dailyWage ?? 0;
}

/// 지원·계약·공고를 **내 일감 현황 4단계**로 묶습니다 (스펙 3.1).
///
/// - 지원·제안: 아직 체결 전인 지원(`applied`·`offered`)과 정리된 지원
///   (`rejected`·`expired`) — 정리된 건은 맨 아래에 흐리게 둡니다.
/// - 체결확정 / 입금대기 / 완료: 계약(`contracts`)의 정산 단계 그대로.
///   날짜별 입금 확인(`contract_days`)이 모두 차면 '완료'로 넘어갑니다.
///
/// 공고가 없어져도(마감·숨김·삭제) 스냅샷으로 줄을 만듭니다.
WorkerJobBoard buildWorkerJobBoard({
  required List<JobApplication> applications,
  required List<ContractMock> contracts,
  required List<JobPostingMock> jobs,
  required DateTime today,
  List<EmployerSiteMock> sites = const <EmployerSiteMock>[],
  Map<String, Map<int, double>> poomValues = const <String, Map<int, double>>{},
  JobSeekingScope scope = JobSeekingScope.personal,
}) {
  final jobById = <String, JobPostingMock>{for (final j in jobs) j.id: j};
  final siteById = <String, EmployerSiteMock>{for (final s in sites) s.id: s};
  final usedContracts = <String>{};
  final rows = <WorkerJobRow>[];

  // **내 건만** — 목업에는 다른 작업자의 지원·체결도 함께 있어서, 그대로 두면
  // 개인 구인·구직에 남의 지원·계약이 섞입니다 (2026-12-19 정다현 님 피클 P1).
  // 지금 로그인한 워커([Mocks.myProfile.nickname])의 지원·계약만 남깁니다.
  final myName = Mocks.myProfile.nickname.trim();

  JobPostingMock? jobOf(String jobId) => jobId.isEmpty ? null : jobById[jobId];

  // **개인 / 팀 분리** — 팀으로 구하는 공고(recruitAsTeam)에서 생긴 지원·계약은
  // `팀 구인구직`에만, 개인 공고에서 생긴 지원·계약은 `개인 구인구직`에만 둡니다.
  bool applicationInScope(JobApplication a) {
    if (a.workerName.trim() != myName) return false;
    final team =
        (jobOf(a.jobId)?.recruitAsTeam ?? false) ||
        (a.snapshot?.isTeam ?? false);
    return scope == JobSeekingScope.team ? team : !team;
  }

  bool contractInScope(ContractMock c) {
    if (c.workerName.trim() != myName) return false;
    final team =
        c.contractType != ContractType.personal ||
        (jobOf(c.jobId)?.recruitAsTeam ?? false) ||
        (c.snapshot?.isTeam ?? false);
    return scope == JobSeekingScope.team ? team : !team;
  }

  final myContracts = contracts
      .where((c) => !c.isMockPlacement && contractInScope(c))
      .toList();

  ContractMock? contractFor(JobApplication application) {
    final byId = myContracts
        .where((c) => c.id == 'contract-${application.id}')
        .toList();
    if (byId.isNotEmpty) return byId.first;
    final byJob = myContracts
        .where(
          (c) =>
              c.jobId.isNotEmpty &&
              c.jobId == application.jobId &&
              c.workerName == application.workerName,
        )
        .toList();
    return byJob.isEmpty ? null : byJob.first;
  }

  WorkerJobRow contractRow(
    ContractMock contract,
    ContractSettlement settlement,
  ) {
    final job = jobOf(contract.jobId);
    final snapshot = contract.snapshot;
    // 숫자는 모두 한 곳([workerContractFacts])에서 계산합니다 —
    // 내 스케줄 달력·월 요약과 **같은 값**이 나옵니다 (2026-12-18 검수 2).
    final facts = workerContractFacts(contract, poomValues);
    return WorkerJobRow(
      stage: WorkerJobStage.fromSettlement(settlement),
      id: contract.id,
      jobId: contract.jobId,
      contractId: contract.id,
      snapshot: snapshot,
      siteName: workerSiteName(
        site: siteById[contract.siteId],
        snapshot: snapshot,
        job: job,
      ),
      employerName: workerEmployerName(
        contract: contract,
        snapshot: snapshot,
        job: job,
      ),
      trade: contract.trade.isNotEmpty
          ? contract.trade
          : (snapshot?.trade ?? job?.tradeName ?? ''),
      region: snapshot?.region ?? job?.region ?? '',
      startDate: contract.startDate,
      endDate: contract.endDate,
      dailyWage: contract.dailyWage,
      techTier: contract.techTier,
      settlement: settlement,
      applicationStatus: ApplicationStatus.hired,
      poom: facts.totalPoom,
      amount: facts.totalAmount,
      paidDays: facts.paidDays,
      totalDays: facts.payableDays,
      workDays: facts.workDays,
      paidAmount: facts.paidAmount,
      pendingAmount: facts.pendingAmount,
      overdueDays: settlement == ContractSettlement.paymentDue
          ? contract.overdueDaysOn(today)
          : 0,
      payDueNote: settlement == ContractSettlement.paymentDue
          ? payDueNoteFor(contract.payDueDate, today)
          : '',
      claimState: contract.unpaidClaimStateOn(today),
      canClaimUnpaid: contract.canClaimUnpaidOn(today),
      employerPhone: contract.employerPhone.isNotEmpty
          ? contract.employerPhone
          : (job?.employerPhone ?? ''),
      // 공고 없이 맺은 계약(직접 배정·데모)은 '공고 종료'가 아닙니다.
      jobClosed: job != null
          ? (!job.isOpen || job.isHidden)
          : contract.jobId.isNotEmpty,
      jobStatusLabel: job == null
          ? (contract.jobId.isNotEmpty ? '공고 종료' : '')
          : (job.isHidden ? '운영자 숨김' : job.status.label),
      contractRound: contract.contractRound,
    );
  }

  for (final application in applications) {
    if (!applicationInScope(application)) continue;
    if (application.status.isHired) {
      final contract = contractFor(application);
      if (contract != null) {
        usedContracts.add(contract.id);
        rows.add(contractRow(contract, contract.settlementOn(today)));
      } else {
        // 계약 행이 없는 확정 — 지원 시점 조건으로만 보여 줍니다.
        final job = jobOf(application.jobId);
        final snapshot = application.snapshot;
        rows.add(
          WorkerJobRow(
            stage: WorkerJobStage.hired,
            id: application.id,
            jobId: application.jobId,
            applicationId: application.id,
            applicationStatus: application.status,
            snapshot: snapshot,
            siteName: workerSiteName(
              site: siteById[job?.siteId ?? ''],
              snapshot: snapshot,
              job: job,
            ),
            employerName: workerEmployerName(snapshot: snapshot, job: job),
            trade: application.trade,
            region: snapshot?.region ?? job?.region ?? '',
            startDate: snapshot?.workStartDate ?? job?.workStartDate ?? today,
            endDate: snapshot?.workEndDate ?? job?.workEndDate ?? today,
            dailyWage: workerApplicationDailyWage(
              techTier: application.techTier,
              snapshot: snapshot,
              job: job,
            ),
            techTier: application.techTier,
            jobClosed: job == null || !job.isOpen || job.isHidden,
            jobStatusLabel: job == null ? '공고 종료' : job.status.label,
          ),
        );
      }
      continue;
    }

    final job = jobOf(application.jobId);
    final snapshot = application.snapshot;
    rows.add(
      WorkerJobRow(
        stage: WorkerJobStage.applied,
        id: application.id,
        jobId: application.jobId,
        applicationId: application.id,
        applicationStatus: application.status,
        snapshot: snapshot,
        siteName: workerSiteName(
          site: siteById[job?.siteId ?? ''],
          snapshot: snapshot,
          job: job,
        ),
        employerName: workerEmployerName(snapshot: snapshot, job: job),
        trade: application.trade.isNotEmpty
            ? application.trade
            : (snapshot?.trade ?? job?.tradeName ?? ''),
        region: snapshot?.region ?? job?.region ?? '',
        startDate: snapshot?.workStartDate ?? job?.workStartDate ?? today,
        endDate: snapshot?.workEndDate ?? job?.workEndDate ?? today,
        dailyWage: workerApplicationDailyWage(
          techTier: application.techTier,
          snapshot: snapshot,
          job: job,
        ),
        techTier: application.techTier,
        jobClosed: job == null || !job.isOpen || job.isHidden,
        jobStatusLabel: job == null
            ? '공고 종료'
            : (job.isHidden ? '운영자 숨김' : job.status.label),
      ),
    );
  }

  // 채용으로 생긴 계약이 아닌 내 계약(데모·직접 배정)도 내 일감입니다.
  for (final contract in myContracts) {
    if (usedContracts.contains(contract.id)) continue;
    rows.add(contractRow(contract, contract.settlementOn(today)));
  }

  rows.sort(_rowOrder);
  return WorkerJobBoard(rows: rows, today: today);
}

/// **팀 구인구직** 전체 — 우리 팀으로 지원·체결한 공고([teamJobs])와
/// 팀 계약([teamContracts])을 개인과 같은 4단계로 묶습니다.
///
/// - 지원·제안: 팀 공고에 지원하고 체결을 기다리는 건 (`TeamJobStage.applied`)
/// - 체결확정: 팀 계약이 진행 중이거나 시작 전인 건 (배치 전 포함)
/// - 입금대기: 기간이 끝난 팀 계약 중 팀 정산 확인이 아직 끝나지 않은 건
/// - 완료: 기간이 끝나고 팀원 확인까지 끝난 건
///
/// 같은 팀 공고가 이미 팀 계약으로 있으면 계약 줄 하나만 둡니다.
/// 팀원 화면([hideAmounts])에서는 단가·총액을 가립니다 (스펙 3.3).
WorkerJobBoard buildWorkerTeamJobBoard({
  required List<JobApplication> applications,
  required List<ContractMock> contracts,
  required List<JobPostingMock> jobs,
  required List<TeamJob> teamJobs,
  required List<TeamContract> teamContracts,
  required List<TeamMember> teamMembers,
  required DateTime today,
  List<EmployerSiteMock> sites = const <EmployerSiteMock>[],
  Map<String, Map<int, double>> poomValues = const <String, Map<int, double>>{},
  bool hideAmounts = false,
}) {
  final base = buildWorkerJobBoard(
    applications: applications,
    contracts: contracts,
    jobs: jobs,
    today: today,
    sites: sites,
    poomValues: poomValues,
    scope: JobSeekingScope.team,
  );

  final day = DateTime(today.year, today.month, today.day);
  DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
  final rows = <WorkerJobRow>[...base.rows];
  final contractIds = {for (final c in teamContracts) c.id};

  final settledMembers = teamMembers
      .where((m) => m.membership.isMember)
      .toList();
  final settledCount = settledMembers
      .where((m) => m.stage == PayStage.memberOk)
      .length;
  final allSettled =
      settledMembers.isNotEmpty && settledCount == settledMembers.length;

  for (final c in teamContracts) {
    final ended = day.isAfter(dayOnly(c.endDate));
    final WorkerJobStage stage;
    final String label;
    final String note;
    if (ended) {
      stage = allSettled ? WorkerJobStage.done : WorkerJobStage.paymentDue;
      label = allSettled ? '완료' : '입금대기';
      // 분모는 **이 계약의 참여 인원**(계약 인원) 기준 — `팀 3명`인 계약에
      // `0/4명`(팀 전체)처럼 숫자가 안 맞던 것을 바로잡았습니다
      // (2026-12-19 정다현 님 피클 P2).
      final paidCount = settledCount > c.headcount ? c.headcount : settledCount;
      note = allSettled
          ? '팀 정산 확인 완료 · 팀원 $paidCount/${c.headcount}명'
          : '팀 정산 확인 $paidCount/${c.headcount}명 · '
                '팀원 확인을 마치면 완료로 옮겨집니다';
    } else {
      stage = WorkerJobStage.hired;
      label = c.placementConfirmed ? '체결확정' : '체결확정 · 배치 전';
      final mix = _teamGradeText(c.gradeHeadcounts);
      note = c.placementConfirmed
          ? '팀 계약 · 팀원 ${c.headcount}명${mix.isEmpty ? '' : ' · $mix'}'
          : '팀 계약 · 팀원 ${c.headcount}명 · 달력 배치 전'
                '${mix.isEmpty ? '' : ' · $mix'}';
    }
    rows.add(
      WorkerJobRow(
        stage: stage,
        id: 'team-contract:${c.id}',
        jobId: c.id,
        siteName: c.siteName,
        employerName: c.employerName,
        trade: c.trade,
        region: '',
        startDate: dayOnly(c.startDate),
        endDate: dayOnly(c.endDate),
        dailyWage: hideAmounts ? 0 : c.dailyWage,
        techTier: '팀',
        isTeam: true,
        teamLabel: label,
        teamNote: note,
        headcount: c.headcount,
        hideMoney: hideAmounts,
      ),
    );
  }

  for (final job in teamJobs) {
    // 같은 팀 공고가 이미 팀 계약 줄로 그려졌으면 계약 줄 하나만 둡니다.
    if (contractIds.contains(job.id)) continue;
    // 아직 지원하지 않은 팀 공고는 팀 [공고·초대] 탭에서 봅니다.
    if (job.stage == TeamJobStage.open) continue;
    final WorkerJobStage stage = switch (job.stage) {
      TeamJobStage.applied => WorkerJobStage.applied,
      TeamJobStage.hired => WorkerJobStage.hired,
      TeamJobStage.placed => WorkerJobStage.done,
      TeamJobStage.open => WorkerJobStage.applied,
    };
    final note = switch (job.stage) {
      TeamJobStage.applied => '팀 공고에 지원했습니다 · 업체가 체결을 확정하면 달력 배치로 이어집니다',
      TeamJobStage.hired => '팀 계약 체결 · 달력 배치 전',
      TeamJobStage.placed => '달력 배치 완료 · 팀 정산에 반영됩니다',
      TeamJobStage.open => '',
    };
    rows.add(
      WorkerJobRow(
        stage: stage,
        id: 'team-job:${job.id}',
        jobId: job.id,
        siteName: job.siteName,
        employerName: job.employerName,
        trade: job.trade,
        region: job.region,
        startDate: dayOnly(job.startDate),
        endDate: dayOnly(job.endDate),
        dailyWage: hideAmounts ? 0 : job.dailyWage,
        techTier: '팀',
        isTeam: true,
        teamLabel: job.stage.label,
        teamNote: note,
        headcount: job.headcount,
        hideMoney: hideAmounts,
      ),
    );
  }

  rows.sort(_rowOrder);
  return WorkerJobBoard(rows: rows, today: today);
}

/// 지급 기한 한 줄 — 오늘 기준 (2026-12-19 정다현 님 피클 P3: `0일 지났습니다` → `오늘입니다`)
String payDueNoteFor(DateTime dueDate, DateTime today) {
  final t = DateTime(today.year, today.month, today.day);
  final due = DateTime(dueDate.year, dueDate.month, dueDate.day);
  final diff = t.difference(due).inDays;
  if (diff > 0) return '지급 기한이 $diff일 지났습니다';
  if (diff == 0) return '지급 기한이 오늘입니다';
  return '지급 기한이 ${-diff}일 남았습니다';
}

String _teamGradeText(Map<String, int> mix) => [
  for (final grade in const ['기공', '준공', '초공'])
    if ((mix[grade] ?? 0) > 0) '$grade ${mix[grade]}',
].join(' · ');

int _rowOrder(WorkerJobRow a, WorkerJobRow b) {
  final byStage = a.stage.index.compareTo(b.stage.index);
  if (byStage != 0) return byStage;

  switch (a.stage) {
    case WorkerJobStage.applied:
      final byOpen = (b.canAcceptOffer ? 1 : 0).compareTo(
        a.canAcceptOffer ? 1 : 0,
      );
      if (byOpen != 0) return byOpen;
      final byLive = (b.applicationStatus?.isOpen == true ? 1 : 0).compareTo(
        a.applicationStatus?.isOpen == true ? 1 : 0,
      );
      if (byLive != 0) return byLive;
      return a.startDate.compareTo(b.startDate);
    case WorkerJobStage.hired:
      return a.startDate.compareTo(b.startDate);
    case WorkerJobStage.paymentDue:
      // 오래 묵은 미지불이 위로
      if (a.overdueDays != b.overdueDays) {
        return b.overdueDays.compareTo(a.overdueDays);
      }
      return a.endDate.compareTo(b.endDate);
    case WorkerJobStage.done:
      return b.endDate.compareTo(a.endDate);
  }
}
