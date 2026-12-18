import 'package:flutter/foundation.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/worker/dashboard/application/worker_shift_builder.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 기술자 **내 일감 현황**의 네 단계 (스펙 3.1 확정).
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

  bool get isAdditionalContract => contractRound > 1;

  bool get isContract => contractId != null && contractId!.isNotEmpty;

  bool get canCall => isContract && employerPhone.trim().isNotEmpty;

  /// 기술자 [입금 확인] — 작업 종료일부터, 아직 확인 안 된 날이 있을 때만.
  bool get canConfirmPayment =>
      settlement == ContractSettlement.paymentDue && paidDays < totalDays;

  bool get canAcceptOffer => applicationStatus == ApplicationStatus.offered;

  bool get canDeclineOffer => applicationStatus == ApplicationStatus.offered;

  bool get canCancelApplication => applicationStatus == ApplicationStatus.applied;

  /// 배지 글자 — 색과 글자를 함께 씁니다 (스펙 1.15).
  /// 계약 줄은 위 탭과 **같은 말**(체결확정·입금대기·완료)을 써서 탭과 배지가
  /// 어긋나지 않게 합니다.
  String get statusLabel {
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
    if (countOf(WorkerJobStage.paymentDue) > 0) return WorkerJobStage.paymentDue;
    if (countOf(WorkerJobStage.hired) > 0) return WorkerJobStage.hired;
    if (countOf(WorkerJobStage.applied) > 0) return WorkerJobStage.applied;
    return WorkerJobStage.done;
  }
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
}) {
  final jobById = <String, JobPostingMock>{for (final j in jobs) j.id: j};
  final siteById = <String, EmployerSiteMock>{for (final s in sites) s.id: s};
  final myContracts = contracts.where((c) => !c.isMockPlacement).toList();
  final usedContracts = <String>{};
  final rows = <WorkerJobRow>[];

  JobPostingMock? jobOf(String jobId) =>
      jobId.isEmpty ? null : jobById[jobId];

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

  WorkerJobRow contractRow(ContractMock contract, ContractSettlement settlement) {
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
      overdueDays: settlement == ContractSettlement.paymentDue &&
              contract.unpaidClaimStateOn(today) == UnpaidClaimState.confirmed
          ? contract.overdueDaysOn(today)
          : 0,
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
    if (application.status.isHired) {
      final contract = contractFor(application);
      if (contract != null) {
        usedContracts.add(contract.id);
        rows.add(
          contractRow(contract, contract.settlementOn(today)),
        );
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
            dailyWage: job?.dailyWage ?? snapshot?.dailyWage ?? 0,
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
        dailyWage: snapshot?.dailyWage ?? job?.dailyWage ?? 0,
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
