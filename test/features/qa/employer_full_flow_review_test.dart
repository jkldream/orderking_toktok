import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/employer_calendar_page.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_site_card.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/mini_calendar_popover.dart';
import 'package:order_king/shared/widgets/nickname_bundle.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 구름이(Muse) '업체 전체 과정 검수'(8건) + '업체 모드 추가 검수'(6건) 회귀 테스트.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  DateTime day(int offset) {
    final now = DateTime.now();
    final d = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(Duration(days: offset));
    return d;
  }

  EmployerSiteMock site({
    String id = 's-1',
    String name = '검수 현장',
    DateTime? start,
    DateTime? end,
    int color = 0,
    List<SiteProcessMock> processes = const [],
  }) => EmployerSiteMock(
    id: id,
    siteName: name,
    startDate: start ?? day(-3),
    endDate: end ?? day(1),
    rainbowIndex: color,
    processes: processes,
  );

  Future<ProviderContainer> pumpPage(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(420, 2200),
    List<Override> overrides = const [],
  }) async {
    final container = ProviderContainer(overrides: overrides);
    addTearDown(container.dispose);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(body: SafeArea(child: page)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  // ── 묶음 A ──────────────────────────────────────────────────────
  group('A1 필수값 검증', () {
    test('공고 등록은 상세 주소가 비면 등록을 막는다', () {
      final n = JobRegistrationNotifier();
      n.setSiteName('검수 현장');
      n.setTrade('목공');
      n.setAddress(region: '서울 강남', addressDetail: '');
      n.selectPayment('당일');
      n.setEmployerName('홍길동');
      n.setEmployerPhone('010-1234-5678');

      expect(n.state.canSubmit, isFalse);
      expect(n.state.missingLabels, contains('기본 주소'));

      n.setAddress(region: '서울 강남', addressDetail: '역삼동 123');
      expect(n.state.canSubmit, isTrue);
    });

    test('팔레트는 필요 인원이 비어 있으면 저장 항목으로 잡는다', () {
      final session = ProcessScheduleSession(
        siteId: '',
        siteName: '검수 현장',
        drafts: {
          '목공': const ProcessPaintDraft(name: '목공', dayKeys: {20261215}),
        },
        isNewSite: true,
      );
      expect(session.unstaffedProcessNames, contains('목공'));
      expect(session.blockingLabels.join(), contains('필요 인원(목공)'));

      final staffed = ProcessScheduleSession(
        siteId: '',
        siteName: '검수 현장',
        drafts: {
          '목공': const ProcessPaintDraft(
            name: '목공',
            dayKeys: {20261215},
            seniorHeadcount: 1,
          ),
        },
        isNewSite: true,
      );
      expect(staffed.blockingLabels, isEmpty);
    });

    testWidgets('현장 간편 추가에서 빈 이름은 막는다', (tester) async {
      final container = await pumpPage(tester, const EmployerCalendarPage());
      await tester.enterText(find.byType(TextField).first, '   ');
      await tester.tap(find.text('추가'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('quick-add-error')), findsOneWidget);
      expect(
        container.read(employerSitesProvider).sites.length,
        Mocks.sites.length,
      );
    });
  });

  group('A2 지원자 수 일치', () {
    test('한 공고의 지원자 수는 어느 화면에서나 같은 계산값을 쓴다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final counts = container
          .read(applicationsProvider.notifier)
          .countsForJob('job-1');
      // job-1 — 확정 2 · 만료 2(이미 체결된 건 1 + 정원 충족 모집 마감 1) = 4명 (목업 supportCount 4와 같음)
      // 정원 충족 자동 마감 통일로 남은 대기 지원(app-10)도 시드부터 `만료 · 모집 마감`입니다.
      expect(counts.total, 4);
      expect(counts.hired, 2);
      expect(counts.closed, 2);
      expect(counts.waiting, 0);
      expect(counts.cardLabel, '지원자 4명');
      expect(counts.siteChipLabel, '지원자 4명');

      final job = container
          .read(jobBoardJobsProvider)
          .firstWhere((j) => j.id == 'job-1');
      expect(job.supportCount, counts.total);
    });
  });

  group('A3 등급 불일치 채용 차단', () {
    JobPostingMock jobOf({
      required List<GradeRequirement> grades,
      int headcount = 1,
    }) => JobPostingMock(
      id: 'job-grade',
      siteName: '등급 검수 현장',
      tradeName: '목공',
      region: '서울 강남',
      skillLevel: SkillLevel.junior,
      headcount: headcount,
      dailyWage: 200000,
      workStartDate: day(2),
      workEndDate: day(4),
      description: '',
      equipmentNeeded: const [],
      employer: Mocks.employers.first,
      gradeRequirements: grades,
    );

    JobApplication applicationOf(String tier) => JobApplication(
      id: 'app-grade-$tier',
      jobId: 'job-grade',
      workerName: '등급 지원자',
      trade: '목공',
      techTier: tier,
      phone: '010-1111-2222',
      appliedAt: DateTime.now(),
      status: ApplicationStatus.applied,
    );

    test('모집하지 않는 등급은 잔여 자리 0이고 채용·제안·지원이 모두 막힌다', () {
      final job = jobOf(
        grades: const [
          GradeRequirement(
            skillLevel: SkillLevel.junior,
            headcount: 1,
            dailyWageWon: 150000,
          ),
        ],
      );
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [job]),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(ref, initial: [applicationOf('기공')]),
          ),
        ],
      );
      addTearDown(container.dispose);

      final applications = container.read(applicationsProvider.notifier);
      expect(applications.isGradeMismatch(job, '기공'), isTrue);
      expect(applications.seatsLeftForGrade(job, '기공'), 0);
      expect(applications.hire('app-grade-기공'), HireOutcome.gradeNotRecruited);
      expect(applications.sendOffers(job.id, ['app-grade-기공']), isEmpty);

      // 지원도 막힙니다 (지원 이력이 없는 새 창구에서 확인).
      final fresh = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [job]),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(ref, initial: const []),
          ),
        ],
      );
      addTearDown(fresh.dispose);
      expect(
        fresh
            .read(applicationsProvider.notifier)
            .apply(job, phone: '010-1111-2222', techTier: '기공'),
        ApplyOutcome.gradeNotRecruited,
      );
    });

    test('모집 등급이면 그 등급 자리 안에서 채용된다', () {
      final job = jobOf(
        grades: const [
          GradeRequirement(
            skillLevel: SkillLevel.senior,
            headcount: 1,
            dailyWageWon: 250000,
          ),
        ],
      );
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [job]),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(ref, initial: [applicationOf('기공')]),
          ),
        ],
      );
      addTearDown(container.dispose);
      expect(
        container.read(applicationsProvider.notifier).hire('app-grade-기공'),
        HireOutcome.hired,
      );
    });
  });

  group('A4 품수·진행률 계산', () {
    test('진행률·지난 일수는 날짜에서 다시 세고, 기간이 지나면 100%다', () {
      final inProgress = site(start: day(-3), end: day(1));
      expect(inProgress.totalDays, 5);
      expect(inProgress.elapsedDaysOn(DateTime.now()), 4);
      expect(inProgress.progressPercentOn(DateTime.now()), 80);

      final ended = site(start: day(-10), end: day(-5));
      expect(ended.progressPercentOn(DateTime.now()), 100);
      expect(ended.remainingDaysOn(DateTime.now()), 0);
      expect(ended.phaseOn(DateTime.now()), SitePhase.ended);
    });

    test('카드의 총 투입 품수는 계획(공종)과 실적(계약·품수장부)을 나눠 센다', () {
      final target = site(
        processes: [
          SiteProcessMock(
            id: 'p-1',
            name: '목공',
            startDate: day(-3),
            endDate: day(1),
            seniorHeadcount: 2,
            midHeadcount: 1,
          ),
        ],
      );
      final contract = ContractMock(
        id: 'c-1',
        jobId: 'j-1',
        siteId: target.id,
        workerName: '김성호',
        workerPhone: '010-1111-1111',
        trade: '목공',
        techTier: '기공',
        startDate: day(-2),
        endDate: day(0),
        dailyWage: 250000,
      );
      final metrics = SiteMetrics.of(
        site: target,
        contracts: [contract],
        poom: PoomLedgerNotifier(persist: false),
        today: DateTime.now(),
      );

      expect(metrics.plannedPoomByGrade['기공'], 10); // 2명 × 5일
      expect(metrics.plannedPoomByGrade['준공'], 5); // 1명 × 5일
      expect(metrics.plannedPoom, 15);
      // 오늘까지 3일(2·1·0일 전) × 1.0품
      expect(metrics.actualPoomByGrade['기공'], 3);
      expect(metrics.actualLaborWon, 750000);
    });
  });

  group('A5 비용 일치', () {
    test('예산 = 공종별 인건비 + 자재비, 상세 설정과 같은 식이다', () {
      final target = site(
        processes: [
          SiteProcessMock(
            id: 'p-1',
            name: '목공',
            startDate: day(-1),
            endDate: day(1),
            seniorHeadcount: 1,
            seniorWageWon: 250000,
            materialCostWon: 1000000,
          ),
          SiteProcessMock(
            id: 'p-2',
            name: '전기',
            startDate: day(-1),
            endDate: day(0),
            midHeadcount: 1,
            midWageWon: 200000,
            materialCostWon: 500000,
          ),
        ],
      );
      final metrics = SiteMetrics.of(
        site: target,
        contracts: const [],
        poom: PoomLedgerNotifier(persist: false),
        today: DateTime.now(),
      );

      // 목공 1명 × 3일 × 25만 = 75만, 전기 1명 × 2일 × 20만 = 40만
      expect(metrics.plannedLaborWon, 1150000);
      expect(metrics.plannedMaterialWon, 1500000);
      expect(metrics.budgetWon, 2650000);
      expect(target.plannedBudgetWon, metrics.budgetWon);
      expect(target.processes.map((p) => p.name), containsAll(['목공', '전기']));
      expect(
        target.processes.fold<int>(0, (sum, p) => sum + p.laborCostWon),
        metrics.plannedLaborWon,
      );
    });
  });

  group('A6 입금 처리 검증', () {
    test('이미 표시한 계약은 다시 표시하지 않고, 0품만 있는 계약은 정산 대상이 아니다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final contracts = container.read(contractsProvider.notifier);

      final ended = Mocks.contracts.firstWhere(
        (c) => !DateTime.now().isBefore(c.endDate),
      );
      expect(
        contracts.markPaymentSent(ended.id, '당일'),
        PaymentMarkOutcome.sent,
      );
      expect(
        contracts.markPaymentSent(ended.id, '당일'),
        PaymentMarkOutcome.alreadySent,
      );

      // 0품만 있는 계약 — 정산 대상이 없습니다.
      final zero = ContractMock(
        id: 'c-zero',
        jobId: 'j-zero',
        siteId: 's-zero',
        workerName: '휴무 기술자',
        workerPhone: '010-1111-1111',
        trade: '목공',
        startDate: day(-2),
        endDate: day(-1),
        dailyWage: 200000,
        workDays: {day(-2): 0, day(-1): 0},
      );
      contracts.add(zero);
      expect(
        contracts.markPaymentSent('c-zero', '당일'),
        PaymentMarkOutcome.noPayableDays,
      );
      expect(contracts.byId('c-zero')!.paymentSent, isFalse);
    });
  });

  group('A7 현장·공고 마감', () {
    test('현장을 마감하면 배지가 마감으로 바뀌고 마감을 되돌릴 수 있다', () {
      final notifier = EmployerSitesNotifier(
        initialSites: [site(id: 's-close', name: '마감할 현장')],
      );
      addTearDown(notifier.dispose);

      notifier.closeSite('s-close');
      final closed = notifier.state.siteById('s-close')!;
      expect(closed.isClosed, isTrue);
      expect(closed.phaseOn(DateTime.now()), SitePhase.closed);
      expect(closed.statusLabelOn(DateTime.now()), contains('마감'));

      notifier.reopenSite('s-close');
      expect(notifier.state.siteById('s-close')!.isClosed, isFalse);
    });

    test('공고를 마감하면 활성 목록에서 빠지고 마감 목록으로 간다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final jobs = container.read(jobBoardJobsProvider.notifier);
      // 목업 7건 − 정원 충족 자동 마감(job-1) − 지난 공고(team-job-2) = 모집 중 5건
      expect(container.read(filteredJobsProvider).length, 5);

      expect(jobs.closeJob('job-2'), isTrue);
      final active = container.read(filteredJobsProvider).map((j) => j.id);
      expect(active, isNot(contains('job-2')));
      expect(
        container.read(archivedJobsProvider).map((j) => j.id),
        contains('job-2'),
      );
      expect(jobs.byId('job-2')!.status, JobPostStatus.closed);
    });
  });

  group('A8 새로고침 후 저장', () {
    test('등록한 현장과 공고는 기기에 남아 새 목업으로 다시 열어도 살아 있다', () async {
      final first = ProviderContainer();
      first.read(employerSitesProvider.notifier).addSite('저장 확인 현장');
      first
          .read(jobBoardJobsProvider.notifier)
          .addJob(
            JobPostingMock(
              id: 'job-saved',
              siteName: '저장 확인 현장',
              tradeName: '목공',
              region: '서울 강남',
              skillLevel: SkillLevel.senior,
              headcount: 1,
              dailyWage: 250000,
              workStartDate: day(3),
              workEndDate: day(5),
              description: '',
              equipmentNeeded: const [],
              employer: Mocks.employers.first,
            ),
          );
      await pumpEventQueue();
      first.dispose();

      // 새로고침 = 새 컨테이너 (같은 기기 저장소를 다시 읽습니다)
      final second = ProviderContainer();
      addTearDown(second.dispose);
      // 창구를 먼저 만들어 두고(저장소 읽기 시작) 기다립니다.
      second.read(employerSitesProvider);
      second.read(jobBoardJobsProvider);
      await pumpEventQueue();

      expect(
        second.read(employerSitesProvider).sites.map((s) => s.siteName),
        contains('저장 확인 현장'),
      );
      expect(
        second.read(jobBoardJobsProvider).map((j) => j.id),
        contains('job-saved'),
      );
    });
  });

  // ── 묶음 B ──────────────────────────────────────────────────────
  group('B9 지난 현장 표시', () {
    testWidgets('끝난 현장은 진행 중이 아니라 공사 완료로 뜬다', (tester) async {
      await pumpPage(
        tester,
        const EmployerCalendarPage(),
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(
              initialSites: [
                site(id: 's-done', name: '끝난 현장', start: day(-9), end: day(-4)),
              ],
            ),
          ),
        ],
      );
      // 오늘 날짜로 그 현장이 잡히지 않으므로 시작일로 옮겨 카드를 봅니다.
      final card = find.byType(EmployerSiteCard);
      expect(card, findsNothing);

      // 달력 막대 누르기 → 그 현장 날짜로 이동 + 카드 펼침
      final bar = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>).value.startsWith('site-bar-s-done-'),
      );
      await tester.tap(bar.first);
      await tester.pumpAndSettle();

      expect(find.textContaining('공사 완료'), findsWidgets);
      expect(find.textContaining('진행 중'), findsNothing);
      // 진행률은 100%
      expect(find.textContaining('100%'), findsWidgets);
    });
  });

  group('B10 지난 공고·버튼 가림', () {
    test('근무일이 지난 공고는 활성 목록에 없고, 지원 버튼도 잠긴다', () {
      final today = DateTime.now();
      final past = JobPostingMock(
        id: 'job-past',
        siteName: '지난 공고',
        tradeName: '목공',
        region: '서울 강남',
        skillLevel: SkillLevel.senior,
        headcount: 1,
        dailyWage: 250000,
        workStartDate: day(-2),
        workEndDate: day(1),
        description: '',
        equipmentNeeded: const [],
        employer: Mocks.employers.first,
      );
      expect(past.isRecruitActiveOn(today), isFalse);
      expect(past.statusLabelOn(today), '마감');

      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [past]),
          ),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(filteredJobsProvider), isEmpty);
      expect(container.read(archivedJobsProvider), hasLength(1));
    });

    testWidgets('업체 구인 목록은 아래 FAB 에 가리지 않게 여유를 둔다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('구인'),
        ),
      );
      await tester.pumpAndSettle();

      final list = tester.widget<ListView>(
        find.byKey(const ValueKey('job-board-list')),
      );
      final padding = list.padding as EdgeInsets;
      expect(padding.bottom, greaterThanOrEqualTo(96));
    });
  });

  group('B11 인맥 달력 연월', () {
    testWidgets('닉네임 덩어리 상세의 달력 제목에 연월이 찍힌다', (tester) async {
      final now = DateTime.now();
      final bundle = NicknameBundleData(
        profileId: 'p-1',
        nickname: '김성호',
        role: BundleRole.worker,
        monthAvailability: [
          for (var d = 1; d <= 5; d++)
            ScheduleDayMark(
              date: DateTime(now.year, now.month, d),
              isAvailable: d.isEven,
            ),
        ],
      );
      await pumpPage(
        tester,
        SingleChildScrollView(child: NicknameBundleDetail(data: bundle)),
      );

      expect(find.text('${now.year}년 ${now.month}월 일정'), findsOneWidget);
    });

    testWidgets('미니 달력 팝오버에 연월 헤더가 있고 달을 옮기면 따라 바뀐다', (tester) async {
      await pumpPage(
        tester,
        Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => MiniCalendarPopover.show(
                context,
                title: '가용 일정',
                marks: const [],
                focusedDay: DateTime(2026, 12, 10),
              ),
              child: const Text('열기'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();

      expect(find.text('2026년 12월'), findsWidgets);
      await tester.tap(find.byTooltip('다음 달'));
      await tester.pumpAndSettle();
      expect(find.text('2027년 1월'), findsWidgets);
    });
  });

  group('B12 My 정산 현황·알림 분리', () {
    test('정산 현황은 입금을 기다리는 현장 카드를 펼친다', () {
      final notifier = EmployerSitesNotifier(
        initialSites: [
          site(id: 's-plain', name: '일반 현장', start: day(-1), end: day(2)),
          EmployerSiteMock(
            id: 's-pay',
            siteName: '정산 현장',
            startDate: day(-5),
            endDate: day(-1),
            rainbowIndex: 1,
            awaitingPayment: true,
          ),
        ],
      );
      addTearDown(notifier.dispose);

      final target = notifier.siteToSettle(DateTime.now());
      expect(target?.id, 's-pay');
      notifier.focusSite('s-pay');
      expect(notifier.state.expandedSiteId, 's-pay');
      expect(notifier.state.selectedDate, isNotNull);
    });

    test('업체 모드 알림함에는 기술자 알림이 섞이지 않는다', () {
      final center = NotificationCenter();
      addTearDown(center.dispose);

      center.emit(
        kind: AlertKind.offerReceived, // 기술자에게 오는 체결 요청
        title: '체결 요청',
        body: '먼저 수락하면 확정',
      );
      center.emit(
        kind: AlertKind.applicationReceived, // 업체에게 오는 지원
        title: '지원이 들어왔습니다',
        body: '목공 1명',
      );

      expect(center.itemsFor(isWorker: false).map((n) => n.title), [
        '지원이 들어왔습니다',
      ]);
      expect(center.itemsFor(isWorker: true).map((n) => n.title), ['체결 요청']);
      expect(center.unreadCountFor(isWorker: false), 1);
      expect(center.unreadCountFor(isWorker: true), 1);
    });

    testWidgets('My > 정산 현황을 누르면 업체 스케줄 탭으로 간다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('My'),
        ),
      );
      await tester.pumpAndSettle();

      // 2026-12-18 팀장 직접 검수 39: 업체 My의 정산 현황 행은 삭제되었습니다.
      // 정산은 스케줄 탭의 현장 카드에서 보고, 알림은 따로 쌓입니다.
      expect(find.byKey(const Key('my-settlement')), findsNothing);
      expect(find.byKey(const Key('my-notifications')), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        3,
        reason: 'My 탭에 머물러야 합니다',
      );
    });
  });

  group('B13 현장 색 범례·삭제 버튼 정리', () {
    testWidgets('달력 아래 색 범례는 없고 막대가 현장 이름을 직접 든다', (tester) async {
      await pumpPage(
        tester,
        const EmployerCalendarPage(),
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(
              initialSites: [
                site(
                  id: 's-label',
                  name: '막대 이름 현장',
                  start: day(-2),
                  end: day(6),
                ),
              ],
            ),
          ),
        ],
      );
      expect(find.byKey(const ValueKey('site-color-legend')), findsNothing);
      expect(find.text('막대 이름 현장'), findsWidgets);
    });

    testWidgets('카드 겉면에는 삭제 버튼이 없고 편집 시트 안에 있다', (tester) async {
      await pumpPage(
        tester,
        const EmployerCalendarPage(),
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(
              initialSites: [site(id: 's-edit', name: '편집 현장')],
            ),
          ),
        ],
      );
      expect(find.byKey(const ValueKey('site-delete-button')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('site-edit-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('site-edit-delete')), findsOneWidget);
      expect(find.byKey(const Key('site-edit-close')), findsOneWidget);
    });
  });

  group('B14 파스텔 최종 15색 팔레트 (v1.12.1)', () {
    test('15색 모두 파스텔 톤이고 색은 서로 겹치지 않는다', () {
      expect(SiteColorPalette.paletteLength, 15);
      expect(SiteColorPalette.pastelCount, 15);
      final unique = SiteColorPalette.colors.map((c) => c.toARGB32()).toSet();
      expect(unique.length, 15);
      final inkUnique = SiteColorPalette.inks.map((c) => c.toARGB32()).toSet();
      expect(inkUnique.length, 15);
    });

    testWidgets('현장 색 선택 모달은 15색을 모두 보여 준다', (tester) async {
      await pumpPage(
        tester,
        const EmployerCalendarPage(),
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(
              initialSites: [site(id: 's-color', name: '색 현장')],
            ),
          ),
        ],
      );
      await tester.tap(find.byKey(const ValueKey('site-edit-button')));
      await tester.pumpAndSettle();
      // 편집 시트의 색 동그라미 → 팔레트 모달
      await tester.tap(find.byKey(const Key('site-edit-color')));
      await tester.pumpAndSettle();
      expect(find.text('현장 색상'), findsOneWidget);
      expect(
        find.byType(InkWell),
        findsAtLeastNWidgets(SiteColorPalette.paletteLength),
      );
    });
  });
}
