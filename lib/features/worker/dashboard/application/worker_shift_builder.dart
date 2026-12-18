import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 계약 → 기술자 출역 한 줄.
///
/// 기술자 '내 스케줄'은 **계약이 유일한 재료**입니다. 채용(체결)로 계약이 생기면
/// 그 날짜 구간이 그대로 출역 막대가 되고, 업체가 입금 확인을 요청하고 기술자가
/// 그 날 [입금 확인]을 누르면 같은 계약의 그 날이 '완료'로 바뀝니다.
///
/// - 현장 이름·막대 색: 업체 스케줄의 그 현장([EmployerSiteMock])에서 가져옵니다.
///   → 업체 '인력배치'와 기술자 달력이 **같은 현장 이름**을 씁니다.
/// - 업체 이름·연락처: 계약에 적힌 값 → 없으면 공고([JobPostingMock])의 구인자.
/// - 품수: 업체·팀장이 고친 날짜별 품수([poomValues], `exception_log`)가 있으면
///   그 값, 없으면 계약의 기본 품수. 고친 날은 [WorkerShiftMock.changed]로 표시해
///   달력에 `*`가 붙습니다 (스펙 1.4).
///
/// 화면은 이 목록을 읽기만 하고, 고치는 일은 [ContractsNotifier]·[PoomLedgerNotifier]가
/// 합니다. (스키마 후보: contracts + contract_days + exception_log 조회 결과)
List<WorkerShiftMock> buildWorkerShifts({
  required List<ContractMock> contracts,
  required List<EmployerSiteMock> sites,
  required List<JobPostingMock> jobs,
  Map<String, Map<int, double>> poomValues = const <String, Map<int, double>>{},
  Map<String, Map<int, String>> poomReasons =
      const <String, Map<int, String>>{},
  DateTime? today,
}) {
  final siteById = <String, EmployerSiteMock>{for (final s in sites) s.id: s};
  final jobById = <String, JobPostingMock>{for (final j in jobs) j.id: j};
  final now = today ?? DateTime.now();
  final t = DateTime(now.year, now.month, now.day);

  final shifts = <WorkerShiftMock>[];

  for (final contract in contracts) {
    final site = siteById[contract.siteId];
    final job = jobById[contract.jobId];

    final companyName = workerEmployerName(
      contract: contract,
      snapshot: contract.snapshot,
      job: job,
    );
    final employerPhone = contract.employerPhone.isNotEmpty
        ? contract.employerPhone
        : (job?.employerPhone ?? '');
    final siteName = workerSiteName(
      site: site,
      snapshot: contract.snapshot,
      job: job,
    );
    final colorIndex = site?.rainbowIndex ?? 0;

    for (final day in contract.days) {
      final key = shiftDayKey(day);
      final override = poomValues[contract.id]?[key];
      final poom = effectivePoomOn(contract, day, poomValues);
      final changed = override != null;
      // 스펙 1.4: 지난 날 미확인을 바로 '미지불'로 찍지 않습니다.
      // 이의 제기 → 업체 알림 → 3일 유예 → 그때도 미확인이면 미지불.
      final payable = poom > 0;
      final paid = !payable || contract.isPaidOn(day);
      final claimState = contract.unpaidClaimStateOn(t);
      final claimable = payable && !paid && contract.canClaimUnpaidOn(t);

      shifts.add(
        WorkerShiftMock(
          id: '${contract.id}-${_dayKey(day)}',
          contractId: contract.id,
          siteId: contract.siteId,
          companyName: companyName,
          employerPhone: employerPhone,
          siteName: siteName,
          processName: contract.trade,
          date: day,
          poom: poom,
          dailyWage: contract.dailyWage,
          colorIndex: colorIndex,
          // 0품(우천·결근)은 정산 대상이 아니라 '확인할 입금'이 없습니다.
          paid: paid,
          paidConfirmedAt: contract.confirmedAtOn(day),
          paymentRequested: contract.paymentRequestedAt != null,
          changed: changed,
          changeReason: changed ? (poomReasons[contract.id]?[key] ?? '') : '',
          canClaimUnpaid: claimable,
          unpaidClaimPending: !paid && claimState == UnpaidClaimState.grace,
          unpaidConfirmed: !paid && claimState == UnpaidClaimState.confirmed,
          unpaidGraceDaysLeft: contract.unpaidGraceDaysLeft(t),
          unpaidOverdueDays: contract.overdueDaysOn(t),
          locked: contract.lockedAt(t),
        ),
      );
    }
  }

  shifts.sort((a, b) {
    final byDay = a.date.compareTo(b.date);
    if (byDay != 0) return byDay;
    return a.id.compareTo(b.id);
  });

  return List<WorkerShiftMock>.unmodifiable(shifts);
}

/// 하루 품수 — **업체·팀장 조정 장부가 있으면 그 값** (검수 2: 계산 한 곳).
///
/// 내 일감 현황과 내 스케줄이 같은 함수를 써서, 업체가 0.5품·0품으로 고친 날을
/// 두 화면이 똑같이 셉니다.
double effectivePoomOn(
  ContractMock contract,
  DateTime day,
  Map<String, Map<int, double>> poomValues,
) {
  final override = poomValues[contract.id]?[shiftDayKey(day)];
  return override ?? contract.poomOn(day);
}

/// 장부(`exception_log`)의 날짜 키 — 계약 품수 장부와 화면이 같은 규칙.
/// ([poomDayKey]와 같은 값이지만, 이름이 겹치지 않게 여기서는 이 이름을 씁니다.)
int shiftDayKey(DateTime day) =>
    poomDayKeyForShift(day);

int poomDayKeyForShift(DateTime day) => day.year * 10000 + day.month * 100 + day.day;

/// 계약 하나를 기술자 화면 숫자로 바꾼 값 — **일감·스케줄이 함께 쓰는 한 벌**.
///
/// · [workDays]  계약이 잡은 날 수 (0품 휴무일 포함)
/// · [payableDays] 정산 대상 날 수 (0품 제외) — `[입금 확인]`의 분모
/// · [paidDays]  그중 입금 확인이 끝난 날 수
/// · [totalPoom]·[totalAmount]  전 기간 품수·금액 (0품은 0원)
/// · [paidAmount]·[pendingAmount]  확인 완료 금액 / 남은 금액
class WorkerContractFacts {
  const WorkerContractFacts({
    required this.workDays,
    required this.payableDays,
    required this.paidDays,
    required this.totalPoom,
    required this.totalAmount,
    required this.paidAmount,
    required this.pendingAmount,
  });

  final int workDays;
  final int payableDays;
  final int paidDays;
  final double totalPoom;
  final int totalAmount;
  final int paidAmount;
  final int pendingAmount;

  bool get allPaid => payableDays > 0 && paidDays >= payableDays;
}

/// 계약 → [WorkerContractFacts] (조정 장부 반영).
WorkerContractFacts workerContractFacts(
  ContractMock contract,
  Map<String, Map<int, double>> poomValues,
) {
  var payable = 0;
  var paid = 0;
  var poom = 0.0;
  var amount = 0;
  var paidAmount = 0;
  final days = contract.days;
  for (final day in days) {
    final dayPoom = effectivePoomOn(contract, day, poomValues);
    final dayAmount = (dayPoom * contract.dailyWage).round();
    poom += dayPoom;
    amount += dayAmount;
    if (dayPoom <= 0) continue;
    payable++;
    if (contract.isPaidOn(day)) {
      paid++;
      paidAmount += dayAmount;
    }
  }
  return WorkerContractFacts(
    workDays: days.length,
    payableDays: payable,
    paidDays: paid,
    totalPoom: poom,
    totalAmount: amount,
    paidAmount: paidAmount,
    pendingAmount: amount - paidAmount,
  );
}

/// 현장 이름 — **업체 스케줄 현장 → 체결 스냅샷 → 공고 → '현장 미정'**.
///
/// 업체가 현장명을 고치면 기술자 화면(일감·스케줄)도 같이 새 이름을 씁니다.
String workerSiteName({
  EmployerSiteMock? site,
  JobConditionSnapshot? snapshot,
  JobPostingMock? job,
}) {
  final candidates = <String>[
    site?.siteName ?? '',
    snapshot?.siteName ?? '',
    job?.siteName ?? '',
  ];
  for (final name in candidates) {
    if (name.trim().isNotEmpty) return name;
  }
  return '현장 미정';
}

/// 구인자(업체) 이름 — **계약 → 체결 스냅샷 → 공고의 구인자**.
String workerEmployerName({
  ContractMock? contract,
  JobConditionSnapshot? snapshot,
  JobPostingMock? job,
}) {
  final candidates = <String>[
    contract?.employerName ?? '',
    snapshot?.employerName ?? '',
    job?.employer.nickname ?? '',
  ];
  for (final name in candidates) {
    if (name.trim().isNotEmpty) return name;
  }
  return '';
}

String _dayKey(DateTime day) =>
    '${day.year}${day.month.toString().padLeft(2, '0')}'
    '${day.day.toString().padLeft(2, '0')}';
