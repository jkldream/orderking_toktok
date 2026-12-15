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
/// - 품수: 계약의 날짜별 품수(반나절 0.5).
///
/// 화면은 이 목록을 읽기만 하고, 고치는 일은 [ContractsNotifier]가 합니다.
/// (스키마 후보: contracts + contract_days 조회 결과를 그대로 펴 놓은 모양)
List<WorkerShiftMock> buildWorkerShifts({
  required List<ContractMock> contracts,
  required List<EmployerSiteMock> sites,
  required List<JobPostingMock> jobs,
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
    final siteName = site?.siteName ?? job?.siteName ?? '현장 미정';
    final colorIndex = site?.rainbowIndex ?? 0;

    for (final day in contract.days) {
      shifts.add(
        WorkerShiftMock(
          id: '${contract.id}-${_dayKey(day)}',
          contractId: contract.id,
          companyName: companyName,
          employerPhone: employerPhone,
          siteName: siteName,
          processName: contract.trade,
          date: day,
          poom: contract.poomOn(day),
          dailyWage: contract.dailyWage,
          colorIndex: colorIndex,
          paid: contract.isPaidOn(day),
          paidConfirmedAt: contract.confirmedAtOn(day),
          paymentRequested: contract.paymentRequestedAt != null,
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
