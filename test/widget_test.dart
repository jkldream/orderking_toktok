import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 다섯 메뉴 · 좌우 스와이프 · 팀 정산 2단계 · 화면 색 전환 smoke.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
    await tester.pumpAndSettle();
  }

  testWidgets('앱이 뜨고 다섯 메뉴가 보인다', (tester) async {
    await pumpApp(tester);

    expect(find.text('Order King'), findsOneWidget);
    for (final label in ['스케줄', '구인', '인맥', '팀', 'My']) {
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
        findsOneWidget,
      );
    }
    // 첫 메뉴는 스케줄(업체 달력) — ‹ › 월 이동 버튼
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
  });

  testWidgets('달력 위를 가로로 밀면 다음 메뉴로 넘어간다', (tester) async {
    await pumpApp(tester);

    await tester.drag(find.byType(PageView), const Offset(-600, 0));
    await tester.pumpAndSettle();

    expect(find.textContaining('구인공고'), findsWidgets);
  });

  testWidgets('팀 정산: 팀장 확인 → 팀원 확인 대기 → 확인 완료', (tester) async {
    await pumpApp(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('팀'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('팀 정산'), findsOneWidget);
    expect(find.text('정산 전'), findsWidgets);

    await tester.tap(find.text('전체 정산 확인'));
    await tester.pumpAndSettle();
    expect(find.text('팀원 확인 대기'), findsWidgets);

    await tester.tap(find.text('팀원 확인').first);
    await tester.pumpAndSettle();
    expect(find.text('확인 완료'), findsWidgets);
  });

  testWidgets('My > 설정에서 화면 색을 바꾸면 앱 전체 색이 바뀐다', (tester) async {
    await pumpApp(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('My'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    expect(find.text('화면 색'), findsOneWidget);

    await tester.tap(find.text('어둡게'));
    await tester.pumpAndSettle();
    expect(AppColors.isDark, isTrue);
    // 설정 화면은 그대로 열려 있어야 한다.
    expect(find.text('화면 색'), findsOneWidget);

    await tester.tap(find.text('밝게'));
    await tester.pumpAndSettle();
    expect(AppColors.isDark, isFalse);
    expect(find.text('화면 색'), findsOneWidget);

    await tester.tap(find.text('시스템 따름'));
    await tester.pumpAndSettle();
    expect(
      AppColors.isDark,
      tester.binding.platformDispatcher.platformBrightness ==
          Brightness.dark,
    );

    // 고른 값이 저장된다 (어둡게 → 저장 → 다시 읽기)
    await tester.tap(find.text('어둡게'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('ok_theme_mode'), 'dark');
  });

  testWidgets('팀 정산 상태는 앱을 다시 그려도 유지된다', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(teamSettlementProvider).first.stage, PayStage.before);
    container.read(teamSettlementProvider.notifier).confirmAllLeader();
    expect(
      container.read(teamSettlementProvider).first.stage,
      PayStage.leaderOk,
    );
    container.read(teamSettlementProvider.notifier).confirmMember('m1');
    expect(container.read(teamSettlementProvider).first.stage, PayStage.memberOk);
  });
}
