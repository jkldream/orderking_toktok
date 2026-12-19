import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/core/utils/phone_guard.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/contacts/application/directory_providers.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/employer_calendar_page.dart';
import 'package:order_king/features/employer/calendar/presentation/site_dispatch_page.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_site_card.dart';
import 'package:order_king/features/employer/company/application/company_profile_provider.dart';
import 'package:order_king/features/employer/company/presentation/company_info_page.dart';
import 'package:order_king/features/employer/contacts/presentation/employer_contacts_page.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/job_registration_page.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-18 팀장 직접 검수 40건 회귀 테스트.
///
/// [1] 스케줄 15건 · [2] 구인 15건 · [3] 인맥 6건 · [4] My 4건 중
/// 화면·계산으로 확인할 수 있는 항목을 모았습니다.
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
    Size size = const Size(900, 1600),
    ProviderContainer? container,
  }) async {
    final scope = container ?? ProviderContainer();
    if (container == null) addTearDown(scope.dispose);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(
          theme: AppTheme.dark,
          // Material 조상이 없으면 TextField가 그려지지 않습니다.
          home: Scaffold(body: page),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return scope;
  }

  SiteProcessMock process({
    String id = 'proc-1',
    String name = '목공',
    int senior = 2,
    int mid = 1,
    int junior = 0,
  }) => SiteProcessMock(
    id: id,
    name: name,
    startDate: DateTime.now(),
    endDate: DateTime.now().add(const Duration(days: 9)),
    seniorHeadcount: senior,
    midHeadcount: mid,
    juniorHeadcount: junior,
    seniorWageWon: 250000,
    midWageWon: 200000,
    juniorWageWon: 150000,
    plannedDays: 10,
  );

  EmployerSiteMock site({
    String id = 'site-1',
    String name = '검수 현장',
    List<SiteProcessMock>? processes,
  }) => EmployerSiteMock(
    id: id,
    siteName: name,
    startDate: DateTime.now(),
    endDate: DateTime.now().add(const Duration(days: 9)),
    rainbowIndex: 0,
    processes: processes ?? [process()],
  );

  // ── [1] 스케줄 ────────────────────────────────────────────────────
  group('[1] 스케줄', () {
    testWidgets('2 현장 카드 아코디언에는 편집 연필만 있고 삭제·수정 글자 버튼은 없다', (tester) async {
      await pumpPage(
        tester,
        const EmployerCalendarPage(),
        container: ProviderContainer(
          overrides: [
            employerSitesProvider.overrideWith(
              (ref) => EmployerSitesNotifier(initialSites: [site()]),
            ),
          ],
        ),
      );
      expect(find.byKey(const ValueKey('site-edit-button')), findsOneWidget);
      expect(find.text('수정'), findsNothing);
      expect(find.text('삭제'), findsNothing);
      expect(find.byKey(const ValueKey('site-color-legend')), findsNothing);
    });

    test('3 하루에 걸친 현장은 시작일 순서로 정렬된다 — 막대와 카드 순서 일치', () {
      final notifier = EmployerSitesNotifier(
        initialSites: [
          site(id: 'b', name: '나중 현장'),
          EmployerSiteMock(
            id: 'a',
            siteName: '먼저 현장',
            startDate: DateTime.now().subtract(const Duration(days: 3)),
            endDate: DateTime.now().add(const Duration(days: 4)),
            rainbowIndex: 1,
          ),
        ],
        persist: false,
      );
      addTearDown(notifier.dispose);

      final onDay = notifier.state.sitesOnSelectedDay;
      expect(onDay.map((s) => s.id).toList(), ['a', 'b']);
      expect(notifier.state.calendarSites.map((s) => s.id).toList(), [
        'a',
        'b',
      ]);
    });

    test('4 현장 추가를 시작하면 오늘 날짜 박스로 세팅된다', () {
      final notifier = EmployerSitesNotifier(initialSites: const []);
      addTearDown(notifier.dispose);
      notifier.selectDate(DateTime(2026, 7, 3));
      notifier.beginNewSiteDraft('오늘 현장');

      final today = DateTime.now();
      expect(
        notifier.state.selectedDate,
        DateTime(today.year, today.month, today.day),
      );
      expect(notifier.state.focusedMonth.month, today.month);
    });

    test('5·6 팔레트는 공종 색칠만 — 상세 설정·시뮬레이션·구인공고는 인력배치로', () async {
      // 팔레트(ProcessPalettePanel)의 콜백 계약 자체가 상세 설정·구인공고를 받지 않습니다.
      // 화면에서 그 문구들이 사라졌는지는 아래 위젯 테스트가 확인합니다.
      final notifier = EmployerSitesNotifier(initialSites: const []);
      addTearDown(notifier.dispose);
      notifier.beginNewSiteDraft('팔레트 현장');
      notifier.selectProcessToPaint('목공');
      notifier.paintDay(DateTime.now());
      final saved = notifier.finishNewSiteDraft();
      expect(saved, isNotNull);
      expect(saved!.processes.single.name, '목공');
    });

    testWidgets('5·6 팔레트에는 상세 설정·시뮬레이션·구인공고 버튼이 없다', (tester) async {
      await pumpPage(
        tester,
        const EmployerCalendarPage(),
        container: ProviderContainer(
          overrides: [
            employerSitesProvider.overrideWith(
              (ref) => EmployerSitesNotifier(initialSites: const []),
            ),
          ],
        ),
      );
      await tester.enterText(find.byType(TextField).first, '팔레트 확인');
      await tester.tap(find.text('추가'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('목공'));
      await tester.pumpAndSettle();

      expect(find.textContaining('공종 팔레트'), findsOneWidget);
      expect(find.text('공종별 상세 설정'), findsNothing);
      expect(find.text('총 공사 금액 시뮬레이션'), findsNothing);
      expect(find.text('구인공고'), findsNothing);
      expect(find.text('완료'), findsOneWidget);
    });

    testWidgets('7 인력배치 상단에 총 공사 기간과 총 일수가 보인다', (tester) async {
      final s = site();
      await pumpPage(
        tester,
        SiteDispatchPage(siteId: s.id),
        container: ProviderContainer(
          overrides: [
            employerSitesProvider.overrideWith(
              (ref) => EmployerSitesNotifier(initialSites: [s]),
            ),
          ],
        ),
      );
      final label = tester.widget<Text>(
        find.byKey(const Key('dispatch-total-period')),
      );
      expect(label.data, contains('총 10일'));
    });

    testWidgets('8 인원 옆 일당을 +/−·직접 입력으로 고치면 그대로 저장된다', (tester) async {
      final s = site();
      final container = await pumpPage(
        tester,
        SiteDispatchPage(siteId: s.id),
        container: ProviderContainer(
          overrides: [
            employerSitesProvider.overrideWith(
              (ref) => EmployerSitesNotifier(initialSites: [s]),
            ),
          ],
        ),
      );

      await tester.tap(find.byKey(const ValueKey('wage-plus-기공')));
      await tester.pumpAndSettle();
      expect(
        container
            .read(employerSitesProvider)
            .siteById(s.id)!
            .processes
            .single
            .seniorWageWon,
        300000,
      );

      await tester.enterText(
        find.byKey(const ValueKey('dispatch-wage-기공')),
        '28',
      );
      await tester.pumpAndSettle();
      expect(
        container
            .read(employerSitesProvider)
            .siteById(s.id)!
            .processes
            .single
            .seniorWageWon,
        280000,
      );
    });

    testWidgets('9·10 공고가 없으면 [구인공고 올리기] 하나만, 있으면 목록 위 [추가 구인 올리기]', (
      tester,
    ) async {
      final s = site();
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(initialSites: [s]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await pumpPage(
        tester,
        SiteDispatchPage(siteId: s.id),
        container: container,
      );

      expect(find.text('구인공고 올리기'), findsOneWidget);
      expect(find.text('추가 구인 올리기'), findsNothing);

      final now = DateTime.now();
      container
          .read(jobBoardJobsProvider.notifier)
          .addJob(
            JobPostingMock(
              id: 'job-dispatch-1',
              siteId: s.id,
              siteName: s.siteName,
              tradeName: '목공',
              region: '경기 화성',
              skillLevel: SkillLevel.senior,
              headcount: 2,
              dailyWage: 250000,
              workStartDate: now,
              workEndDate: now.add(const Duration(days: 9)),
              description: '1차',
              equipmentNeeded: const [],
              employer: Mocks.employers.first,
            ),
          );
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpPage(
        tester,
        SiteDispatchPage(siteId: s.id),
        container: container,
      );

      expect(find.text('추가 구인 올리기'), findsOneWidget);
      expect(find.text('구인공고 올리기'), findsNothing);
      expect(find.textContaining('1차 구인 ·'), findsOneWidget);
    });

    testWidgets('9 [구인공고 올리기]는 현장 데이터를 채워 작성 화면으로 넘긴다', (tester) async {
      final s = site();
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(initialSites: [s]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await pumpPage(
        tester,
        SiteDispatchPage(siteId: s.id),
        container: container,
      );

      await tester.tap(find.text('구인공고 올리기'));
      await tester.pumpAndSettle();

      final prefill = container.read(jobRegistrationPrefillProvider)!;
      expect(prefill.siteId, s.id);
      expect(prefill.senior, 2);
      expect(prefill.mid, 1);
      expect(prefill.seniorWageWon, 250000);
    });

    testWidgets('11 시뮬레이션은 현장명 아래·공종 목록 위에 있다', (tester) async {
      final s = site();
      await pumpPage(
        tester,
        SiteDispatchPage(siteId: s.id),
        container: ProviderContainer(
          overrides: [
            employerSitesProvider.overrideWith(
              (ref) => EmployerSitesNotifier(initialSites: [s]),
            ),
          ],
        ),
      );
      final card = find.byKey(const Key('dispatch-simulation-total'));
      expect(card, findsOneWidget);
      final siteName = tester.getRect(find.text(s.siteName));
      final chips = tester.getRect(find.byType(FilterChip).first);
      final cardRect = tester.getRect(card);
      expect(cardRect.top, greaterThan(siteName.top));
      expect(cardRect.bottom, lessThanOrEqualTo(chips.top));
    });

    testWidgets('13·14 체결 리스트는 1차·2차 추가로 나뉫고 옆에 기간을 적는다', (tester) async {
      final s = site();
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(initialSites: [s]),
          ),
        ],
      );
      addTearDown(container.dispose);

      final now = DateTime.now();
      JobPostingMock job(String id, int round) => JobPostingMock(
        id: id,
        siteId: s.id,
        siteName: s.siteName,
        tradeName: '목공',
        region: '경기 화성',
        skillLevel: SkillLevel.senior,
        headcount: 2,
        dailyWage: 250000,
        workStartDate: now,
        workEndDate: now.add(const Duration(days: 9)),
        description: '$round차',
        equipmentNeeded: const [],
        employer: Mocks.employers.first,
        round: round,
      );
      container.read(jobBoardJobsProvider.notifier).addJob(job('job-r1', 1));
      container.read(jobBoardJobsProvider.notifier).addJob(job('job-r2', 2));

      ContractMock contract(String id, String jobId, String worker) =>
          ContractMock(
            id: id,
            jobId: jobId,
            siteId: s.id,
            workerName: worker,
            workerPhone: '010-0000-0000',
            trade: '목공',
            startDate: now,
            endDate: now.add(const Duration(days: 9)),
            dailyWage: 250000,
          );
      container
          .read(contractsProvider.notifier)
          .add(contract('c1', 'job-r1', '일차기술자'));
      container
          .read(contractsProvider.notifier)
          .add(contract('c2', 'job-r2', '이차기술자'));

      await pumpPage(
        tester,
        SiteDispatchPage(siteId: s.id),
        container: container,
      );

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('contract-group-2차 추가')),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();

      final second = tester.widget<Text>(
        find.byKey(const ValueKey('contract-group-2차 추가')),
      );
      // ListView는 화면 밖 항목을 나중에 만들므로, 1차 묶음까지 다시 올려서 읽습니다.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('contract-group-1차')),
        -250,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      final first = tester.widget<Text>(
        find.byKey(const ValueKey('contract-group-1차')),
      );
      expect(first.data, contains('1차 · '));
      expect(first.data, contains('10일'));
      expect(second.data, contains('2차 추가 · '));
      // 2차 계약은 2차 묶음 아래에 있습니다.
      expect(find.text('일차기술자'), findsOneWidget);
      expect(find.text('이차기술자'), findsOneWidget);
    });

    testWidgets('15 인력배치 저장 값이 현장 카드 아코디언에 간략히 보인다', (tester) async {
      await pumpPage(
        tester,
        const EmployerCalendarPage(),
        container: ProviderContainer(
          overrides: [
            employerSitesProvider.overrideWith(
              (ref) => EmployerSitesNotifier(initialSites: [site()]),
            ),
          ],
        ),
      );
      expect(find.byType(EmployerSiteCard), findsOneWidget);
      // 인력배치 합계는 등급 항목마다 하나의 Text(Wrap 자식) — 항목 단위 줄바꿈
      final summary = tester.widget<Wrap>(
        find.byKey(const ValueKey('site-dispatch-summary')),
      );
      final plain = summary.children
          .whereType<Text>()
          .map((t) => t.data ?? '')
          .join(' ');
      expect(plain, contains('기공 2명 25만'));
      expect(plain, contains('준공 1명 20만'));
    });
  });

  // ── [2] 구인 ──────────────────────────────────────────────────────
  group('[2] 구인', () {
    test('닉네임 상세는 누적 구인 수 → 입금 완료 → 미지불 (품수 표기 없음)', () {
      const bundle = NicknameBundleData(
        profileId: 'e1',
        nickname: '한빛소장',
        paidCompletedCount: 12,
        unpaidCount: 1,
        totalRecruitCount: 70,
      );
      expect(bundle.factRows.map((r) => r.label).toList(), [
        '누적 구인 수',
        '입금 완료',
        '미지불',
      ]);
      expect(bundle.factRows.any((r) => r.label.contains('품수')), isFalse);
      expect(bundle.headline.contains('품'), isFalse);
      expect(bundle.headline.contains('미확인'), isFalse);
    });

    test('16 정렬 기본값은 최신순', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(jobSortOrderProvider), JobSortOrder.latest);
    });

    test('17 등급 필터는 여러 개를 함께 고를 수 있다', () {
      const filter = JobBoardFilter();
      final both = filter
          .toggleSkillLevel(SkillLevel.senior)
          .toggleSkillLevel(SkillLevel.junior);
      expect(both.skillLevels, {SkillLevel.senior, SkillLevel.junior});
      expect(both.toggleSkillLevel(SkillLevel.senior).skillLevels, {
        SkillLevel.junior,
      });
    });

    test('21 팀 단위 보기 필터는 팀 공고만 남긴다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final now = DateTime.now();
      container
          .read(jobBoardJobsProvider.notifier)
          .addJob(
            JobPostingMock(
              id: 'job-team-filter',
              siteName: '팀 모집 현장',
              tradeName: '목공',
              region: '경기 화성',
              skillLevel: SkillLevel.senior,
              headcount: 3,
              dailyWage: 260000,
              workStartDate: now.add(const Duration(days: 2)),
              workEndDate: now.add(const Duration(days: 6)),
              description: '팀 단위 모집',
              equipmentNeeded: const [],
              employer: Mocks.employers.first,
              recruitAsTeam: true,
            ),
          );
      container
          .read(jobBoardFilterProvider.notifier)
          .update(const JobBoardFilter(teamOnly: true));
      final jobs = container.read(filteredJobsProvider);
      expect(jobs, isNotEmpty);
      expect(jobs.every((j) => j.recruitAsTeam), isTrue);
      expect(jobs.map((j) => j.id), contains('job-team-filter'));
    });

    test('24 30초 급구는 UI·진입 버튼·목업에서 모두 사라졌다', () {
      final files = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
      final hits = <String>[];
      for (final file in files) {
        final text = file.readAsStringSync();
        if (text.contains('30초') || text.contains('UrgentJobSheet')) {
          hits.add(file.path);
        }
      }
      expect(hits, isEmpty, reason: '급구 시트·진입 버튼이 남아 있습니다: $hits');
      expect(Mocks.jobPostings.where((j) => j.isUrgent), isEmpty);
    });

    test('25·26·27 공고를 올리면 스케줄표에 현장·공종·인원이 함께 올라간다', () {
      final notifier = EmployerSitesNotifier(initialSites: const []);
      addTearDown(notifier.dispose);
      final start = DateTime(2027, 1, 4);
      final id = notifier.ensureSiteFromJob(
        siteName: '신규 공고 현장',
        trade: '타일',
        startDate: start,
        endDate: start.add(const Duration(days: 4)),
        senior: 2,
        mid: 1,
      );
      final created = notifier.state.siteById(id)!;
      expect(created.siteName, '신규 공고 현장');
      final p = created.processes.single;
      expect(p.name, '타일');
      expect(p.seniorHeadcount, 2);
      expect(p.midHeadcount, 1);
      expect(p.days, 5);

      // 같은 현장에 같은 공종을 다시 올리면 공종이 늘지 않고 갱신됩니다.
      final again = notifier.ensureSiteFromJob(
        siteId: id,
        siteName: '신규 공고 현장',
        trade: '타일',
        startDate: start,
        endDate: start.add(const Duration(days: 4)),
        senior: 3,
      );
      expect(again, id);
      expect(
        notifier.state.siteById(id)!.processes.where((p) => p.name == '타일'),
        hasLength(1),
      );
      expect(notifier.state.siteById(id)!.processes.single.seniorHeadcount, 3);
    });

    testWidgets('26·27·28·30 공고 작성 화면 — 현장 선택·공개/비공개·식사 고정·주차 토글', (
      tester,
    ) async {
      final s = site();
      final container = await pumpPage(
        tester,
        const JobRegistrationPage(),
        container: ProviderContainer(
          overrides: [
            employerSitesProvider.overrideWith(
              (ref) => EmployerSitesNotifier(initialSites: [s]),
            ),
          ],
        ),
      );

      // 01 현장 선택 — `[새 현장 입력] | [기존 현장 불러오기]` 두 버튼 (2026-12-19 개편).
      // 처음에는 `새 현장 입력`이고, `기존 현장 불러오기`를 눌러야 저장된 현장 목록이 열립니다.
      expect(find.byKey(const Key('job-site-mode-new')), findsOneWidget);
      expect(find.byKey(const Key('job-site-mode-saved')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('job-saved-site-picker--1')),
        findsNothing,
      );
      await tester.tap(find.byKey(const Key('job-site-mode-saved')));
      await tester.pumpAndSettle();
      final picker = find.byKey(const ValueKey('job-saved-site-picker--1'));
      expect(picker, findsOneWidget);
      await tester.tap(picker);
      await tester.pumpAndSettle();
      await tester.tap(find.text(s.siteName).last);
      await tester.pumpAndSettle();
      expect(container.read(jobRegistrationProvider).siteId, s.id);

      // 공개 / 비공개 선택은 **보류**입니다 (2026-12-18 팀장 지시) —
      // 등록 화면에는 선택 칸이 없고, 등록하는 공고는 늘 공개입니다.
      expect(find.byKey(const Key('job-visibility-private')), findsNothing);
      expect(find.byKey(const Key('job-visibility-public')), findsNothing);
      expect(find.textContaining('비공개'), findsNothing);

      // 식사 제공은 선택 옵션이 아니라 고정 표시
      await tester.scrollUntilVisible(
        find.byKey(const Key('job-meal-fixed')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('식사 제공 (기본)'), findsOneWidget);

      // 주차 가능 — 누를 때마다 상태가 확실히 바뀝니다.
      final parking = find.byKey(const Key('job-parking-chip'));
      expect(find.text('주차 불가'), findsOneWidget);
      await tester.tap(parking);
      await tester.pumpAndSettle();
      expect(container.read(jobRegistrationProvider).parkingAvailable, isTrue);
      expect(find.text('주차 가능'), findsOneWidget);
      await tester.tap(parking);
      await tester.pumpAndSettle();
      expect(container.read(jobRegistrationProvider).parkingAvailable, isFalse);
      expect(find.text('주차 불가'), findsOneWidget);
    });

    test('28 식사 제공은 언제나 true로 공고에 실린다', () {
      final notifier = JobRegistrationNotifier();
      addTearDown(notifier.dispose);
      notifier.setSiteName('식사 현장');
      notifier.setTrade('목공');
      notifier.setAddress(region: '경기 화성', addressDetail: '경기 화성시 봉담읍');
      notifier.selectPayment('당일');
      final job = notifier.buildJobPosting()!;
      expect(job.mealProvided, isTrue);
    });

    test('29 현장 설명에 전화번호가 들어오면 입력 자체가 막힌다', () {
      final guard = PhoneGuard.containsPhoneNumber;
      expect(guard('010-1234-5678 연락 주세요'), isTrue);
      expect(guard('엘리베이터 없음, 3층 자재 운반'), isFalse);

      final formatter = PhoneBlockingFormatter();
      final blocked = formatter.formatEditUpdate(
        const TextEditingValue(text: '작업 010-1234'),
        const TextEditingValue(text: '작업 010-1234-5678'),
      );
      expect(blocked.text, '작업 010-1234');
    });
  });

  // ── [3] 인맥 ──────────────────────────────────────────────────────
  group('[3] 인맥', () {
    testWidgets('31·32 상단 문구는 짧고, 화면에 A/B/C 글자가 없다', (tester) async {
      await pumpPage(tester, const EmployerContactsPage());

      expect(find.textContaining('상대에게는 보이지 않습니다'), findsNothing);
      expect(find.textContaining('나만의 비공개 장부'), findsNothing);
      // 2026-12-19 확정: 상단을 압축하고 공종은 드롭다운, 분류는 파일 책갈피 탭으로.
      expect(find.textContaining('최우선'), findsWidgets);
      expect(find.byKey(const Key('contact-trade-dropdown')), findsOneWidget);
      expect(find.byKey(const Key('contact-filter-all')), findsOneWidget);
      expect(find.byKey(const Key('contact-filter-A')), findsOneWidget);
      expect(find.byKey(const Key('contact-filter-B')), findsOneWidget);
      expect(find.byKey(const Key('contact-filter-C')), findsOneWidget);

      // 카드·상세 배지에도 코드 글자가 없습니다.
      expect(find.textContaining('최우선 A'), findsNothing);
      expect(find.textContaining('예비 B'), findsNothing);
      expect(find.textContaining('제외 C'), findsNothing);
    });

    testWidgets('33 분류별 인원 수의 합이 전체와 같다', (tester) async {
      final container = await pumpPage(tester, const EmployerContactsPage());
      final contacts = container.read(employerDirectoryProvider).contacts;
      final total = contacts.length;
      final ace = contacts.where((c) => c.grade == DirectoryGrade.ace).length;
      final reserve = contacts
          .where((c) => c.grade == DirectoryGrade.reserve)
          .length;
      final exclude = contacts
          .where((c) => c.grade == DirectoryGrade.normal)
          .length;

      expect(find.text('전체 $total'), findsOneWidget);
      expect(find.text('최우선 $ace'), findsOneWidget);
      expect(find.text('예비 $reserve'), findsOneWidget);
      expect(find.text('제외 $exclude'), findsOneWidget);
      expect(ace + reserve + exclude, total);
    });

    testWidgets('35·36(보류) 일 보내기 — 새 비공개 공고로 보내기와 고른 공고 보내기가 함께 있다', (
      tester,
    ) async {
      final container = await pumpPage(tester, const EmployerContactsPage());
      final ace = Mocks.directory.firstWhere(
        (c) => c.grade == DirectoryGrade.ace,
      );
      final now = DateTime.now();
      // 이 공종의 열린 공개 공고 하나 + 비공개 공고 하나
      container
          .read(jobBoardJobsProvider.notifier)
          .addJob(
            JobPostingMock(
              id: 'job-open-contact',
              siteName: '인맥 공개 공고',
              tradeName: ace.tradeCode,
              region: '경기 화성',
              skillLevel: SkillLevel.senior,
              headcount: 1,
              dailyWage: 250000,
              workStartDate: now.add(const Duration(days: 1)),
              workEndDate: now.add(const Duration(days: 2)),
              description: '공개',
              equipmentNeeded: const [],
              employer: Mocks.employers.first,
            ),
          );
      container
          .read(jobBoardJobsProvider.notifier)
          .addJob(
            JobPostingMock(
              id: 'job-private-contact',
              siteName: '인맥 전용',
              tradeName: ace.tradeCode,
              region: '경기 화성',
              skillLevel: SkillLevel.senior,
              headcount: 1,
              dailyWage: 250000,
              workStartDate: now.add(const Duration(days: 1)),
              workEndDate: now.add(const Duration(days: 2)),
              description: '비공개',
              equipmentNeeded: const [],
              employer: Mocks.employers.first,
              isPrivate: true,
            ),
          );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(Key('contact-propose-${ace.workerId}')));
      await tester.pumpAndSettle();

      // 보류 취지대로 16efe67 동작 — 새 비공개 공고로 바로 보내기가 살아 있습니다.
      expect(find.textContaining('새 비공개 공고로 일 보내기'), findsOneWidget);
      expect(find.byKey(const Key('propose-wage')), findsOneWidget);
      // 고른 공고 상세와 '비공개' 칩은 두지 않습니다(보류).
      expect(find.byKey(const Key('propose-selected-detail')), findsNothing);
      expect(find.text('비공개'), findsNothing);
      // 비공개 공고는 고를 수 있는 목록에 올라오지 않습니다.
      expect(
        find.byKey(const Key('propose-existing-job-private-contact')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('propose-existing-job-open-contact')),
        findsOneWidget,
      );
    });
  });

  // ── [4] My ────────────────────────────────────────────────────────
  group('[4] My', () {
    test('37·38 활동 지역은 구 단위로 최대 5곳까지 등록된다', () {
      final base = CompanyProfile(
        companyName: '봉담 인테리어',
        managerName: '홍길동',
        phone: '010-1234-5678',
      );
      expect(base.regions, isEmpty);
      expect(base.canAddRegion, isTrue);

      var profile = base.withRegionAdded((sido: '경기', sigungu: '화성시'));
      profile = profile.withRegionAdded((sido: '경기', sigungu: '수원시'));
      profile = profile.withRegionAdded((sido: '서울', sigungu: '강남구'));
      profile = profile.withRegionAdded((sido: '인천', sigungu: '부평구'));
      profile = profile.withRegionAdded((sido: '부산', sigungu: '해운대구'));
      expect(profile.regions, hasLength(5));
      expect(profile.canAddRegion, isFalse);

      // 5곳을 넘기면 더 넣지 않습니다.
      final over = profile.withRegionAdded((sido: '대구', sigungu: '수성구'));
      expect(over.regions, hasLength(5));

      // 빼기·자리 바꾸기도 됩니다.
      final removed = profile.withoutRegion(0);
      expect(removed.regions.first.sigungu, '수원시');
      final replaced = profile.withRegionAt(0, (sido: '경기', sigungu: '용인시'));
      expect(replaced.regions.first.sigungu, '용인시');

      // JSON 왕복에서도 지역 목록이 남습니다.
      final restored = CompanyProfile.fromJson(profile.toJson());
      expect(restored.regions, hasLength(5));
      expect(restored.regions.first.sido, '경기');
    });

    testWidgets('37·38 회사 정보 화면에 활동 지역 추가 버튼과 구 선택 칸이 있다', (tester) async {
      await pumpPage(tester, const CompanyInfoPageHost());
      expect(find.byKey(const Key('company-add-region')), findsOneWidget);
      expect(
        find.byKey(const Key('region-gu-경기-화성시-활동 지역 1 · 시/군/구')),
        findsOneWidget,
      );
      expect(find.textContaining('최대 5곳'), findsWidgets);
    });
  });
}

/// 회사 정보 화면을 그대로 띄우는 얇은 껍데기 (Scaffold·앱바 포함 화면)
class CompanyInfoPageHost extends StatelessWidget {
  const CompanyInfoPageHost({super.key});

  @override
  Widget build(BuildContext context) => const CompanyInfoPage();
}
