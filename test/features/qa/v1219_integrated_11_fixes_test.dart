import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/persistence/ok_local_codec.dart';
import 'package:order_king/core/persistence/ok_local_store.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/contacts/presentation/widgets/contact_filter_widgets.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/common/job_board/presentation/job_board_page.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/employer_calendar_page.dart';
import 'package:order_king/features/employer/calendar/presentation/site_dispatch_page.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_month_calendar.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_site_card.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/site_quick_add_bar.dart';
import 'package:order_king/features/employer/contacts/presentation/employer_contacts_page.dart';
import 'package:order_king/features/employer/job_manage/presentation/employer_job_status_page.dart';
import 'package:order_king/features/worker/contacts/application/worker_directory_provider.dart';
import 'package:order_king/features/worker/contacts/presentation/worker_contacts_page.dart';
import 'package:order_king/features/worker/dashboard/application/worker_schedule_notifier.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/worker_month_calendar.dart';
import 'package:order_king/features/worker/jobs/presentation/job_seeking_history_page.dart';
import 'package:order_king/features/worker/team/application/team_tab_provider.dart';
import 'package:order_king/features/worker/team/presentation/widgets/team_month_calendar_section.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/widgets/month_calendar_parts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-19 통합 수정 회귀 테스트 — 새 수정 2건 + 업체 모드 검수 9건·확인 1건 + 책갈피 탭 통일.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    Size size = const Size(420, 1400),
    AppMode? mode,
  }) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    if (mode != null) container.read(modeProvider.notifier).setMode(mode);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const OrderKingApp(),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Finder navLabel(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  // ─────────────────────────────────────────────────────────────────
  // A. 첫 실행 정렬 버튼 (Material Chip 폰트 캐시 잘림 수정)
  // ─────────────────────────────────────────────────────────────────
  group('A. 워커 일감 게시판 정렬 버튼', () {
    testWidgets('정렬 버튼은 Chip을 쓰지 않고 라벨이 버튼 안에 온전히 들어간다', (tester) async {
      final container = await pumpApp(
        tester,
        mode: AppMode.worker,
        size: const Size(360, 800),
      );
      final board = find.byType(JobBoardPage).first;

      expect(
        find.descendant(of: board, matching: find.byType(ChoiceChip)),
        findsNothing,
        reason: '웹 첫 로드에서 라벨을 잘라 버리던 Material ChoiceChip을 쓰지 않는다',
      );

      for (final (key, label) in [
        (const Key('job-sort-latest'), '최신순'),
        (const Key('job-sort-startDate'), '시작일순'),
      ]) {
        final chip = find.descendant(of: board, matching: find.byKey(key));
        expect(chip, findsOneWidget, reason: '$key');
        final labelFinder = find.descendant(
          of: board,
          matching: find.text(label),
        );
        expect(labelFinder, findsOneWidget, reason: label);
        final chipRect = tester.getRect(chip);
        final textRect = tester.getRect(labelFinder);
        expect(textRect.left, greaterThanOrEqualTo(chipRect.left - 0.5));
        expect(textRect.right, lessThanOrEqualTo(chipRect.right + 0.5));
      }

      await tester.tap(find.byKey(const Key('job-sort-startDate')));
      await tester.pumpAndSettle();
      expect(container.read(jobSortOrderProvider), JobSortOrder.startDate);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // B. 업체·개인·팀 월 달력 통일
  // ─────────────────────────────────────────────────────────────────
  group('B. 월 달력 통일 (이어지는 막대 + 막대 안 이름 + 월 이동)', () {
    testWidgets('개인 달력 — 막대 안에 현장명, 월 이동은 다음 달 1일을 자동 선택', (tester) async {
      final container = await pumpApp(
        tester,
        mode: AppMode.worker,
        size: const Size(420, 1400),
      );
      await tapAt(tester, navLabel('개인'));

      final cal = find.byType(WorkerMonthCalendar);
      expect(cal, findsOneWidget);
      final bars = find.descendant(of: cal, matching: find.byType(MonthBar));
      expect(bars, findsWidgets, reason: '업체 달력과 같은 막대(MonthBar)를 쓴다');
      expect(
        MonthCalendarBarMetrics.barHeight,
        EmployerMonthCalendar.siteBarHeight,
      );
      expect(
        find.descendant(of: cal, matching: find.textContaining('봉담')),
        findsWidgets,
        reason: '막대 안에 현장명이 찍힌다',
      );

      final before = container.read(workerScheduleProvider);
      await tester.tap(
        find.descendant(of: cal, matching: find.byIcon(Icons.chevron_right)),
      );
      await tester.pumpAndSettle();
      final after = container.read(workerScheduleProvider);
      final next = DateTime(
        before.focusedMonth.year,
        before.focusedMonth.month + 1,
      );
      expect(after.focusedMonth, next);
      expect(after.selectedDate, DateTime(next.year, next.month, 1));
      expect(find.text('이번 달 수입'), findsNothing);
      expect(find.text('${next.month}월에는 출역 기록이 없습니다.'), findsOneWidget);
    });

    testWidgets('팀 달력 — 오더 막대=현장명, 근무한 날 막대=팀원 이름, 월 이동 시 요약도 그 달 기준', (
      tester,
    ) async {
      final container = await pumpApp(
        tester,
        mode: AppMode.worker,
        size: const Size(420, 1700),
      );
      await tapAt(tester, navLabel('팀'));

      final section = find.byType(TeamMonthCalendarSection);
      expect(section, findsOneWidget);
      expect(
        find.descendant(of: section, matching: find.byType(MonthBar)),
        findsWidgets,
      );
      final orderBarLabels = tester
          .widgetList<MonthBar>(
            find.descendant(of: section, matching: find.byType(MonthBar)),
          )
          .map((b) => b.label)
          .toList();
      expect(orderBarLabels.any((l) => l.contains('봉담 다가구주택')), isTrue);

      // 근무한 날 보기 — 막대에 팀원 이름
      await tapAt(tester, find.byKey(const Key('team-calendar-tab-worked')));
      final memberBarLabels = tester
          .widgetList<MonthBar>(
            find.descendant(of: section, matching: find.byType(MonthBar)),
          )
          .map((b) => b.label)
          .toSet();
      expect(
        memberBarLabels.any(const {'김성호', '박정수', '이현우', '최민재'}.contains),
        isTrue,
        reason: '근무한 날 보기 막대에는 팀원 이름: $memberBarLabels',
      );

      // 오더 보기로 돌아가 월 이동 — 다음 달 1일 자동 선택
      await tapAt(tester, find.byKey(const Key('team-calendar-tab-order')));
      final monthBefore = container.read(teamCalendarMonthProvider);
      await tapAt(tester, find.byKey(const Key('team-calendar-next')));
      final next = DateTime(monthBefore.year, monthBefore.month + 1);
      expect(container.read(teamCalendarMonthProvider), next);
      expect(find.text('${next.year}년 ${next.month}월'), findsOneWidget);
      expect(
        find.byKey(const Key('team-cal-day-site-box-title')),
        findsOneWidget,
        reason: '다음 달 1일이 자동 선택되어 그날 현장 박스가 뜬다',
      );
      expect(find.text('1/1 현장 박스'), findsOneWidget);

      // 정산 요약(총 지급액)도 같은 달 기준으로 함께 바뀐다 — 다음 달 배정은 0
      final now = DateTime.now();
      final monthName = next.year == now.year
          ? '${next.month}월'
          : '${next.year}년 ${next.month}월';
      expect(find.text('이번 달 총 지급액 (팀원)'), findsNothing);
      expect(find.text('$monthName 총 지급액 (팀원)'), findsOneWidget);
      expect(find.text('0원'), findsWidgets);
    });

    testWidgets('업체 달력 — 좁은 막대는 글자를 `…`로 줄여 잘리지 않는다', (tester) async {
      final today = DateTime.now();
      final site = EmployerSiteMock(
        id: 's-narrow',
        siteName: '평택 고덕 신축 목공',
        startDate: DateTime(today.year, today.month, 10),
        endDate: DateTime(today.year, today.month, 10),
        rainbowIndex: 0,
      );
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(initialSites: [site]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.binding.setSurfaceSize(const Size(360, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(body: SafeArea(child: EmployerCalendarPage())),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bar = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>).value.startsWith('site-bar-s-narrow-'),
      );
      expect(bar, findsWidgets);
      final label = find.descendant(of: bar.first, matching: find.byType(Text));
      expect(label, findsOneWidget);
      final text = tester.widget<Text>(label);
      expect(text.data, '평택 고덕 신축 목공');
      expect(text.maxLines, 1);
      expect(text.softWrap, isFalse);
      expect(
        text.overflow,
        TextOverflow.ellipsis,
        reason: '2026-12-19 조민2 검수 10 — Text의 말줄임에 맡긴다',
      );
      expect(
        tester.getRect(label).width,
        lessThanOrEqualTo(tester.getRect(bar.first).width + 0.5),
      );
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // C. 업체 모드 검수 9건 · 확인 1건
  // ─────────────────────────────────────────────────────────────────
  group('C1. 현장 카드 — 제목 탭→인력배치, 펼침은 화살표, 배치 이름, 인원 기준 라벨', () {
    testWidgets('카드 제목을 누르면 인력배치로 가고, 펼침은 화살표 버튼으로 한다', (tester) async {
      await pumpApp(tester, mode: AppMode.order, size: const Size(420, 1600));
      await tapAt(tester, navLabel('현장'));

      final title = find.descendant(
        of: find.byType(EmployerSiteCard),
        matching: find.text('봉담 다가구주택 목공'),
      );
      expect(title, findsWidgets);
      final card = find.ancestor(
        of: title.first,
        matching: find.byType(EmployerSiteCard),
      );

      // 배치 줄 — 팀원 배치(비공개 계약)는 이름 대신 등급으로 구분해 보여 줍니다.
      expect(
        find.descendant(of: card, matching: find.textContaining('기공 팀원')),
        findsWidgets,
      );
      expect(
        find.descendant(of: card, matching: find.textContaining('기공 팀원 2명')),
        findsOneWidget,
        reason: '같은 등급·같은 기간 팀원은 한 묶음으로',
      );
      // 인원 숫자 기준 라벨
      expect(
        find.descendant(
          of: card,
          matching: find.textContaining('인력배치 합계(전체 공종)'),
        ),
        findsOneWidget,
        reason: '카드의 인원 숫자는 전체 공종 합계임을 밝힌다',
      );

      // 펼침은 화살표 버튼 — 페이지 이동 없이 상세가 열립니다.
      await tester.tap(
        find.descendant(
          of: card,
          matching: find.byKey(const ValueKey('site-expand-toggle')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SiteDispatchPage), findsNothing);
      expect(find.textContaining('오늘 · 전체 공종 합계'), findsWidgets);

      // 제목(카드)을 누르면 인력배치 페이지로 이동
      await tester.tap(title.first);
      await tester.pumpAndSettle();
      expect(find.byType(SiteDispatchPage), findsOneWidget);
      expect(find.textContaining('이 공종 필요 인원 · 일당'), findsOneWidget);
      expect(find.textContaining('전체 공종 합계'), findsWidgets);
      expect(find.textContaining('공종'), findsWidgets);
    });
  });

  group('C2. 현장명 입력줄 — 포커스 시 키보드·하단에 가리지 않게 스크롤', () {
    testWidgets('360dp·키보드가 올라온 화면에서 입력창에 포커스하면 보이는 자리로 올라온다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const keyboard = 260.0;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 640),
                viewInsets: EdgeInsets.only(bottom: keyboard),
              ),
              child: const Scaffold(
                body: SafeArea(child: EmployerCalendarPage()),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 입력줄까지 스크롤해 내려온 뒤 포커스합니다.
      await tester.scrollUntilVisible(
        find.byType(SiteQuickAddBar),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final field = find.byType(TextField);
      expect(field, findsOneWidget);
      final widget = tester.widget<TextField>(field);
      expect(widget.scrollPadding.bottom, greaterThanOrEqualTo(96));

      await tester.enterText(field, '새 현장');
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byType(SiteQuickAddBar));
      final visibleBottom = 640 - keyboard;
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(
        rect.bottom,
        lessThanOrEqualTo(visibleBottom),
        reason: '키보드(260)가 올라와도 입력줄이 가리지 않는 자리로 올라온다',
      );
    });
  });

  group('C3. 구인 숫자 기준 통일', () {
    testWidgets('필터를 걸면 마감 숫자도 같은 기준으로 바뀌고, 초기화는 필터+정렬을 함께 푼다', (tester) async {
      final container = await pumpApp(
        tester,
        mode: AppMode.order,
        size: const Size(420, 1600),
      );
      await tapAt(tester, navLabel('구인'));

      // 목업 7건 − 정원 충족 자동 마감(job-1 · filled) − 지난 공고(team-job-2) = 모집 중 5건.
      // 정원 충족(job-1)은 `체결 마감` 워터마크 목록으로, 지난 공고(team-job-2)는
      // `마감·지난 공고`로 따로 보여 줍니다 (2026-12-19 워터마크 개편).
      expect(find.textContaining('구인공고 5건'), findsOneWidget);
      expect(find.textContaining('체결 마감 1건'), findsOneWidget);
      expect(find.textContaining('· 마감 1건'), findsOneWidget);

      // 도배 필터 — 활성 1건(job-3), 마감은 없음(마감 공고는 목공 job-1·team-job-2)
      container
          .read(jobBoardFilterProvider.notifier)
          .update(const JobBoardFilter(trade: '도배'));
      await tester.pumpAndSettle();
      expect(container.read(archivedJobsFilteredProvider), isEmpty);
      expect(find.textContaining('구인공고 1건'), findsOneWidget);
      expect(find.textContaining('마감 1건'), findsNothing);

      // 필터 + 시작일순 → 초기화 버튼이 무엇을 푸는지 이름에 적고, 누르면 둘 다 기본값
      container
          .read(jobSortOrderProvider.notifier)
          .select(JobSortOrder.startDate);
      await tester.pumpAndSettle();
      expect(find.text('필터·정렬 초기화'), findsOneWidget);
      await tester.tap(find.text('필터·정렬 초기화'));
      await tester.pumpAndSettle();
      expect(container.read(jobBoardFilterProvider).hasAny, isFalse);
      expect(container.read(jobSortOrderProvider), JobSortOrder.latest);
    });

    testWidgets('내 구인 현황 — 내 공고만 보이고 탭 숫자 = 카드 수, 책갈피 탭 패턴', (tester) async {
      final container = await pumpApp(
        tester,
        mode: AppMode.order,
        size: const Size(420, 1600),
      );
      await tapAt(tester, navLabel('구인'));
      final statusButton = find.byKey(const Key('job-board-employer-status'));
      expect(statusButton, findsOneWidget);
      await tester.tap(statusButton);
      await tester.pumpAndSettle();

      expect(find.byType(EmployerJobStatusPage), findsOneWidget);
      expect(find.byType(ContactBookmarkTabs), findsOneWidget);

      final myJobs = container
          .read(jobBoardJobsProvider)
          .where(
            (j) =>
                !j.isHidden &&
                j.employer.profileId == Mocks.myEmployerBundle.profileId,
          )
          .toList();
      expect(myJobs.length, 5, reason: '목업에서 내가 올린 공고 5건');

      // 게시판 카드의 회사명 = My 회사명 (확인 1건 정합성)
      expect(myJobs.first.employer.nickname, Mocks.myProfile.companyName);
      final otherCompany = container
          .read(jobBoardJobsProvider)
          .firstWhere((j) => j.id == 'job-6');
      expect(
        otherCompany.employer.nickname,
        isNot(Mocks.myProfile.companyName),
      );

      // 내 구인 현황에는 내 공고만 — 다른 회사 공고(job-6)는 빠진다.
      expect(
        find.byKey(const Key('employer-status-job-job-1')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('employer-status-job-job-6')), findsNothing);

      // 탭 숫자(모집중·지원) = 그 탭의 모집중 카드 수와 같다
      final openCount = myJobs
          .where((j) => j.isRecruitActiveOn(DateTime.now()))
          .length;
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('employer-stage-recruiting')),
          matching: find.text('$openCount'),
        ),
        findsOneWidget,
      );
      final rows = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>).value.startsWith(
              'employer-status-job-job-',
            ),
      );
      // 모집중 탭 카드 = 모집 중 openCount개 + 아래 `마감·지난 공고` 묶음(정원 충족 job-1) 1건
      expect(rows, findsNWidgets(myJobs.length));
      expect(
        find.byKey(const Key('employer-status-closed-header')),
        findsOneWidget,
      );
      expect(find.text('마감·지난 공고 1건'), findsOneWidget);
      // 단계 이름은 숫자와 다른 Text라 이름 그대로 찾을 수 있다
      expect(find.text('모집중·지원'), findsOneWidget);
    });
  });

  group('C4. 인맥 숫자·공종 범위', () {
    testWidgets('업체 인맥 — 필터 시 표시 인원/저장 인원을 함께, 공종은 저장된 것만', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: Scaffold(body: EmployerContactsPage())),
        ),
      );
      await tester.pumpAndSettle();

      final total = Mocks.directory.length;
      expect(find.text('$total명 저장'), findsOneWidget);

      await tester.tap(find.byKey(const Key('contact-trade-dropdown')));
      await tester.pumpAndSettle();
      final trades = Mocks.directory.map((c) => c.tradeCode).toSet();
      for (final t in trades) {
        expect(find.byKey(Key('contact-trade-$t')), findsOneWidget);
      }
      expect(
        find.byKey(const Key('contact-trade-철거')),
        findsNothing,
        reason: '내 인맥에 실제로 저장된 공종만 올라간다(18개 전체가 아님)',
      );

      await tester.tap(find.byKey(const Key('contact-trade-목공')));
      await tester.pumpAndSettle();
      final shown = Mocks.directory.where((c) => c.tradeCode == '목공').length;
      expect(find.text('표시 $shown명 / 저장 $total명'), findsOneWidget);
    });

    testWidgets('워커 인맥 — 공종 필터가 책갈피 숫자에도 반영된다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.binding.setSurfaceSize(const Size(420, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: WorkerContactsPage())),
        ),
      );
      await tester.pumpAndSettle();

      final visible = container.read(workerDirectoryProvider).visibleContacts;
      final trades = visible.map((c) => c.tradeCode).toSet().toList();
      expect(find.text('${visible.length}명 저장'), findsOneWidget);

      await tester.tap(find.byKey(const Key('worker-contact-trade-dropdown')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(Key('worker-contact-trade-${trades.first}')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(Key('worker-contact-trade-${trades.first}')));
      await tester.pumpAndSettle();

      final filtered = visible.where((c) => c.tradeCode == trades.first).length;
      expect(find.text('전체 $filtered'), findsOneWidget);
      expect(
        find.text('표시 $filtered명 / 저장 ${visible.length}명'),
        findsOneWidget,
      );
    });
  });

  group('C5. 공종 표기 · My 진입/평판 단위', () {
    test('공종 표기는 모두 `샷시` — `삿시`가 남아 있지 않다', () {
      expect(Mocks.tradeOptions, contains('샷시'));
      expect(Mocks.tradeOptions, isNot(contains('삿시')));
      expect(Mocks.registerTradeOptions, contains('샷시'));
      expect(Mocks.registerTradeOptions, isNot(contains('삿시')));
      for (final job in Mocks.jobPostings) {
        expect(job.tradeName, isNot('삿시'));
      }
    });

    testWidgets('업체 My — 진입은 프로필 카드 하나로, 평판 숫자에 단위(건)', (tester) async {
      await pumpApp(tester, mode: AppMode.order, size: const Size(420, 1400));
      await tapAt(tester, navLabel('My'));

      expect(find.byKey(const Key('my-profile-card')), findsOneWidget);
      expect(find.text('회사 정보'), findsNothing, reason: '중복 진입 행을 정리했다');
      expect(find.text('입금 완료 86건'), findsOneWidget);
      expect(find.text('미지불 0건'), findsOneWidget);

      await tester.tap(find.byKey(const Key('my-profile-card')));
      await tester.pumpAndSettle();
      expect(find.text('사업자등록번호 (선택)'), findsOneWidget);
    });

    testWidgets('워커 My — 진입은 프로필 카드 하나로', (tester) async {
      await pumpApp(tester, mode: AppMode.worker, size: const Size(420, 1400));
      await tapAt(tester, navLabel('My'));

      expect(find.byKey(const Key('my-profile-card')), findsOneWidget);
      expect(find.text('내 프로필'), findsNothing);
      expect(find.text('체결 12건'), findsOneWidget);

      await tester.tap(find.byKey(const Key('my-profile-card')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('worker-profile-name')), findsOneWidget);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // D. 책갈피 탭 패턴 통일 (구인·구직 현황 / 내 구인 현황 / 팀 탭)
  // ─────────────────────────────────────────────────────────────────
  group('D. 파일 책갈피 탭 통일', () {
    testWidgets('개인·팀 구인구직 현황 — 네 단계 탭이 파일 책갈피 탭으로', (tester) async {
      await pumpApp(tester, mode: AppMode.worker, size: const Size(420, 1400));
      await tapAt(tester, navLabel('개인'));
      await tapAt(tester, find.byKey(const Key('personal-jobseeking-button')));
      expect(find.byType(JobSeekingHistoryPage), findsOneWidget);
      expect(find.byType(ContactBookmarkTabs), findsOneWidget);
      for (final (key, label) in [
        ('worker-stage-applied', '지원·제안'),
        ('worker-stage-hired', '체결확정'),
        ('worker-stage-paymentDue', '입금대기'),
        ('worker-stage-done', '완료'),
      ]) {
        final tab = find.byKey(ValueKey<String>(key));
        expect(tab, findsOneWidget, reason: key);
        expect(
          find.descendant(of: tab, matching: find.text(label)),
          findsOneWidget,
          reason: label,
        );
        expect(tester.getRect(tab).right, lessThanOrEqualTo(420));
      }
    });

    testWidgets('팀 탭 — 달력 보기 탭과 하위 탭도 파일 책갈피 탭으로', (tester) async {
      await pumpApp(tester, mode: AppMode.worker, size: const Size(420, 1600));
      await tapAt(tester, navLabel('팀'));

      final calTabs = find.byKey(const Key('team-calendar-tabs'));
      expect(calTabs, findsOneWidget);
      expect(tester.widget(calTabs), isA<ContactBookmarkTabs>());
      for (final label in ['현장 일정', '출역한 날', '출역 + 배치 예정']) {
        expect(
          find.descendant(of: calTabs, matching: find.text(label)),
          findsOneWidget,
        );
      }

      final subTabs = find.byKey(const Key('team-sub-tabs'));
      expect(subTabs, findsOneWidget);
      expect(tester.widget(subTabs), isA<ContactBookmarkTabs>());
      for (final label in ['정산', '팀원', '공고·초대']) {
        expect(
          find.descendant(of: subTabs, matching: find.text(label)),
          findsOneWidget,
        );
      }
      await tapAt(tester, find.byKey(const Key('team-tab-members')));
      expect(find.text('팀원 단가·발자취'), findsOneWidget);
    });

    testWidgets('360dp — 팀 달력·탭·개인 달력이 넘치지 않는다', (tester) async {
      await pumpApp(tester, mode: AppMode.worker, size: const Size(360, 740));
      await tapAt(tester, navLabel('팀'));
      expect(tester.takeException(), isNull);
      await tapAt(tester, navLabel('개인'));
      expect(tester.takeException(), isNull);
      expect(find.byType(WorkerMonthCalendar), findsOneWidget);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // E. 확인 1건 — 목업 회사명 정합성
  // ─────────────────────────────────────────────────────────────────
  group('E. 목업 회사명 정합성', () {
    test('내 공고( job-1..5 )는 모두 내 회사(봉담 인테리어) 명의다', () {
      for (final id in ['job-1', 'job-2', 'job-3', 'job-4', 'job-5']) {
        final job = Mocks.jobPostings.firstWhere((j) => j.id == id);
        expect(job.employer.profileId, Mocks.myEmployerBundle.profileId);
        expect(job.employer.nickname, Mocks.myProfile.companyName);
      }
      final other = Mocks.jobPostings.firstWhere((j) => j.id == 'job-6');
      expect(other.employer.profileId, isNot(Mocks.myEmployerBundle.profileId));
      // 내 업체도 목업 업체 목록에 포함된다.
      expect(
        Mocks.employers.map((e) => e.profileId),
        contains(Mocks.myEmployerBundle.profileId),
      );
    });

    test('기기에 남은 옛 목업 공고(job-1)는 내 회사 명의로 맞춰지고, 남의 공고는 그대로', () async {
      final legacy = Mocks.jobPostings
          .map(
            (j) => j.id == 'job-1'
                ? j.copyWith(
                    employer: const NicknameBundleData(
                      profileId: 'emp-1',
                      nickname: '한빛소장',
                      role: BundleRole.employer,
                      paidCompletedCount: 129,
                      unpaidCount: 1,
                      totalRecruitCount: 130,
                      statsMonth: '2026-12',
                    ),
                  )
                : j,
          )
          .map(OkLocalCodec.jobToJson)
          .toList();
      SharedPreferences.setMockInitialValues({
        OkLocalStore.jobsKey: jsonEncode(legacy),
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(jobBoardJobsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 40));

      final jobs = container.read(jobBoardJobsProvider);
      expect(
        jobs.firstWhere((j) => j.id == 'job-1').employer.nickname,
        '봉담 인테리어',
      );
      expect(
        jobs.firstWhere((j) => j.id == 'job-1').employer.totalRecruitCount,
        Mocks.myEmployerBundle.totalRecruitCount,
        reason: '옛 저장값에도 누적 구인 수가 새 목업과 맞게 채워진다',
      );
      expect(
        jobs.firstWhere((j) => j.id == 'job-6').employer.nickname,
        isNot('봉담 인테리어'),
        reason: '다른 회사 공고는 건드리지 않는다',
      );
    });
  });
}
