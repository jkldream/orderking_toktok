import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/worker/dashboard/application/worker_schedule_notifier.dart';
import 'package:order_king/features/worker/dashboard/presentation/worker_dashboard_page.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/worker_day_detail_card.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/worker_month_calendar.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/month_bar_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 기술자 '개인' — 출역 달력·날짜 상세·월 합계.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpPage(WidgetTester tester, {Size size = const Size(420, 1600)}) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: WorkerDashboardPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('목업 출역은 이번 달 12일 · 312만원 — 수입 카드와 같은 출처', () {
    final shifts = Mocks.workerShifts;
    expect(shifts, isNotEmpty);

    final days = shifts
        .map((s) => DateTime(s.date.year, s.date.month, s.date.day))
        .toSet();
    final poom = shifts.fold<double>(0, (sum, s) => sum + s.poom);
    final amount = shifts.fold<int>(0, (sum, s) => sum + s.amount);
    final paidDays = shifts
        .where((s) => s.paid)
        .map((s) => DateTime(s.date.year, s.date.month, s.date.day))
        .toSet();

    expect(days.length, 12, reason: '출역 12일');
    expect(poom, 12.0, reason: '품수 합계 12품');
    expect(amount, 3120000, reason: '노임 합계 312만원');
    expect(paidDays.length, 8, reason: '입금 확인 8일');

    final income = Mocks.workerIncome;
    expect(income.days, 12);
    expect(income.totalAmount, 3120000);
    expect(income.paidDays, 8);
    expect(income.paidAmount, 2080000);
    expect(income.upcomingDays, 4);
    expect(income.upcomingAmount, 1040000);

    // 하루에 두 현장이 겹치는 날 2일 (8일·11일)
    final perDay = <DateTime, int>{};
    for (final s in shifts) {
      final key = DateTime(s.date.year, s.date.month, s.date.day);
      perDay[key] = (perDay[key] ?? 0) + 1;
    }
    expect(perDay.values.where((n) => n == 2).length, 2);
  });

  test('연속한 날은 한 막대로 이어지고, 겹치는 날은 레인 2개로 쌓인다', () {
    final shifts = Mocks.workerShifts;
    final runs = mergeDayRuns([
      for (final s in shifts)
        MonthBarDay(
          id: WorkerMonthCalendar.siteKeyOf(s),
          day: s.day,
          color: Colors.white,
        ),
    ]);

    // 7일·8일은 같은 현장(한빛건설 봉담) 연속 → 한 막대
    final bongdam = runs.where((r) => r.id.contains('한빛건설')).toList();
    expect(
      bongdam.any((r) =>
          r.start.day == 7 && r.end.day == 8),
      isTrue,
      reason: '연속한 날은 한 막대',
    );

    // 8일이 든 주 — 겹치는 두 현장이 다른 레인
    final month = DateTime(shifts.first.date.year, shifts.first.date.month);
    final weekOf8 = monthCalendarWeeks(month).firstWhere(
      (week) => !week.isAfter(DateTime(month.year, month.month, 8)) &&
          week.add(const Duration(days: 6)).isAfter(
                DateTime(month.year, month.month, 8),
              ),
    );
    final segments = layoutWeekBarSegments(weekStart: weekOf8, runs: runs);
    final col8 = DateTime(month.year, month.month, 8).difference(weekOf8).inDays;
    final onEight = segments
        .where((s) => s.startCol <= col8 && s.endCol >= col8)
        .toList();
    final lanes = onEight.map((s) => s.lane).toSet();
    expect(onEight.length, greaterThanOrEqualTo(2));
    expect(lanes.length, greaterThanOrEqualTo(2), reason: '겹치는 날 레인 2개');
  });

  testWidgets('달력에 출역한 12일이 표시되고, 오늘 칸이 있다', (tester) async {
    await pumpPage(tester);
    final calendar = find.byType(WorkerMonthCalendar);

    // 입금 확인 완료 = 체크 8일, 체결 예정 = 점 4일
    expect(
      find.descendant(of: calendar, matching: find.byIcon(Icons.check_rounded)),
      findsNWidgets(8),
    );
    expect(
      find.descendant(of: calendar, matching: find.byIcon(Icons.circle)),
      findsNWidgets(4),
    );

    // 겹치는 주에는 아래 레인 막대가 있다
    expect(find.byKey(const ValueKey<String>('worker-bar-lane1')), findsWidgets);

    // 오늘 날짜가 격자에 있다
    expect(find.text('${DateTime.now().day}'), findsWidgets);
  });

  testWidgets('날짜를 누르면 업체·현장·공정·품수·노임·합계가 나온다', (tester) async {
    await pumpPage(tester);

    // 8일 — 오전 한빛건설, 오후 영통 (반나절 두 곳)
    final dayCell = find
        .descendant(of: find.byType(WorkerMonthCalendar), matching: find.text('8'))
        .first;
    await tester.tap(dayCell);
    await tester.pumpAndSettle();

    final detail = find.byType(WorkerDayDetailCard);
    expect(detail, findsOneWidget);

    // 업체명이 먼저 보인다
    expect(find.descendant(of: detail, matching: find.text('한빛건설')), findsOneWidget);
    expect(
      find.descendant(of: detail, matching: find.text('영통종합인테리어')),
      findsOneWidget,
    );
    // 현장 · 공정
    expect(
      find.descendant(of: detail, matching: find.text('봉담 단독주택 목공 · 목공')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: detail, matching: find.text('수원 영통 상가 인테리어 · 문틀·중문')),
      findsOneWidget,
    );
    // 반나절 노임 130,000원 ×2
    expect(
      find.descendant(of: detail, matching: find.text('0.5품 · 130,000원')),
      findsNWidgets(2),
    );
    // 그날 합계
    expect(
      find.descendant(
        of: detail,
        matching: find.text('합계 1품 · 260,000원 · 입금 확인 2건'),
      ),
      findsOneWidget,
    );
    // 업체 전화번호가 보인다 (눌러서 걸 수 있는 형태)
    expect(
      find.descendant(of: detail, matching: find.text('010-8877-1200')),
      findsOneWidget,
    );
  });

  testWidgets('월 요약 한 줄이 수입 카드와 같은 숫자다', (tester) async {
    await pumpPage(tester);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final state = container.read(workerScheduleProvider);

    expect(state.monthDayCount, 12);
    expect(state.monthPoom, 12.0);
    expect(state.monthAmount, Mocks.workerIncome.totalAmount);
    expect(state.paidDayCount, Mocks.workerIncome.paidDays);
    expect(state.paidAmount, Mocks.workerIncome.paidAmount);
    expect(state.upcomingDayCount, Mocks.workerIncome.upcomingDays);
    expect(state.upcomingAmount, Mocks.workerIncome.upcomingAmount);

    final month = state.focusedMonth.month;
    expect(
      find.text('$month월 출역 12일 · 12품 · 3,120,000원'),
      findsOneWidget,
    );
    expect(find.text('이번 달 수입'), findsOneWidget);
    expect(find.text('3,120,000원'), findsOneWidget);
    expect(find.text('입금 확인 8일 2,080,000원'), findsOneWidget);
    expect(find.text('체결 예정 4일 1,040,000원'), findsOneWidget);
  });

  testWidgets('업체 연락처가 없으면 전화 버튼 대신 연락처 없음', (tester) async {
    final shift = WorkerShiftMock(
      id: 'no-phone',
      companyName: '번호없는업체',
      employerPhone: '',
      siteName: '봉담 창고',
      processName: '목공',
      date: DateTime(2026, 12, 8),
      poom: 1.0,
      dailyWage: 260000,
      colorIndex: 0,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: WorkerDayDetailCard(date: DateTime(2026, 12, 8), shifts: [shift]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('연락처 없음'), findsOneWidget);
    expect(find.byIcon(Icons.call_outlined), findsNothing);
  });

  testWidgets('번호를 누르면 걸기 콜백이 그 번호로 불린다', (tester) async {
    final shift = WorkerShiftMock(
      id: 'call-me',
      companyName: '대성인테리어',
      employerPhone: '010-2345-6789',
      siteName: '동탄 신축 빌라 목공',
      processName: '목공',
      date: DateTime(2026, 12, 1),
      poom: 1.0,
      dailyWage: 260000,
      colorIndex: 3,
    );
    String? dialed;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: WorkerDayDetailCard(
            date: DateTime(2026, 12, 1),
            shifts: [shift],
            onCall: (phone) => dialed = phone,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('010-2345-6789'));
    await tester.pumpAndSettle();
    expect(dialed, '010-2345-6789');
  });

  testWidgets('고치기·이의 UI가 없다 (보기만)', (tester) async {
    await pumpPage(tester);

    expect(find.textContaining('이의'), findsNothing);
    expect(find.byIcon(Icons.edit), findsNothing);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
    expect(find.byIcon(Icons.add), findsNothing);
    expect(find.text('현장명 입력 후 추가'), findsNothing);
  });

  testWidgets('‹ › 로 달을 넘기면 그 달 기록이 없다고 알려 준다', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final next = DateTime(now.year, now.month + 1);
    // 달력은 그대로 있고(사용자가 돌아올 수 있게), 그 달에는 기록이 없다
    expect(find.byType(WorkerMonthCalendar), findsOneWidget);
    // 달력 제목 한 곳에만 그 달이 적힌다 (제목 줄의 월 표기는 2026-12-19 제거)
    expect(find.text('${next.year}년 ${next.month}월'), findsOneWidget);
    expect(find.text('${next.month}월에는 출역 기록이 없습니다.'), findsOneWidget);
    expect(find.text('이번 달 수입'), findsNothing);
  });

  testWidgets('갤럭시 폭(360)에서 넘침 없이 그려진다', (tester) async {
    await pumpPage(tester, size: const Size(360, 740));
    expect(tester.takeException(), isNull);

    // 날짜를 눌러 상세까지 열어도 넘치지 않는다
    final dayCell = find
        .descendant(of: find.byType(WorkerMonthCalendar), matching: find.text('8'))
        .first;
    await tester.tap(dayCell);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 끝까지 스크롤
    await tester.drag(find.byType(ListView), const Offset(0, -1200));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
