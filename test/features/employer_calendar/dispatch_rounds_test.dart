import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';

void main() {
  test('정원이 차면 공고가 자동으로 filled(정원 충족)로 마감된다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    // job-4는 기공 희망, app-7은 준공 — 확인 후 채용(allowGradeMismatch).
    final outcome = container
        .read(applicationsProvider.notifier)
        .hire('app-7', allowGradeMismatch: true);
    expect(outcome, HireOutcome.hired);

    final job = container
        .read(jobBoardJobsProvider)
        .firstWhere((j) => j.id == 'job-4');
    expect(job.status, JobPostStatus.filled);
  });

  test('인력배치 차수 — 1차 다음은 2차, 3차로 쌓인다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final jobs = container.read(jobBoardJobsProvider.notifier);

    final siteId = container
        .read(employerSitesProvider)
        .sites
        .firstWhere((s) => s.processes.isNotEmpty)
        .id;

    expect(jobs.nextRound(siteId, '목공'), 1);
    jobs.addJob(
      JobPostingMock(
        id: 'job-round-1',
        siteId: siteId,
        siteName: '차수 테스트',
        tradeName: '목공',
        region: '서울 마포',
        skillLevel: SkillLevel.senior,
        headcount: 1,
        dailyWage: 250000,
        workStartDate: DateTime(2026, 12, 20),
        workEndDate: DateTime(2026, 12, 22),
        description: '',
        equipmentNeeded: const [],
        employer: Mocks.employers.first,
        round: 1,
      ),
    );
    expect(jobs.nextRound(siteId, '목공'), 2);
    expect(jobs.forSiteTrade(siteId, '목공').single.round, 1);
  });

  test('계약 미출역 기록과 정정, 입금 완료 표시', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final contracts = container.read(contractsProvider.notifier);

    // 채용으로 계약 하나를 만듭니다.
    container
        .read(applicationsProvider.notifier)
        .hire('app-7', allowGradeMismatch: true);
    final contract = container
        .read(contractsProvider)
        .firstWhere((c) => c.jobId == 'job-4');

    contracts.setNoShow(contract.id, true);
    expect(contracts.byId(contract.id)!.noShow, isTrue);
    contracts.setNoShow(contract.id, false);
    expect(contracts.byId(contract.id)!.noShow, isFalse);

    contracts.markPaymentSent(contract.id, '당일');
    final updated = contracts.byId(contract.id)!;
    expect(updated.paymentSent, isTrue);
    expect(updated.paymentSentMethod, '당일');

    // 검증(검수 6) — 같은 계약을 다시 표시하지 않고, 작업 종료일 전이면 거절합니다.
    expect(
      contracts.markPaymentSent(contract.id, '익일'),
      PaymentMarkOutcome.alreadySent,
    );
  });

  test('저장된 공정의 일당·자재비를 고치면 인건비가 다시 계산된다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(employerSitesProvider.notifier);
    final site = container
        .read(employerSitesProvider)
        .sites
        .firstWhere((s) => s.processes.isNotEmpty);
    final process = site.processes.first;
    final before = process.laborCostWon;

    notifier.updateProcessCosts(
      siteId: site.id,
      processId: process.id,
      seniorWageWon: 300000,
      materialCostWon: 1000000,
    );

    final after = container
        .read(employerSitesProvider)
        .siteById(site.id)!
        .processes
        .firstWhere((p) => p.id == process.id);
    expect(after.seniorWageWon, 300000);
    expect(after.materialCostWon, 1000000);
    expect(after.laborCostWon, isNot(before));
  });

  test('지급 방식 5종 — 당일/익일/마감 후/주급/월말', () {
    expect(
      Mocks.registerPaymentOptions,
      containsAll(['당일', '익일', '마감 후', '주급', '월말']),
    );
    expect(Mocks.registerPaymentOptions.length, 5);
  });

  test('공종은 18종 — 기타 포함', () {
    expect(Mocks.registerTradeOptions.length, 18);
    expect(Mocks.tradeOptions.length, 18);
    expect(Mocks.tradeOptions, contains('기타'));
  });
}
