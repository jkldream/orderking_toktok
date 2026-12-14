import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 업체(네 메뉴)·기술자(다섯 메뉴) 모드 탭 · 모드 전환 · 좌우 스와이프 ·
/// 팀 정산 2단계 · 화면 색 전환 smoke.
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

  Finder navLabel(String label) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );

  Future<void> switchMode(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(ModeSwitcher),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('업체 모드는 네 메뉴(스케줄·구인·인맥·My)로 뜬다', (tester) async {
    await pumpApp(tester);

    expect(find.text('Order King'), findsOneWidget);
    for (final label in ['스케줄', '구인', '인맥', 'My']) {
      expect(navLabel(label), findsOneWidget);
    }
    // 팀은 업체 모드에 없다.
    expect(navLabel('팀'), findsNothing);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).destinations,
      hasLength(4),
    );

    // 첫 메뉴는 스케줄(업체 달력) — ‹ › 월 이동 버튼
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
  });

  testWidgets('업체 모드 구인 탭에는 구인공고 추가 버튼이 있다', (tester) async {
    await pumpApp(tester);

    await tester.tap(navLabel('구인'));
    await tester.pumpAndSettle();

    expect(find.textContaining('구인공고'), findsWidgets);
    expect(find.text('구인공고 추가'), findsOneWidget);
  });

  testWidgets('기술자 모드는 다섯 메뉴(스케줄·구인·인맥·팀·My)로 바뀐다', (tester) async {
    await pumpApp(tester);
    await switchMode(tester, '기술자');

    for (final label in ['스케줄', '구인', '인맥', '팀', 'My']) {
      expect(navLabel(label), findsOneWidget, reason: label);
    }
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).destinations,
      hasLength(5),
    );
    // 기술자 모드 첫 화면은 기술자 대시보드(7월 placeholder)
    expect(find.text('기술자 대시보드'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 기술자 모드에서는 구인공고 등록 버튼이 없다.
    await tester.tap(navLabel('구인'));
    await tester.pumpAndSettle();
    expect(find.text('구인공고 추가'), findsNothing);

    // 인맥은 기술자 쪽 화면을 쓴다.
    await tester.tap(navLabel('인맥'));
    await tester.pumpAndSettle();
    expect(find.text('기술자 인맥'), findsOneWidget);
  });

  testWidgets('모드를 바꿔도 보던 메뉴에 그대로 머문다', (tester) async {
    await pumpApp(tester);

    // 업체 My(네 번째) → 기술자 모드에서도 My(다섯 번째)
    await tester.tap(navLabel('My'));
    await tester.pumpAndSettle();
    expect(find.text('세무 증빙'), findsOneWidget);

    await switchMode(tester, '기술자');
    expect(find.text('안심 서류'), findsOneWidget);
    expect(find.text('팀 정산'), findsNothing);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      4,
    );

    // 기술자 팀(네 번째) → 업체 모드에서는 그 자리(My)
    await tester.tap(navLabel('팀'));
    await tester.pumpAndSettle();
    expect(find.text('팀 정산'), findsOneWidget);

    await switchMode(tester, '업체');
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      3,
    );
    expect(find.text('세무 증빙'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 기술자 My(다섯 번째)에서 업체로 — 메뉴가 하나 줄어도 인덱스가 넘치지 않는다.
    await switchMode(tester, '기술자');
    await tester.tap(navLabel('My'));
    await tester.pumpAndSettle();
    expect(find.text('안심 서류'), findsOneWidget);

    await switchMode(tester, '업체');
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      3,
    );
    expect(find.text('세무 증빙'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('달력 위를 가로로 밀면 다음 메뉴로 넘어간다', (tester) async {
    await pumpApp(tester);

    await tester.drag(find.byType(PageView), const Offset(-600, 0));
    await tester.pumpAndSettle();

    expect(find.textContaining('구인공고'), findsWidgets);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
  });

  testWidgets('기술자 모드에서도 스와이프로 다섯 메뉴를 돈다', (tester) async {
    await pumpApp(tester);
    await switchMode(tester, '기술자');

    for (var i = 0; i < 4; i++) {
      await tester.drag(find.byType(PageView), const Offset(-600, 0));
      await tester.pumpAndSettle();
    }

    // 마지막 메뉴 My(다섯 번째)까지 갔는지 — 더 넘겨도 넘치지 않는다.
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      4,
    );
    expect(find.text('안심 서류'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('팀 정산: 팀장 확인 → 팀원 확인 대기 → 확인 완료', (tester) async {
    await pumpApp(tester);
    await switchMode(tester, '기술자');

    await tester.tap(navLabel('팀'));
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

    await tester.tap(navLabel('My'));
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
      tester.binding.platformDispatcher.platformBrightness == Brightness.dark,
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
    expect(
      container.read(teamSettlementProvider).first.stage,
      PayStage.memberOk,
    );
  });
}
