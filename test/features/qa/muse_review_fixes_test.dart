import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/employer_calendar_page.dart';
import 'package:order_king/features/employer/calendar/presentation/site_dispatch_page.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_site_card.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/site_add_sheet.dart';
import 'package:order_king/features/employer/job_manage/presentation/applicant_management_page.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/job_registration_page.dart';
import 'package:order_king/features/worker/dashboard/application/worker_schedule_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/job_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 구름이(Muse) 모바일 검수에서 나온 중요 버그 5건의 회귀 테스트.
///
/// 1. 차수 상태 불일치 — 공고를 올리면 인력배치 구인 차수가 즉시 갱신
/// 2. 품수 조정 — 칩·사유를 누르면 시트 안 선택 표시·미리보기가 즉시 변경
/// 3. 시뮬레이션 숫자 — 팔레트 합계 = 공정별 합 = 저장된 현장 예산/인력배치 금액
/// 4. 인맥 제안 — 기술자 수락 전에는 채용 불가, [제의 회수]만
/// 5. 신고 — 사유 선택만으로 바로 접수되지 않고 확인 다이얼로그를 거침
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  Future<ProviderContainer> pumpPage(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(800, 1400),
    ProviderContainer? container,
  }) async {
    final scope = container ?? ProviderContainer();
    if (container == null) addTearDown(scope.dispose);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(theme: AppTheme.dark, home: page),
      ),
    );
    await tester.pumpAndSettle();
    return scope;
  }

  // ── 1. 차수 상태 불일치 ─────────────────────────────────────────────
  group('1. 구인 차수 상태 동기화', () {
    testWidgets('인력배치 [구인공고 올리기]는 현장 데이터를 채운 채 작성 화면으로 넘긴다', (tester) async {
      // 2026-12-18 팀장 직접 검수 9: 시트가 아니라 **공고 작성 페이지**로 넘어가고,
      // 현장명·공종·인원·단가·기간이 미리 채워져 있습니다.
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final site = container
          .read(employerSitesProvider)
          .sites
          .firstWhere((s) => s.processes.isNotEmpty);
      final process = site.processes.first;

      await pumpPage(
        tester,
        SiteDispatchPage(siteId: site.id),
        container: container,
      );

      expect(find.text('아직 구인 공고가 없습니다.'), findsOneWidget);
      // 공고가 하나도 없을 때는 [구인공고 올리기] 하나만 보입니다 (검수 10).
      expect(find.text('구인공고 올리기'), findsOneWidget);
      expect(find.text('추가 구인 올리기'), findsNothing);

      await tester.tap(find.text('구인공고 올리기'));
      await tester.pumpAndSettle();

      final prefill = container.read(jobRegistrationPrefillProvider);
      expect(prefill, isNotNull);
      expect(prefill!.siteId, site.id);
      expect(prefill.siteName, site.siteName);
      expect(prefill.trade, process.name);
      expect(prefill.senior, process.seniorHeadcount);
      expect(prefill.seniorWageWon, process.seniorWageWon);
      expect(prefill.startDate, process.startDate);
      expect(prefill.endDate, process.endDate);
    });

    testWidgets('팔레트에서 구인공고로 넘어가 등록하면 현장·공정·차수에 연결된다', (tester) async {
      final notifier = EmployerSitesNotifier();
      notifier.beginNewSiteDraft('연결테스트현장');
      notifier.selectProcessToPaint('목공');
      notifier.paintDay(DateTime(2026, 12, 20));
      notifier.paintDay(DateTime(2026, 12, 21));
      notifier.updateDraftDetail(
        processName: '목공',
        senior: 1,
        seniorWageWon: 250000,
      );
      final site = notifier.finishNewSiteDraft()!;
      final process = site.processes.single;

      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [employerSitesProvider.overrideWith((ref) => notifier)],
          child: MaterialApp(
            theme: AppTheme.dark,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      ProviderScope.containerOf(context, listen: false)
                          .read(jobRegistrationPrefillProvider.notifier)
                          .state = JobPrefillData(
                        siteId: site.id,
                        siteName: site.siteName,
                        trade: process.name,
                        startDate: process.startDate,
                        endDate: process.endDate,
                        senior: process.seniorHeadcount,
                        seniorWageWon: process.seniorWageWon,
                      );
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const JobRegistrationPage(),
                        ),
                      );
                    },
                    child: const Text('등록 열기'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('등록 열기'));
      await tester.pumpAndSettle();

      final scopeContainer = ProviderScope.containerOf(
        tester.element(find.byType(JobRegistrationPage)),
      );

      // 필수 항목(현장 위치·지급 방식)을 채웁니다.
      await tester.tap(find.text('우편번호 찾기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('서울 강남').last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('노무비 지급 방식'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('당일'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('구인 공고 등록하기'));
      await tester.pumpAndSettle();

      final job = scopeContainer
          .read(jobBoardJobsProvider)
          .firstWhere((j) => j.siteName == '연결테스트현장');
      expect(job.siteId, site.id);
      expect(job.tradeName, '목공');
      expect(job.round, 1);

      // 같은 현장·공정에 한 번 더 올리면 다음 차수(2차)가 된다.
      final next = scopeContainer
          .read(jobBoardJobsProvider.notifier)
          .nextRound(site.id, '목공');
      expect(next, 2);
    });
  });

  // ── 2. 품수 조정 선택 표시·저장 ────────────────────────────────────
  group('2. 품수 조정 시트 즉시 갱신', () {
    testWidgets('품수 칩과 사유를 누르면 선택 표시·미리보기가 즉시 바뀐다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final site = container
          .read(employerSitesProvider)
          .sites
          .firstWhere((s) => s.processes.isNotEmpty);
      final process = site.processes.first;

      container
          .read(contractsProvider.notifier)
          .add(
            ContractMock(
              id: 'contract-poom-test',
              jobId: 'job-poom-test',
              siteId: site.id,
              workerName: '품수테스트',
              workerPhone: '010-0000-0000',
              trade: process.name,
              startDate: DateTime(2026, 12, 14),
              endDate: DateTime(2026, 12, 16),
              dailyWage: 250000,
            ),
          );

      await pumpPage(
        tester,
        SiteDispatchPage(siteId: site.id),
        container: container,
      );

      // 배치된 인력 줄을 눌러 품수 조정 시트를 엽니다.
      await tester.scrollUntilVisible(
        find.text('품수테스트'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('품수테스트'));
      await tester.pumpAndSettle();

      expect(find.text('품수 조정 · 품수테스트'), findsOneWidget);
      expect(find.text('12/14 품수: 1.0품'), findsOneWidget);

      // 0.5품 칩 — 누르는 즉시 선택되고 미리보기도 바뀐다.
      final chip05 = find.widgetWithText(ChoiceChip, '0.5');
      await tester.tap(chip05);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(chip05).selected, isTrue);
      expect(find.text('12/14 품수: 0.5품'), findsOneWidget);
      expect(find.textContaining('합계 2.5품'), findsOneWidget);

      // 사유를 누르면 사유 칩도 즉시 선택된다.
      final rainChip = find.widgetWithText(ChoiceChip, '우천');
      await tester.tap(rainChip);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(rainChip).selected, isTrue);
      expect(tester.widget<ChoiceChip>(chip05).selected, isTrue);

      // 전 기간 일괄 — 같은 값이면 칩이 선택 상태로 보인다.
      await tester.tap(find.widgetWithText(ChoiceChip, '전 기간 일괄'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, '1.5'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '1.5'))
            .selected,
        isTrue,
      );
      expect(find.text('전 기간 품수: 1.5품'), findsOneWidget);
      expect(find.textContaining('합계 4.5품'), findsOneWidget);
    });
  });

  // ── 3. 시뮬레이션 숫자 일치 ─────────────────────────────────────────
  group('3. 시뮬레이션 계산식 통일', () {
    test('팔레트 합계 = 아코디언 공정별 합 = 저장된 현장 예산 = 인력배치 금액', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(employerSitesProvider.notifier);

      notifier.beginNewSiteDraft('계산테스트현장');
      notifier.selectProcessToPaint('목공');
      notifier.paintDay(DateTime(2026, 12, 14));
      notifier.paintDay(DateTime(2026, 12, 16)); // 비연속 두 날 = 2일
      notifier.updateDraftDetail(
        processName: '목공',
        senior: 1,
        mid: 2,
        seniorWageWon: 250000,
        midWageWon: 200000,
        materialCostWon: 1500000,
      );
      notifier.selectProcessToPaint('전기');
      notifier.paintDay(DateTime(2026, 12, 17));
      notifier.updateDraftDetail(
        processName: '전기',
        senior: 1,
        seniorWageWon: 300000,
        materialCostWon: 500000,
      );

      final session = container.read(employerSitesProvider).processSession!;
      const expectedMokgong =
          (1 * 250000 + 2 * 200000) * 2 + 1500000; // 2,800,000
      const expectedJeongi = 1 * 300000 * 1 + 500000; // 800,000
      expect(session.paintedDrafts[0].totalCostWon, expectedMokgong);
      expect(session.paintedDrafts[1].totalCostWon, expectedJeongi);
      expect(
        session.paintedDrafts.fold<int>(0, (s, d) => s + d.totalCostWon),
        session.totalCostWon,
      );
      expect(
        session.laborCostWon + session.materialCostWon,
        session.totalCostWon,
      );
      expect(session.totalCostWon, expectedMokgong + expectedJeongi);

      final site = notifier.finishNewSiteDraft()!;
      expect(site.budgetWon, session.totalCostWon);
      expect(
        site.processes.fold<int>(0, (s, p) => s + p.totalCostWon),
        site.budgetWon,
      );
      for (final p in site.processes) {
        final draft = session.drafts.values.firstWhere((d) => d.name == p.name);
        expect(p.laborCostWon, draft.laborCostWon);
        expect(p.materialCostWon, draft.materialCostWon);
        expect(p.days, draft.days);
      }

      // 인력배치에서 인원·일당을 고쳐도 합계(예산)와 품수가 같이 다시 맞는다.
      final mokgong = site.processes.firstWhere((p) => p.name == '목공');
      notifier.updateProcessHeadcount(
        siteId: site.id,
        processId: mokgong.id,
        senior: 2,
      );
      var updated = container.read(employerSitesProvider).siteById(site.id)!;
      expect(
        updated.budgetWon,
        updated.processes.fold<int>(0, (s, p) => s + p.totalCostWon),
      );
      expect(
        updated.seniorManDaysPlanned,
        updated.processes.fold<int>(
          0,
          (s, p) => s + p.seniorHeadcount * p.days,
        ),
      );

      notifier.updateProcessCosts(
        siteId: site.id,
        processId: mokgong.id,
        seniorWageWon: 400000,
        materialCostWon: 2500000,
      );
      updated = container.read(employerSitesProvider).siteById(site.id)!;
      expect(
        updated.budgetWon,
        updated.processes.fold<int>(0, (s, p) => s + p.totalCostWon),
      );
    });

    test('공정 스케줄을 다시 열어 저장해도 칠한 날수(비연속)와 금액이 그대로다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(employerSitesProvider.notifier);

      notifier.beginNewSiteDraft('재저장현장');
      notifier.selectProcessToPaint('목공');
      notifier.paintDay(DateTime(2026, 12, 14));
      notifier.paintDay(DateTime(2026, 12, 16)); // 기간은 14~16(3일)이나 칠한 날은 2일
      notifier.updateDraftDetail(
        processName: '목공',
        senior: 1,
        seniorWageWon: 250000,
        materialCostWon: 1000000,
      );
      final site = notifier.finishNewSiteDraft()!;
      final before = site.processes.single;
      expect(before.days, 2);
      expect(before.totalCostWon, 250000 * 2 + 1000000);

      notifier.enterProcessSchedule(site.id);
      notifier.saveProcessSchedule();
      final after = container
          .read(employerSitesProvider)
          .siteById(site.id)!
          .processes
          .single;
      expect(after.days, 2);
      expect(after.totalCostWon, before.totalCostWon);
      expect(
        container.read(employerSitesProvider).siteById(site.id)!.budgetWon,
        before.totalCostWon,
      );
    });

    testWidgets('인력배치 화면이 공정별 금액과 총 공사 금액을 같은 식으로 보여 준다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(employerSitesProvider.notifier);
      notifier.beginNewSiteDraft('화면금액현장');
      notifier.selectProcessToPaint('목공');
      notifier.paintDay(DateTime(2026, 12, 14));
      notifier.paintDay(DateTime(2026, 12, 16));
      notifier.updateDraftDetail(
        processName: '목공',
        senior: 1,
        mid: 2,
        seniorWageWon: 250000,
        midWageWon: 200000,
        materialCostWon: 1500000,
      );
      final site = notifier.finishNewSiteDraft()!;

      await pumpPage(
        tester,
        SiteDispatchPage(siteId: site.id),
        container: container,
      );

      // 한 공종뿐이라 예상 공사 금액(계획) 카드에 한 번만 보입니다
      // (2026-12-19 조민2 검수 3 — 공종 카드와 금액 중복 제거).
      expect(
        find.textContaining('인건비 1,300,000원 · 자재비 1,500,000원'),
        findsOneWidget,
      );
      expect(find.textContaining('총 공사 금액 2,800,000원'), findsOneWidget);
      // 현장명 아래 예상 공사 금액 카드에도 같은 금액이 보입니다 (검수 11).
      expect(
        find.byKey(const Key('dispatch-simulation-total')),
        findsOneWidget,
      );
    });
  });

  // ── 4. 인맥 제안 수락 전 채용 차단 ──────────────────────────────────
  group('4. 인맥 제안은 수락 전 채용 불가', () {
    test('제안 보냄 상태의 인맥은 hire가 거부되고 [제의 회수]로 거둔다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final applications = container.read(applicationsProvider.notifier);
      final job = container
          .read(jobBoardJobsProvider)
          .firstWhere((j) => j.id == 'job-5');

      final created = applications.offerToNetwork(
        job: job,
        workerName: '성실한목수',
        trade: job.tradeName,
        techTier: '기공',
        phone: '010-4412-7788',
        gradeCode: 'A',
      )!;
      expect(created.status, ApplicationStatus.offered);

      final contractsBefore = container.read(contractsProvider).length;
      expect(applications.hire(created.id), HireOutcome.offerPending);
      expect(applications.byId(created.id)!.status, ApplicationStatus.offered);
      expect(container.read(contractsProvider).length, contractsBefore);

      expect(applications.withdrawOffer(created.id), isTrue);
      expect(applications.byId(created.id), isNull);
    });

    testWidgets('인맥 제안 카드는 수락 대기 중 배지와 [제의 회수]만 보여 준다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final applications = container.read(applicationsProvider.notifier);
      final job = container
          .read(jobBoardJobsProvider)
          .firstWhere((j) => j.id == 'job-5');
      applications.offerToNetwork(
        job: job,
        workerName: '성실한목수',
        trade: job.tradeName,
        techTier: '기공',
        phone: '010-4412-7788',
        gradeCode: 'A',
      );

      await pumpPage(
        tester,
        const ApplicantManagementPage(jobId: 'job-5'),
        container: container,
      );

      expect(find.text('성실한목수'), findsOneWidget);
      expect(find.text('수락 대기 중'), findsOneWidget);
      expect(find.text('제의 회수'), findsOneWidget);
      expect(find.text('채용'), findsNothing);
      expect(find.text('제안'), findsNothing);
      expect(find.text('거절'), findsNothing);

      await tester.tap(find.text('제의 회수'));
      await tester.pumpAndSettle();
      expect(find.text('성실한목수'), findsNothing);
    });
  });

  // ── 5. 신고 확인 단계 ──────────────────────────────────────────────
  group('5. 신고는 확인 다이얼로그를 거쳐 접수', () {
    testWidgets('사유 선택만으로는 접수되지 않고 [신고 접수]를 눌러야 접수된다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.binding.setSurfaceSize(const Size(900, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const OrderKingApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('구인'),
        ),
      );
      await tester.pumpAndSettle();

      // 내 공고에는 신고 메뉴가 없습니다 — 다른 업체 공고(`마포 주택 도장`)의 ⋯로 신고합니다
      // (2026-12-19 조민2 검수 4).
      final otherSite = find.text('마포 주택 도장');
      await tester.scrollUntilVisible(
        otherSite,
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      final otherCard = find.ancestor(
        of: otherSite,
        matching: find.byType(JobCard),
      );
      await tester.tap(
        find.descendant(of: otherCard, matching: find.byIcon(Icons.more_horiz)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('허위 공고 신고'));
      await tester.pumpAndSettle();

      // 다이얼로그가 뜨고, 아직 접수 전입니다. (데모에는 지난 신고 3건이 심어져
      // 있으므로 접수 건수가 늘지 않는 것으로 확인합니다)
      final before = container.read(jobReportsProvider).length;
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.textContaining('허위 공고'), findsWidgets);
      expect(container.read(jobReportsProvider), hasLength(before));

      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(container.read(jobReportsProvider), hasLength(before));

      // 다시 골라 [신고 접수]를 누르면 그때 접수됩니다.
      await tester.tap(
        find.descendant(of: otherCard, matching: find.byIcon(Icons.more_horiz)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('허위 공고 신고'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '신고 접수'));
      await tester.pumpAndSettle();

      expect(container.read(jobReportsProvider), hasLength(before + 1));
      expect(container.read(jobReportsProvider).first.reason, '허위 공고');
      expect(find.textContaining('신고가 접수되었습니다'), findsOneWidget);
    });
  });

  // ── 6. 홈 오늘 투입 ↔ 인력배치 데이터 일치 ─────────────────────────
  group('6. 오늘 투입과 배치된 인력이 같은 계약에서 나온다', () {
    test('배치 목업 계약은 업체 화면에만 쓰이고 기술자 내 스케줄은 그대로다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final site1Contracts = container
          .read(contractsProvider)
          .where((c) => c.siteId == 'site-1')
          .toList();
      expect(site1Contracts, hasLength(3));
      expect(site1Contracts.where((c) => c.techTier == '기공').length, 2);
      expect(site1Contracts.where((c) => c.techTier == '준공').length, 1);
      final today = DateTime.now();
      expect(
        site1Contracts.every(
          (c) => c.days.any(
            (d) =>
                d.year == today.year &&
                d.month == today.month &&
                d.day == today.day,
          ),
        ),
        isTrue,
      );

      // 기술자 '개인'은 내 계약 3건만 — 배치 목업은 빠진다.
      final schedule = container.read(workerScheduleProvider);
      expect(schedule.shifts, hasLength(14));
      expect(schedule.monthAmount, 3120000);
      expect(
        container.read(contractsProvider).where((c) => c.isMockPlacement),
        hasLength(5),
      );
    });

    testWidgets('홈 오늘 투입(기공 2 · 준공 1)과 인력배치의 배치된 인력 3명이 일치한다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final site = container
          .read(employerSitesProvider)
          .sites
          .firstWhere((s) => s.id == 'site-1');

      await pumpPage(
        tester,
        Scaffold(
          body: ListView(
            children: [
              EmployerSiteCard(
                site: site,
                expanded: true,
                onToggle: () {},
                onAddProcess: () {},
                onDispatch: () {},
                onUpdate:
                    ({
                      required siteName,
                      required address,
                      required clientName,
                      required clientPhone,
                    }) {},
                onColorChange: (_) {},
                onDelete: () {},
              ),
            ],
          ),
        ),
        container: container,
      );

      expect(find.text('오늘 투입'), findsOneWidget);
      expect(find.text('목공'), findsWidgets);
      expect(find.text('기공 2 · 준공 1'), findsOneWidget);

      await pumpPage(
        tester,
        const SiteDispatchPage(siteId: 'site-1'),
        container: container,
      );

      expect(find.text('아직 배치된 인력이 없습니다.'), findsNothing);
      expect(find.textContaining('김성호'), findsOneWidget);
      expect(find.textContaining('성실한목수'), findsOneWidget);
      expect(find.textContaining('이현우'), findsOneWidget);
      expect(find.textContaining('기공'), findsWidgets);
      expect(find.textContaining('준공'), findsWidgets);
    });
  });

  // ── 7. 1차 구인 등급별 인원·일당 분리 보존 ─────────────────────────
  group('7. 등급별 인원·일당을 합치지 않고 보존한다', () {
    testWidgets('공고 작성 화면·카드·공고 데이터에 등급별 인원과 일당이 그대로 남는다', (tester) async {
      // 2026-12-18 팀장 직접 검수 9·23: 등급별 인원·일당은 **공고 작성 화면**에서
      // 정하고(여러 등급 동시 모집), 카드에도 등급마다 따로 남습니다.
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(employerSitesProvider.notifier);
      notifier.beginNewSiteDraft('등급보존현장');
      notifier.selectProcessToPaint('목공');
      notifier.paintDay(DateTime(2026, 12, 20));
      notifier.paintDay(DateTime(2026, 12, 21));
      notifier.updateDraftDetail(
        processName: '목공',
        senior: 2,
        mid: 1,
        seniorWageWon: 250000,
        midWageWon: 200000,
      );
      final site = notifier.finishNewSiteDraft()!;

      await pumpPage(
        tester,
        SiteDispatchPage(siteId: site.id),
        container: container,
      );

      // 인력배치 상단에 등급별 인원과 일당이 함께 보입니다 (검수 8).
      expect(find.byKey(const ValueKey('dispatch-wage-기공')), findsOneWidget);
      expect(find.byKey(const ValueKey('dispatch-wage-준공')), findsOneWidget);

      await tester.tap(find.text('구인공고 올리기'));
      await tester.pumpAndSettle();

      // 넘어간 작성 화면에는 등급 슬롯 세 개가 있고 기공·준공이 채워져 있습니다.
      final prefill = container.read(jobRegistrationPrefillProvider);
      expect(prefill, isNotNull);
      expect(prefill!.senior, 2);
      expect(prefill.mid, 1);
      expect(prefill.seniorWageWon, 250000);
      expect(prefill.midWageWon, 200000);

      // 등록 폼 상태를 그대로 적용해 공고를 만듭니다.
      final registration = container.read(jobRegistrationProvider.notifier);
      registration.applyPrefill(prefill);
      registration.setSiteName('등급보존현장');
      registration.setAddress(region: '서울 강남', addressDetail: '서울 강남구 역삼동 1-1');
      registration.selectPayment('당일');
      final job = registration.buildJobPosting()!;

      expect(job.headcount, 3);
      expect(job.dailyWage, 250000);
      // 2026-12-19 팀장 지시 — 모집 등급은 복수(기공·준공), 인원은 총 3명 하나로 셉니다.
      expect(job.recruitGrades, [SkillLevel.senior, SkillLevel.mid]);
      expect(job.recruitHeadcountLabel, '기공·준공 · 3명');
      expect(job.gradeRequirements, hasLength(2));
      final seniorReq = job.gradeRequirements.firstWhere(
        (r) => r.skillLevel == SkillLevel.senior,
      );
      final midReq = job.gradeRequirements.firstWhere(
        (r) => r.skillLevel == SkillLevel.mid,
      );
      // 등급별 일당은 그대로 남습니다 (등급별 정원은 두지 않습니다).
      expect(seniorReq.dailyWageWon, 250000);
      expect(midReq.dailyWageWon, 200000);
      expect(job.dailyWageForGrade('기공'), 250000);
      expect(job.dailyWageForGrade('준공'), 200000);

      // 카드 표시 — `기공·준공 · 3명` + 등급별 일당 (기공 3명으로 합쳐지지 않습니다).
      container.read(jobBoardJobsProvider.notifier).addJob(job);
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpPage(
        tester,
        SiteDispatchPage(siteId: site.id),
        container: container,
      );
      expect(find.textContaining('1차 구인'), findsOneWidget);
      expect(find.text('기공·준공 · 3명'), findsOneWidget);
      expect(find.text('기공 250,000원 · 준공 200,000원'), findsOneWidget);
      expect(find.textContaining('기공 3명'), findsNothing);
    });

    test('체결 계약에는 지원자 등급과 그 등급의 일당이 남는다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final job = container
          .read(jobBoardJobsProvider)
          .firstWhere((j) => j.id == 'job-4');
      container
          .read(jobBoardJobsProvider.notifier)
          .update(
            job.copyWith(
              gradeRequirements: const [
                GradeRequirement(
                  skillLevel: SkillLevel.senior,
                  headcount: 1,
                  dailyWageWon: 250000,
                ),
                GradeRequirement(
                  skillLevel: SkillLevel.mid,
                  headcount: 1,
                  dailyWageWon: 200000,
                ),
              ],
            ),
          );

      // app-7 문태수 · 준공 지원자
      expect(
        container.read(applicationsProvider.notifier).hire('app-7'),
        HireOutcome.hired,
      );
      final contract = container
          .read(contractsProvider)
          .firstWhere((c) => c.jobId == 'job-4');
      expect(contract.techTier, '준공');
      expect(contract.dailyWage, 200000);
    });
  });

  // ── 스케줄 5~11 (팀장·구름이 검수 추가분) ──────────────────────────
  Future<ProviderContainer> pumpCalendar(
    WidgetTester tester, {
    ProviderContainer? existing,
  }) async {
    final container = existing ?? ProviderContainer();
    if (existing == null) addTearDown(container.dispose);
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: EmployerCalendarPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  group('스케줄 5. 날짜를 칠하지 않으면 [완료]로 저장하지 않는다', () {
    testWidgets('현장 추가 → 아무것도 칠하지 않고 완료를 누르면 안내와 함께 막힌다', (tester) async {
      final container = await pumpCalendar(tester);
      final beforeSites = container.read(employerSitesProvider).sites.length;

      await tester.enterText(find.byType(TextField).first, '빈 팔레트 현장');
      await tester.tap(find.text('추가'));
      await tester.pumpAndSettle();
      expect(container.read(employerSitesProvider).processSession, isNotNull);

      await tester.ensureVisible(find.text('완료'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('완료'));
      await tester.pumpAndSettle();

      expect(find.text('달력에서 날짜를 먼저 칠해 주세요.'), findsOneWidget);
      final state = container.read(employerSitesProvider);
      expect(state.processSession, isNotNull, reason: '팔레트가 그대로 열려 있어야 합니다');
      expect(state.sites.length, beforeSites);
      expect(state.sites.any((s) => s.siteName == '빈 팔레트 현장'), isFalse);
    });

    test('finishNewSiteDraft는 칠한 날이 없으면 null을 돌려준다', () {
      final notifier = EmployerSitesNotifier(initialSites: const []);
      notifier.beginNewSiteDraft('빈 현장');
      expect(notifier.finishNewSiteDraft(), isNull);
      expect(notifier.state.sites, isEmpty);
      expect(notifier.state.processSession, isNotNull);
    });
  });

  group('스케줄 6. 현장명이 비면 안내를 보여 준다', () {
    testWidgets('간편 추가에서 빈 이름으로 추가하면 안내가 뜨고 팔레트가 열리지 않는다', (tester) async {
      final container = await pumpCalendar(tester);
      await tester.tap(find.text('추가'));
      await tester.pumpAndSettle();

      // 인라인 오류 + 스낵바를 함께 보여 줍니다.
      expect(find.text('현장명을 입력해 주세요.'), findsWidgets);
      expect(find.byKey(const Key('quick-add-error')), findsOneWidget);
      expect(container.read(employerSitesProvider).processSession, isNull);
    });

    testWidgets('현장 등록 시트에서도 빈 이름이면 안내를 보여 준다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: SiteAddSheet(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('추가'));
      await tester.pumpAndSettle();
      expect(find.text('현장명을 입력해 주세요.'), findsWidgets);
    });
  });

  group('스케줄 7. 공종을 고르지 않고 날짜를 누르면 안내', () {
    testWidgets('공종 미선택 상태에서 달력 날짜를 누르면 안내가 뜬다', (tester) async {
      final container = await pumpCalendar(tester);
      await tester.enterText(find.byType(TextField).first, '공종 미선택 현장');
      await tester.tap(find.text('추가'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('15').first);
      await tester.pumpAndSettle();

      expect(find.text('먼저 아래에서 공종을 선택해 주세요.'), findsOneWidget);
      final session = container.read(employerSitesProvider).processSession!;
      expect(session.paintedDrafts, isEmpty);
    });
  });

  group('스케줄 8. 작성 중 취소하면 확인창을 거친다', () {
    testWidgets('칠한 내용이 있으면 취소 확인창이 뜨고 [계속 작성]이면 유지된다', (tester) async {
      final container = await pumpCalendar(tester);
      await tester.enterText(find.byType(TextField).first, '취소 확인 현장');
      await tester.tap(find.text('추가'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('목공'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15').first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();

      expect(find.text('작성 중인 내용을 취소할까요?'), findsOneWidget);
      await tester.tap(find.text('계속 작성'));
      await tester.pumpAndSettle();
      expect(container.read(employerSitesProvider).processSession, isNotNull);

      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('취소하기'));
      await tester.pumpAndSettle();
      expect(container.read(employerSitesProvider).processSession, isNull);
    });

    testWidgets('작성한 내용이 없으면 확인창 없이 바로 닫힌다', (tester) async {
      final container = await pumpCalendar(tester);
      await tester.enterText(find.byType(TextField).first, '빈 작성 현장');
      await tester.tap(find.text('추가'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(find.text('작성 중인 내용을 취소할까요?'), findsNothing);
      expect(container.read(employerSitesProvider).processSession, isNull);
    });
  });

  group('스케줄 9. 새 현장 색상이 겹치지 않고 순차 부여된다', () {
    test('같은 달에 새 현장 7개를 만들면 0~6 색이 서로 다르게 배정된다', () {
      final notifier = EmployerSitesNotifier(initialSites: const []);
      final indices = <int>[];
      for (var i = 0; i < 7; i++) {
        notifier.beginNewSiteDraft('현장 $i');
        notifier.selectProcessToPaint('목공');
        notifier.paintDay(DateTime(2026, 12, 10 + i));
        final site = notifier.finishNewSiteDraft()!;
        indices.add(site.rainbowIndex);
      }
      expect(indices, [0, 1, 2, 3, 4, 5, 6]);
      expect(indices.toSet().length, 7);
    });

    test('기본 목업 현장들도 이번 달에서 색이 겹치지 않고, 새 현장은 빈 색을 받는다', () {
      final notifier = EmployerSitesNotifier();
      final sites = notifier.state.sites;
      // 목업 전체에서도 색은 서로 다릅니다.
      expect(sites.map((s) => s.rainbowIndex).toSet().length, sites.length);

      // 색 배정은 **같은 달** 기준입니다 — 지난달에만 있는 현장은 이번 달 색과
      // 겹쳐도 됩니다. (구름이 2차 검수 1.5로 전월 현장 목업이 늘었습니다)
      final today = DateTime.now();
      final monthSites = sites
          .where(
            (s) =>
                !s.endDate.isBefore(DateTime(today.year, today.month, 1)) &&
                !s.startDate.isAfter(DateTime(today.year, today.month + 1, 0)),
          )
          .toList();

      notifier.beginNewSiteDraft('새 현장');
      notifier.selectProcessToPaint('목공');
      notifier.paintDay(DateTime(today.year, today.month, 15));
      final created = notifier.finishNewSiteDraft()!;
      expect(
        monthSites.map((s) => s.rainbowIndex).contains(created.rainbowIndex),
        isFalse,
      );
    });
  });

  group('스케줄 10. 공종 명칭 통일', () {
    test('lib 소스의 화면 문구에 공정 표기가 남아 있지 않다', () {
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final text = entity.readAsStringSync();
        if (text.contains('공정')) offenders.add(entity.path);
      }
      expect(offenders, isEmpty);
    });

    testWidgets('팔레트·현장 카드가 공종 명칭으로 보인다', (tester) async {
      await pumpCalendar(tester);
      await tester.enterText(find.byType(TextField).first, '명칭 확인 현장');
      await tester.tap(find.text('추가'));
      await tester.pumpAndSettle();
      expect(find.textContaining('공종 팔레트'), findsOneWidget);
    });
  });

  group('스케줄 11. 공종 스케줄을 칠하는 동안 다른 현장 막대는 숨긴다', () {
    test('편집 중에는 현재 현장만, 새 현장 팔레트에서는 막대가 없다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(employerSitesProvider.notifier);
      final all = container.read(employerSitesProvider).sites;
      expect(all.length, greaterThan(1));

      notifier.enterProcessSchedule('site-1');
      expect(
        container.read(employerSitesProvider).calendarSites.map((s) => s.id),
        ['site-1'],
      );

      notifier.exitProcessSchedule();
      notifier.beginNewSiteDraft('새 현장 편집');
      expect(container.read(employerSitesProvider).calendarSites, isEmpty);

      notifier.exitProcessSchedule();
      expect(
        container.read(employerSitesProvider).calendarSites.length,
        all.length,
      );
    });
  });
}
