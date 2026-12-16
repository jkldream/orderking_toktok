import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';

void main() {
  test('[현장 추가]는 페이지 이동 없이 팔레트 세션을 연다', () {
    final notifier = EmployerSitesNotifier(initialSites: const []);
    notifier.beginNewSiteDraft('테스트 현장');

    final session = notifier.state.processSession;
    expect(session, isNotNull);
    expect(session!.isNewSite, isTrue);
    expect(session.siteName, '테스트 현장');
    expect(notifier.state.sites, isEmpty);
  });

  test('칠한 첫날~마지막 날이 공사 기간이 되고 상세 설정이 공정에 들어간다', () {
    final notifier = EmployerSitesNotifier(initialSites: const []);
    notifier.beginNewSiteDraft('A 현장');
    notifier.selectProcessToPaint('목공');
    notifier.paintDay(DateTime(2026, 12, 14));
    notifier.paintDay(DateTime(2026, 12, 16));
    notifier.updateDraftDetail(
      processName: '목공',
      senior: 1,
      mid: 2,
      materialCostWon: 1500000,
      seniorWageWon: 250000,
      midWageWon: 200000,
    );

    final session = notifier.state.processSession!;
    expect(session.paintedDrafts.single.days, 2);
    // 인건비 = (1×250,000 + 2×200,000) × 2일
    expect(session.laborCostWon, 1300000);
    expect(session.totalCostWon, 2800000);

    final site = notifier.finishNewSiteDraft();
    expect(site, isNotNull);
    expect(site!.startDate, DateTime(2026, 12, 14));
    expect(site.endDate, DateTime(2026, 12, 16));
    expect(site.processes.single.name, '목공');
    expect(site.processes.single.days, 2);
    expect(site.processes.single.materialCostWon, 1500000);
    expect(site.budgetWon, 2800000);
    expect(notifier.state.processSession, isNull);
    expect(notifier.state.sites.single.siteName, 'A 현장');
  });

  test('공종 프리셋을 불러오면 공정이 깔리고, 칠하면 저장된다', () {
    final notifier = EmployerSitesNotifier(initialSites: const []);
    notifier.beginNewSiteDraft('B 현장');
    notifier.applyPresetTrades(const ['철거', '목공', '도배']);

    expect(notifier.state.processSession!.drafts.keys, containsAll(['철거', '목공', '도배']));
    notifier.paintDay(DateTime(2026, 12, 1));
    expect(
      notifier.state.processSession!.drafts['철거']!.dayKeys,
      contains(20261201),
    );
  });
}
