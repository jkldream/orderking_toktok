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
}) {
  final siteById = <String, EmployerSiteMock>{for (final s in sites) s.id: s};
  final jobById = <String, JobPostingMock>{for (final j in jobs) j.id: j};

  final shifts = <WorkerShiftMock>[];

  for (final contract in contracts) {
    final site = siteById[contract.siteId];
    final job = jobById[contract.jobId];

    final companyName = contract.employerName.isNotEmpty
        ? contract.employerName
        : (job?.employer.nickname ?? '');
    final employerPhone = contract.employerPhone.isNotEmpty
        ? contract.employerPhone
        : (job?.employerPhone ?? '');
    final snapshot = contract.snapshot;
    final siteName =
        site?.siteName ?? snapshot?.siteName ?? job?.siteName ?? '현장 미정';
    final colorIndex = site?.rainbowIndex ?? 0;

    for (final day in contract.days) {
      final key = _dayKeyInt(day);
      final override = poomValues[contract.id]?[key];
      final poom = override ?? contract.poomOn(day);
      final changed = override != null;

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
          paid: poom <= 0 || contract.isPaidOn(day),
          paidConfirmedAt: contract.confirmedAtOn(day),
          paymentRequested: contract.paymentRequestedAt != null,
          changed: changed,
          changeReason: changed ? (poomReasons[contract.id]?[key] ?? '') : '',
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

String _dayKey(DateTime day) =>
    '${day.year}${day.month.toString().padLeft(2, '0')}'
    '${day.day.toString().padLeft(2, '0')}';

int _dayKeyInt(DateTime day) => day.year * 10000 + day.month * 100 + day.day;
