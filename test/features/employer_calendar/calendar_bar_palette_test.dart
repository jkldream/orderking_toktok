import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/employer_calendar_page.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_month_calendar.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

EmployerSiteMock site() => EmployerSiteMock(
      id: 's-1',
      siteName: '막대 위치 확인',
      startDate: DateTime(2026, 12, 1),
      endDate: DateTime(2026, 12, 31),
      rainbowIndex: 0,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('달력 막대는 날짜 숫자 아래에 붙는다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: EmployerMonthCalendar(
            focusedMonth: DateTime(2026, 12),
            selectedDate: DateTime(2026, 12, 1),
            sites: [site()],
            onSelectDate: (_) {},
            onShiftMonth: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final dayText = tester.getRect(find.text('1').first);
    final bars = tester.getRect(find.byKey(const ValueKey('week-bars')).first);
    // 막대 상자가 날짜 숫자 아래에서 시작해야 합니다 (위로 붙지 않게).
    expect(bars.top, greaterThanOrEqualTo(dayText.bottom - 1));
  });

  testWidgets('평소 달력은 현장 막대만 — 공정 얇은 바는 팔레트에서만', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final withProcesses = EmployerSiteMock(
      id: 's-2',
      siteName: '공정 있는 현장',
      startDate: DateTime(2026, 12, 1),
      endDate: DateTime(2026, 12, 20),
      rainbowIndex: 1,
      processes: [
        SiteProcessMock(
          id: 'p-1',
          name: '철거',
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 3),
        ),
        SiteProcessMock(
          id: 'p-2',
          name: '목공',
          startDate: DateTime(2026, 12, 4),
          endDate: DateTime(2026, 12, 10),
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: EmployerMonthCalendar(
            focusedMonth: DateTime(2026, 12),
            selectedDate: DateTime(2026, 12, 1),
            sites: [withProcesses],
            onSelectDate: (_) {},
            onShiftMonth: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final thinBars = tester
        .widgetList<Positioned>(find.byType(Positioned))
        .where((p) => p.height == 2.0)
        .length;
    expect(thinBars, 0);
  });

  testWidgets('[현장 추가] → 팔레트 칠하기 → [완료]로 현장이 만들어진다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final container = ProviderContainer();
    addTearDown(container.dispose);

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

    await tester.enterText(find.byType(TextField).first, '테스트 현장');
    await tester.tap(find.text('추가'));
    await tester.pumpAndSettle();

    // 페이지 이동 없이 아래 영역이 팔레트로 바뀐다.
    expect(find.textContaining('공정 팔레트'), findsOneWidget);
    expect(find.text('완료'), findsOneWidget);
    // 팔레트로 칠하는 동안에도 기존 현장 막대는 달력 아래에 남아 있다.
    final siteBars = tester
        .widgetList<Positioned>(find.byType(Positioned))
        .where((p) => p.height == 4.0)
        .length;
    expect(siteBars, greaterThan(0));

    await tester.tap(find.text('목공'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('완료'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('완료'));
    await tester.pumpAndSettle();

    final state = container.read(employerSitesProvider);
    expect(state.processSession, isNull);
    final created = state.sites.firstWhere((s) => s.siteName == '테스트 현장');
    expect(created.processes.single.name, '목공');
    expect(find.text('테스트 현장'), findsWidgets);
  });
}
