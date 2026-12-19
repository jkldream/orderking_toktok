import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/router/app_router.dart';
import 'package:order_king/core/router/home_url_sync.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/admin/application/operator_role_provider.dart';
import 'package:order_king/features/worker/contacts/presentation/worker_contacts_page.dart';
import 'package:order_king/features/worker/dashboard/application/worker_schedule_notifier.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/worker_month_calendar.dart';
import 'package:order_king/features/worker/dashboard/presentation/worker_dashboard_page.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/providers/nav_provider.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:order_king/shared/widgets/job_card.dart';
import 'package:order_king/shared/widgets/month_bar_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 기술자 모드 1차 검수(구름이, 2026-12-17) 8건의 회귀 테스트.
///
/// - 3.2-1/3.2-2 내 스케줄 달력 막대가 날짜 **아래**, 색·겹침 범례, 팀 달력과 같은 규칙
/// - 3.4-1 팀 페이지 하위 탭 [정산 | 팀원 | 일정 | 공고·초대] · 초대/나가기 한곳
/// - 0-1 탭마다 주소가 달라지고, 주소로 열면 그 탭이 열린다
/// - 0-2 기술자로 바꾸면 첫 탭 `일감`
/// - 3.1-1 일감 카드 업체 통계가 항목 사이에서만 줄바꿈
/// - 3.3-1 인맥 상태 칩이 폰 폭에서도 잘리지 않음
/// - 3.5-1 일반 사용자 My에는 `관리자` 행이 없고, 운영자 역할일 때만 보임
/// - 3.5-2 모드 설명이 지금 모드와 전환 대상을 함께 표시
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  Finder navLabel(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  Future<void> switchMode(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(of: find.byType(ModeSwitcher), matching: find.text(label)),
    );
    await tester.pumpAndSettle();
  }

  /// 앱 전체(라우터 포함)를 띄우고 컨테이너를 돌려줍니다.
  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    Size size = const Size(900, 1600),
    List<Override> overrides = const [],
  }) async {
    final container = ProviderContainer(overrides: overrides);
    addTearDown(container.dispose);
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

  // ── 0-1 주소 · 뒤로 가기 ──────────────────────────────────────────
  group('0-1 탭마다 주소가 다르다', () {
    testWidgets('탭을 옮기면 주소의 mode·tab이 함께 바뀐다', (tester) async {
      final record = RecordingHomeUrlSync();
      await pumpApp(
        tester,
        overrides: [homeUrlSyncProvider.overrideWithValue(record)],
      );

      // 스펙 1.1 (v1.9.0): 앱을 열면 첫 화면은 게시판 — 업체 모드 구인(1)입니다.
      // 처음 한 번은 지금 기록을 덮어쓴다.
      expect(record.last, '/home?mode=order&tab=1');
      expect(record.replaces.first, isTrue);

      await tester.tap(navLabel('현장'));
      await tester.pumpAndSettle();
      expect(record.last, '/home?mode=order&tab=0');

      await tester.tap(navLabel('구인'));
      await tester.pumpAndSettle();
      expect(record.last, '/home?mode=order&tab=1');

      await switchMode(tester, '워커');
      expect(record.last, '/home?mode=worker&tab=0');

      await tester.tap(navLabel('개인'));
      await tester.pumpAndSettle();
      expect(record.last, '/home?mode=worker&tab=1');

      await tester.tap(navLabel('팀'));
      await tester.pumpAndSettle();
      expect(record.last, '/home?mode=worker&tab=2');

      await tester.tap(navLabel('인맥'));
      await tester.pumpAndSettle();
      expect(record.last, '/home?mode=worker&tab=3');

      // 뒤로 가기로 돌아올 수 있게, 처음 이후에는 기록을 쌓는다(replace=false).
      expect(record.replaces.skip(1).every((r) => r == false), isTrue);
      // 화면도 그대로 그 탭이다 (주소를 쓰면서 화면을 다시 태우지 않는다).
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        3,
      );
    });

    testWidgets('주소로 들어오면(북마크·뒤로 가기) 그 탭이 바로 열린다', (tester) async {
      final container = await pumpApp(tester);
      final router = container.read(routerProvider);

      // 북마크: 기술자 팀 탭
      router.go('/home?mode=worker&tab=2');
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2,
      );
      expect(find.byKey(const Key('team-sub-tabs')), findsOneWidget);

      // 뒤로 가기: 앞 주소(기술자 내 스케줄)로 돌아온다
      router.go('/home?mode=worker&tab=1');
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      expect(container.read(navIndexProvider), 1);

      // 모드까지 주소에서 따라온다 — 업체 4탭 My
      router.go('/home?mode=order&tab=3');
      await tester.pumpAndSettle();
      expect(container.read(modeProvider), AppMode.order);
      expect(container.read(navIndexProvider), 3);
      expect(find.text('세무 내보내기'), findsOneWidget);
    });
  });

  // ── 0-2 기술자 전환 첫 탭 ─────────────────────────────────────────
  group('0-2 기술자로 바꾸면 첫 탭은 일감', () {
    testWidgets('업체 스케줄에서 바꿔도 내 스케줄이 아니라 일감', (tester) async {
      final container = await pumpApp(tester);
      // 첫 화면은 게시판(업체 탭 1) — 스케줄 탭으로 옮긴 뒤 모드를 바꿉니다.
      expect(container.read(navIndexProvider), 1);
      await tester.tap(navLabel('현장'));
      await tester.pumpAndSettle();
      expect(container.read(navIndexProvider), 0);

      await switchMode(tester, '워커');
      expect(container.read(modeProvider), AppMode.worker);
      expect(container.read(navIndexProvider), 0);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );
      // 일감 = 구인공고 게시판 + 내 일감 현황
      expect(find.textContaining('구인공고'), findsWidgets);
      expect(find.text('이번 달 수입'), findsNothing);
    });

    testWidgets('마지막 모드(last_mode)를 기억해 기술자로 다시 열린다', (tester) async {
      SharedPreferences.setMockInitialValues({
        'ok_start_passed': true,
        'ok_first_run_guide_seen': true,
        'last_mode': 'WORKER',
      });
      final container = await pumpApp(tester);

      expect(container.read(modeProvider), AppMode.worker);
      expect(container.read(navIndexProvider), 0);
      for (final label in ['일감', '개인', '팀', '인맥', 'My']) {
        expect(navLabel(label), findsOneWidget, reason: label);
      }
    });
  });

  // ── 3.1-1 업체 통계 줄바꿈 ────────────────────────────────────────
  group('3.1-1 일감 카드 업체 통계', () {
    testWidgets('폰 폭에서도 사실 숫자가 항목 사이에서만 끊긴다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final job = Mocks.jobPostings.firstWhere(
        (j) => j.employer.role.label == '업체',
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(
              body: SingleChildScrollView(
                child: JobCard(job: job, expanded: false, onToggle: () {}),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 항목별로 그려진다 — "…품 · 누적"처럼 숫자 묶음이 중간에서 끊기지 않는다.
      final factsKey = ValueKey<String>(
        'nickname-facts-${job.employer.profileId}',
      );
      expect(find.byKey(factsKey), findsOneWidget);
      for (final fact in job.employer.headlineFacts) {
        final finder = find.text(fact);
        expect(finder, findsOneWidget, reason: fact);
        final box = tester.getRect(finder);
        expect(box.right, lessThanOrEqualTo(360), reason: '$fact 잘림 없음');
      }
      expect(find.textContaining('품 · 누적'), findsNothing);
    });
  });

  // ── 3.2-1 · 3.2-2 막대 위치와 범례 ────────────────────────────────
  group('3.2 내 스케줄 달력', () {
    Future<void> pumpWorkerPage(
      WidgetTester tester, {
      Size size = const Size(420, 1600),
    }) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(
              body: WorkerDashboardPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('막대가 날짜 숫자 아래에 있고, 색·겹침 범례가 있다', (tester) async {
      await pumpWorkerPage(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(WorkerDashboardPage)),
      );
      final month = container.read(workerScheduleProvider).focusedMonth;
      final weeks = monthCalendarWeeks(month);

      // 첫 주: 날짜 숫자 줄이 먼저, 그 아래에 막대 줄.
      final weekStart = weeks.first;
      final weekKey = ValueKey<String>(
        'worker-week-${weekStart.year.toString().padLeft(4, '0')}-'
        '${weekStart.month.toString().padLeft(2, '0')}-'
        '${weekStart.day.toString().padLeft(2, '0')}',
      );
      final barsKey = ValueKey<String>(
        'worker-week-bars-${weekStart.year.toString().padLeft(4, '0')}-'
        '${weekStart.month.toString().padLeft(2, '0')}-'
        '${weekStart.day.toString().padLeft(2, '0')}',
      );
      expect(find.byKey(weekKey), findsOneWidget);
      expect(find.byKey(barsKey), findsOneWidget);

      final dayNumber = find.descendant(
        of: find.byKey(weekKey),
        matching: find.text('${month.day == 1 ? 1 : 1}'),
      );
      expect(dayNumber, findsWidgets);
      final dayBottom = tester.getRect(dayNumber.first).bottom;
      final barsTop = tester.getRect(find.byKey(barsKey)).top;
      expect(
        barsTop,
        greaterThanOrEqualTo(dayBottom - 1),
        reason: '막대는 날짜 숫자 아래',
      );

      // 범례 — 막대 색(현장)과 겹침(두 줄)
      expect(find.byKey(const Key('worker-legend-bar-color')), findsOneWidget);
      expect(find.byKey(const Key('worker-legend-overlap')), findsOneWidget);
      expect(
        find.text(WorkerMonthCalendar.barColorLegend),
        findsOneWidget,
      );
      expect(find.text(WorkerMonthCalendar.overlapLegend), findsOneWidget);
      // 입금·체결 표시 범례도 그대로 (요약 카드에도 같은 말이 있어 findsWidgets)
      expect(find.text('입금 확인 완료'), findsWidgets);
    });

    testWidgets('팀 달력도 막대가 날짜 아래이고 색·겹침 범례가 있다', (tester) async {
      final container = await pumpApp(tester);
      await switchMode(tester, '워커');
      await tester.tap(navLabel('팀'));
      await tester.pumpAndSettle();
      // 팀 월 달력은 하위 탭이 아니라 페이지 맨 위에 항상 있다 (검수안 4).

      final dayText = find.descendant(
        of: find.byKey(const Key('team-cal-day-10')),
        matching: find.text('10'),
      );
      expect(dayText, findsOneWidget);
      // 2026-12-19 통일 — 팀 달력도 업체·개인처럼 주별 기간 막대가 날짜 숫자 아래에 있고,
      // 막대 안에 이름이 찍힙니다.
      final now = DateTime.now();
      final month = DateTime(now.year, now.month);
      final day10 = DateTime(now.year, now.month, 10);
      final weekOf10 = monthCalendarWeeks(month).firstWhere(
        (w) => !w.isAfter(day10) && w.add(const Duration(days: 6)).isAfter(day10),
      );
      final weekBars = find.byKey(
        ValueKey<String>(
          'team-week-bars-${weekOf10.year}-${weekOf10.month}-${weekOf10.day}',
        ),
      );
      expect(weekBars, findsOneWidget);
      expect(
        tester.getRect(weekBars).top,
        greaterThanOrEqualTo(tester.getRect(dayText).bottom - 1),
        reason: '팀 달력도 색 막대는 날짜 아래',
      );
      expect(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key as ValueKey<String>).value.startsWith('team-cal-bar-'),
        ),
        findsWidgets,
      );

      expect(
        find.byKey(const Key('team-calendar-legend-color')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('team-calendar-legend-overlap')),
        findsOneWidget,
      );
      expect(find.text('색이 여러 줄 = 그날 겹침'), findsOneWidget);
      expect(container.read(navIndexProvider), 2);
    });
  });

  // ── 3.3-1 인맥 상태 칩 잘림 ──────────────────────────────────────
  group('3.3-1 인맥 필터 칩', () {
    testWidgets('폰 폭(360)에서 압축 상단(공종 드롭다운·파일 책갈피 탭)이 넘치지 않는다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(body: WorkerContactsPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 공종은 `전체 공종 ▾` 드롭다운 하나로 접었습니다 (2026-12-19 확정).
      final dropdown = find.byKey(const Key('worker-contact-trade-dropdown'));
      expect(dropdown, findsOneWidget);
      // 분류는 파일 책갈피(인덱스) 탭 한 줄 — 전체 · 최우선 · 예비 · 제외 · 숨긴
      for (final key in [
        const Key('worker-contact-filter-all'),
        const Key('worker-contact-filter-A'),
        const Key('worker-contact-filter-B'),
        const Key('worker-contact-filter-C'),
        const Key('worker-contact-filter-hidden'),
      ]) {
        expect(find.byKey(key), findsOneWidget, reason: '$key');
        final rect = tester.getRect(find.byKey(key));
        expect(rect.left, greaterThanOrEqualTo(0), reason: '$key');
        expect(rect.right, lessThanOrEqualTo(360), reason: '$key 잘림 없음');
      }
      final dropRect = tester.getRect(dropdown);
      expect(dropRect.left, greaterThanOrEqualTo(0));
      expect(dropRect.right, lessThanOrEqualTo(360));
      // 책갈피 탭은 한 줄에 오른쪽으로 붙습니다 (세로로 쌓이지 않음)
      final all = tester.getRect(find.byKey(const Key('worker-contact-filter-all')));
      final hidden = tester.getRect(
        find.byKey(const Key('worker-contact-filter-hidden')),
      );
      expect((hidden.top - all.top).abs(), lessThan(4));

      // 드롭다운을 열면 저장된 인맥에 실제 있는 공종만 항목으로 나옵니다.
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('worker-contact-trade-all')), findsOneWidget);
      final trades = Mocks.workerContacts.map((c) => c.tradeCode).toSet();
      for (final trade in trades) {
        expect(find.byKey(Key('worker-contact-trade-$trade')), findsOneWidget);
      }
    });
  });

  // ── 3.4-1 팀 하위 탭 · 중복 제거 ─────────────────────────────────
  group('3.4-1 팀 페이지 하위 탭', () {
    testWidgets('탭 3개로 나뉘고, 초대·나가기가 한곳에만 있다', (tester) async {
      final container = await pumpApp(tester);
      await switchMode(tester, '워커');
      await tester.tap(navLabel('팀'));
      await tester.pumpAndSettle();

      final tabs = find.byKey(const Key('team-sub-tabs'));
      expect(tabs, findsOneWidget);
      // 일정 탭은 없어졌고(달력은 맨 위), 정산·팀원·공고·초대 세 탭만 남는다.
      for (final label in ['정산', '팀원', '공고·초대']) {
        expect(
          find.descendant(of: tabs, matching: find.text(label)),
          findsOneWidget,
          reason: label,
        );
      }

      // 초대 버튼은 [공고·초대] 탭 한 곳에만.
      expect(find.text('팀원 초대'), findsNothing);
      await tester.tap(find.byKey(const Key('team-tab-jobs')));
      await tester.pumpAndSettle();
      expect(find.text('팀원 초대'), findsOneWidget);
      expect(find.byKey(const Key('team-invite-button')), findsOneWidget);

      // 나가기·해산도 같은 탭 한 곳에만 (제목 + 버튼이 한 구역).
      expect(find.byKey(const Key('team-leave-button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('team-tab-settlement')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('team-leave-button')), findsNothing);
      expect(container.read(navIndexProvider), 2);
    });
  });

  // ── 3.5-1 관리자 행은 운영자만 ───────────────────────────────────
  group('3.5-1 My 관리자 행', () {
    testWidgets('일반 기술자에게는 보이지 않고, 운영자 역할이면 보인다', (tester) async {
      final container = await pumpApp(tester);
      await switchMode(tester, '워커');
      await tester.tap(navLabel('My'));
      await tester.pumpAndSettle();

      await tester.dragUntilVisible(
        find.byKey(const Key('my-withdraw')),
        find.byKey(const Key('my-scroll')),
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(find.text('관리자'), findsNothing);
      expect(find.byKey(const Key('my-admin')), findsNothing);

      // 운영자 역할을 켜면 행이 생긴다 (실서비스에서는 계정 역할에서 온다).
      container.read(operatorRoleProvider.notifier).state = true;
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('my-admin')), findsOneWidget);
      expect(find.text('관리자'), findsOneWidget);
    });

    testWidgets('설정에서 운영자 역할을 켜고 끌 수 있다', (tester) async {
      final container = await pumpApp(tester);
      await tester.tap(navLabel('My'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('설정'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('settings-operator-role')), findsOneWidget);
      expect(find.text('꺼짐 · 일반 사용자 화면(관리자 행 없음)'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('operator-role-switch')));
      await tester.pumpAndSettle();
      expect(container.read(operatorRoleProvider), isTrue);
      expect(find.text('켜졌음 · My에 [관리자] 행이 보입니다'), findsOneWidget);
    });
  });

  // ── 폰 폭(360dp) 넘침 없음 ─────────────────────────────────────
  group('폰 폭 360dp', () {
    testWidgets('팀 하위 탭 3개·My·개인이 넘치지 않는다', (tester) async {
      await pumpApp(tester, size: const Size(360, 740));
      await switchMode(tester, '워커');

      await tester.tap(navLabel('팀'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final tabs = find.byKey(const Key('team-sub-tabs'));
      for (final label in ['정산', '팀원', '공고·초대']) {
        final rect = tester.getRect(
          find.descendant(of: tabs, matching: find.text(label)),
        );
        expect(rect.left, greaterThanOrEqualTo(0), reason: label);
        expect(rect.right, lessThanOrEqualTo(360), reason: '$label 잘림 없음');
      }

      await tester.tap(navLabel('개인'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(WorkerMonthCalendar), findsOneWidget);

      await tester.tap(navLabel('My'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('my-scroll')), findsOneWidget);
    });
  });

  // ── 3.5-2 모드 설명 문구 ────────────────────────────────────────
  // 2026-12-18 팀장 직접 검수 39: 업체 모드 My의 모드 전환 행은 없앴습니다.
  // 기술자 모드 My에는 그대로 남아 있고, 업체↔기술자 전환은 상단 스위처로 합니다.
  group('3.5-2 모드 설명 문구', () {
    testWidgets('업체 My에는 전환 행이 없고, 기술자 My에는 지금 모드와 대상을 함께 적는다', (tester) async {
      await pumpApp(tester);
      await tester.tap(navLabel('My'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('my-mode-switch')), findsNothing);

      await switchMode(tester, '워커');
      await tester.tap(navLabel('My'));
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.byKey(const Key('my-mode-switch')),
        find.byKey(const Key('my-scroll')),
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(find.text('업체 모드로 전환'), findsOneWidget);
      expect(find.text('지금은 워커 화면 · 누르면 업체 화면으로 바뀝니다'), findsOneWidget);
    });
  });
}
