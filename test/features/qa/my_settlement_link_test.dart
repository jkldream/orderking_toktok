import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 업체 모드 My 정리 — 2026-12-18 팀장 직접 검수 39.
///
/// · 업체 모드 My에서 **정산 현황** 행과 **기술자 모드 전환** 행을 없앴습니다.
/// · 모드 전환은 상단 [ModeSwitcher]로 그대로 할 수 있습니다(다른 경로 유지 확인).
/// · 기술자 모드 My의 '업체 모드로 전환' 행은 그대로 둡니다.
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

  testWidgets('업체 My에는 정산 현황·기술자 모드 전환 행이 없다', (tester) async {
    await pumpApp(tester);

    await tester.tap(navLabel('My'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('my-settlement')), findsNothing);
    expect(find.text('정산 현황'), findsNothing);
    expect(find.byKey(const Key('my-mode-switch')), findsNothing);
    expect(find.text('기술자 모드로 전환'), findsNothing);

    // 나머지 My 행은 그대로 있습니다.
    expect(find.byKey(const Key('my-tax-export')), findsOneWidget);
    expect(find.byKey(const Key('my-notifications')), findsOneWidget);
    expect(find.byKey(const Key('my-withdraw')), findsOneWidget);
  });

  testWidgets('업체 모드에서도 상단 모드 스위처로 기술자 모드로 갔다 돌아온다', (tester) async {
    await pumpApp(tester);

    // 상단 스위처 — 업체 → 기술자
    await switchMode(tester, '기술자');
    expect(selectedTab(tester), 0);
    await tester.tap(navLabel('내 스케줄'));
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 1);

    // 기술자 My에는 '업체 모드로 전환' 행이 남아 있습니다(다른 전환 경로).
    await tester.tap(navLabel('My'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('my-mode-switch')), findsOneWidget);

    // 상단 스위처로 업체 모드 복귀 — 스펙 1.1 (v1.9.0) 첫 화면은 구인 게시판(업체 탭 1)
    await switchMode(tester, '업체');
    expect(selectedTab(tester), 1);
    expect(find.textContaining('구인공고'), findsWidgets);
  });
}
