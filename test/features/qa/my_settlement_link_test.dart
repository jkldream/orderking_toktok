import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/features/employer/calendar/presentation/employer_calendar_page.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// My '정산 현황' → 업체 스케줄 탭(현장 카드) 연결 —
/// 2026-12-17 팀장 확정(스케줄 현장 카드로 이동, 업체 모드 전용).
/// 겸사겸사 My 행의 터치 영역(행 가운데 빈 곳까지)이 한 번에 먹히는지도 확인합니다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    Size size = const Size(900, 1400),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
    await tester.pumpAndSettle();
  }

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

  int selectedTab(WidgetTester tester) =>
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

  testWidgets('업체 My의 [정산 현황]을 누르면 업체 스케줄 탭(현장 카드)으로 간다', (tester) async {
    await pumpApp(tester);

    await tester.tap(navLabel('My'));
    await tester.pumpAndSettle();

    // 업체 My — '정산 현황' 행이 세무 내보내기 바로 위에 있습니다.
    final settlement = find.byKey(const Key('my-settlement'));
    expect(settlement, findsOneWidget);
    expect(find.text('정산 현황'), findsOneWidget);
    expect(find.text('스케줄 현장 카드로 이동'), findsOneWidget);
    expect(
      tester.getTopLeft(settlement).dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('my-tax-export'))).dy),
    );

    await tester.tap(settlement);
    await tester.pumpAndSettle();

    // 업체 스케줄 탭(첫 번째 메뉴)으로 이동 — 달력 + 현장 카드 화면.
    expect(selectedTab(tester), 0);
    expect(find.byType(EmployerCalendarPage), findsOneWidget);
    expect(find.byKey(const Key('my-settlement')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('기술자 모드 My에는 [정산 현황] 행이 없다 (업체 2.4.1 전용)', (tester) async {
    await pumpApp(tester);
    await switchMode(tester, '기술자');

    await tester.tap(navLabel('My'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('my-settlement')), findsNothing);
    expect(find.text('정산 현황'), findsNothing);
    // 기술자 My의 기존 행은 그대로.
    expect(find.byKey(const Key('my-safety-docs')), findsOneWidget);
    expect(find.byKey(const Key('my-tax-export')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('정산 현황 → 스케줄 → My → 다시 정산 현황, 왕복이 한 번씩에 먹힌다', (tester) async {
    await pumpApp(tester);

    for (var i = 0; i < 3; i++) {
      await tester.tap(navLabel('My'));
      await tester.pumpAndSettle();
      expect(selectedTab(tester), 3);

      await tester.tap(find.byKey(const Key('my-settlement')));
      await tester.pumpAndSettle();
      expect(selectedTab(tester), 0);
      expect(find.byType(EmployerCalendarPage), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('My 행은 글자·아이콘뿐 아니라 행 가운데 빈 영역을 눌러도 반응한다', (tester) async {
    await pumpApp(tester);

    await tester.tap(navLabel('My'));
    await tester.pumpAndSettle();

    // 행(Row) 가운데 — 왼쪽 라벨과 오른쪽 설명 사이의 빈 곳.
    final row = find.byKey(const Key('my-settlement'));
    final center = tester.getCenter(row);
    expect(center.dx, greaterThan(tester.getTopLeft(row).dx + 150));

    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 0);
    expect(find.byType(EmployerCalendarPage), findsOneWidget);

    // 다른 행도 같은 구조(전체 행 InkWell) — 세무 내보내기도 빈 영역 터치로 열린다.
    await tester.tap(navLabel('My'));
    await tester.pumpAndSettle();
    final taxRow = find.byKey(const Key('my-tax-export'));
    await tester.tapAt(tester.getCenter(taxRow));
    await tester.pumpAndSettle();
    expect(find.text('세무 자료 내보내기 동의'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('행 아래 틈(경계 바로 아래)을 눌러도 위 행이 한 번에 먹힌다', (tester) async {
    await pumpApp(tester);

    await tester.tap(navLabel('My'));
    await tester.pumpAndSettle();

    final row = tester.getRect(find.byKey(const Key('my-settlement')));
    // 행 카드(60) + 아래 틈(AppSpacing.xs)까지가 이 행의 터치 영역.
    expect(row.height, greaterThan(60));
    await tester.tapAt(Offset(row.center.dx, row.bottom - 1));
    await tester.pumpAndSettle();

    expect(selectedTab(tester), 0);
    expect(find.byType(EmployerCalendarPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
