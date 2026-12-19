import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_month_calendar.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/worker/team/application/team_role_provider.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 업체(네 메뉴)·기술자(다섯 메뉴) 모드 탭 · 모드 전환 · 좌우 스와이프 ·
/// 팀 정산 2단계 · 화면 색 전환 smoke.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // 시작 화면을 지나온 상태로 시작합니다 (입구 동작은 start_flow_test.dart).
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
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

  /// 팀 페이지는 상단 월 달력 아래로 탭·내용이 있어 — 화면 안으로 옮긴 뒤 누릅니다.
  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('업체 모드는 네 메뉴(스케줄·구인·인맥·My)로 뜬다', (tester) async {
    await pumpApp(tester);

    expect(find.text('오더킹'), findsOneWidget);
    for (final label in ['현장', '구인', '인맥', 'My']) {
      expect(navLabel(label), findsOneWidget);
    }
    // 팀은 업체 모드에 없다.
    expect(navLabel('팀'), findsNothing);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).destinations,
      hasLength(4),
    );

    // 스펙 1.1 (v1.9.0) — 앱을 열면 스케줄이 아니라 **구인구직 게시판**이 먼저 보입니다.
    // 업체 모드에서는 구인(1)이 첫 화면입니다.
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
    expect(find.textContaining('구인공고'), findsWidgets);
    expect(find.text('구인공고 추가'), findsOneWidget);

    // 스케줄 탭으로 옮기면 업체 달력 — ‹ › 월 이동 버튼
    await tester.tap(navLabel('현장'));
    await tester.pumpAndSettle();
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

  testWidgets('기술자 모드는 다섯 메뉴(일감·내 스케줄·팀·인맥·My)로 바뀐다', (tester) async {
    await pumpApp(tester);
    await switchMode(tester, '워커');

    for (final label in ['일감', '개인', '팀', '인맥', 'My']) {
      expect(navLabel(label), findsOneWidget, reason: label);
    }
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).destinations,
      hasLength(5),
    );
    // 순서까지 — 왼쪽부터 일감 · 내 스케줄 · 팀 · 인맥 · My (2026-12-17 형님 확정).
    final labels = tester
        .widget<NavigationBar>(find.byType(NavigationBar))
        .destinations
        .map((d) => (d as NavigationDestination).label)
        .toList();
    expect(labels, ['일감', '개인', '팀', '인맥', 'My']);
    // 업체 '현장'에서 모드를 바꾸면 기술자 **첫 탭 '일감'** 으로 간다 (검수 0-2).
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
    expect(find.textContaining('구인공고'), findsWidgets);
    expect(find.text('이번 달 수입'), findsNothing);
    expect(tester.takeException(), isNull);

    // 첫 메뉴 '일감'은 구인공고 목록 — 등록 버튼은 기술자 모드에 없다.
    await tester.tap(navLabel('일감'));
    await tester.pumpAndSettle();
    expect(find.textContaining('구인공고'), findsWidgets);
    expect(find.text('구인공고 추가'), findsNothing);

    // 인맥은 네 번째(3) — 기술자 쪽 장부(사람만)를 쓴다. 업체 장부 데이터가 새어 들어오지 않는다.
    await tester.tap(navLabel('인맥'));
    await tester.pumpAndSettle();
    expect(find.textContaining('내가 부르거나 함께 일한 워커·팀원만 저장합니다.'), findsOneWidget);
    expect(find.text('6명 저장'), findsOneWidget);
    expect(find.text('성실한목수'), findsNothing);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      3,
      reason: '기술자 네 번째 탭(인맥)',
    );
    expect(tester.takeException(), isNull);

    // 팀은 세 번째(2) — 인맥보다 앞으로 옮겼다(2026-12-17 형님 확정).
    await tester.tap(navLabel('팀'));
    await tester.pumpAndSettle();
    // 팀 화면은 하위 탭 3개(정산·팀원·공고·초대)로 나뉘고, 달력은 맨 위에 있습니다 (검수안 4).
    expect(find.byKey(const Key('team-sub-tabs')), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
      reason: '기술자 세 번째 탭(팀)',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('기술자 내 스케줄은 이번 달 수입 합계를 보여 준다', (tester) async {
    await pumpApp(tester);
    await switchMode(tester, '워커');

    await tester.tap(navLabel('개인'));
    await tester.pumpAndSettle();

    // 값은 Mocks.workerIncome 한 곳에서 온다 (12일 × 1품 × 260,000원)
    expect(find.text('이번 달 수입'), findsOneWidget);
    expect(find.text('3,120,000원'), findsOneWidget);
    // 달력 범례에도 같은 말이 쓰입니다 (범례 + 카드).
    expect(find.text('입금 확인 완료'), findsWidgets);
    expect(find.text('2,080,000원'), findsOneWidget);
    expect(find.text('체결 예정'), findsOneWidget);
    expect(find.text('1,040,000원'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('모드를 바꾸면 그 모드의 첫 탭으로 간다 (업체 스케줄·기술자 일감)', (tester) async {
    await pumpApp(tester);

    // 업체 My(네 번째)에서 기술자로 — '개인'이 아니라 첫 탭 '일감'.
    await tester.tap(navLabel('My'));
    await tester.pumpAndSettle();
    expect(find.text('세무 내보내기'), findsOneWidget);

    await switchMode(tester, '워커');
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
    expect(find.textContaining('구인공고'), findsWidgets);
    expect(find.text('이번 달 수입'), findsNothing);

    // 기술자 My(다섯 번째)에서 업체로 — 첫 화면은 구인 게시판(업체 모드 구인 탭 1).
    await tester.tap(navLabel('My'));
    await tester.pumpAndSettle();
    expect(find.text('안심 서류'), findsOneWidget);

    await switchMode(tester, '업체');
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
    expect(find.textContaining('구인공고'), findsWidgets);
    expect(find.text('세무 내보내기'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('달력 위를 가로로 밀면 다음 메뉴로 넘어간다', (tester) async {
    await pumpApp(tester);

    // 첫 화면은 게시판(구인)이므로, 달력이 있는 스케줄(0) 탭으로 먼저 옮깁니다.
    await tester.tap(navLabel('현장'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(EmployerMonthCalendar),
      const Offset(-600, 0),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('구인공고'), findsWidgets);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
  });

  testWidgets('기술자 모드에서도 스와이프로 다섯 메뉴를 돈다', (tester) async {
    await pumpApp(tester);
    await switchMode(tester, '워커');

    for (var i = 0; i < 4; i++) {
      // 기술자 화면(일감)은 입력칸이 없어 페이지뷰 가운데를 밀어도 됩니다.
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

  testWidgets('팀 정산: 팀장 확인 → 팀원 확인 대기 → (팀원 화면에서) 확인 완료', (tester) async {
    await pumpApp(tester);
    await switchMode(tester, '워커');

    await tester.tap(navLabel('팀'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('team-sub-tabs')), findsOneWidget);
    expect(find.text('정산 전'), findsWidgets);

    await tapVisible(tester, find.text('전체 정산 확인'));
    expect(find.text('팀원 확인 대기'), findsWidgets);

    // 팀장 화면에는 `팀원 확인` 버튼이 없고 진행 상태 배지만 보입니다
    // (2026-12-19 다현 검수 4 — 팀장이 팀원 확인을 대신 누를 수 있던 문제).
    expect(find.text('팀원 확인'), findsNothing);
    expect(
      find.byKey(const Key('team-member-confirm-badge-m1')),
      findsOneWidget,
    );

    // 팀원 화면으로 바꿔 내 정산의 [팀원 확인] 버튼으로 확인합니다.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(NavigationBar)),
    );
    container.read(cachedTeamLeaderIdProvider.notifier).becomeMember('한빛소장');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('team-member-self-confirm')), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('team-member-self-confirm')));
    expect(find.textContaining('확인 완료'), findsWidgets);
    expect(find.byKey(const Key('team-member-self-confirm')), findsNothing);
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

  /// 팀 정산 합계의 기대값 — **팀 달력 배정(오늘까지)** 에서 셉니다.
  /// 화면과 같은 공식([teamMemberFigures])을 테스트에서 직접 불러 비교합니다.
  int teamMonthTotal({bool withoutFirst = false}) {
    final now = DateTime.now();
    final calendar = initialTeamCalendar(now);
    final members = Mocks.teamMembers
        .where((m) => m.membership.isMember)
        .toList();
    var sum = 0;
    for (var i = 0; i < members.length; i++) {
      if (withoutFirst && i == 0) continue;
      sum += teamMemberFigures(members[i], calendar, today: now).amount;
    }
    return sum;
  }

  testWidgets('팀원이 된 사람만 정산 합계에 들어간다 (초대 대기·나감 제외)', (tester) async {
    await pumpApp(tester);
    await switchMode(tester, '워커');
    await tester.tap(navLabel('팀'));
    await tester.pumpAndSettle();

    // 정산 탭 — 팀원 4명만 '정산 전'.
    expect(find.text('정산 전'), findsNWidgets(4));

    // 팀원 4명 합계만 — 초대 대기(한지훈), 나감(오세영)은 빠진다.
    // 합계는 팀 달력의 배정일수로 계산합니다 (팀원별 'N일'과 같은 값 — 검수 2).
    expect(find.text(MoneyFormat.won(teamMonthTotal())), findsWidgets);
    expect(find.text(MoneyFormat.won(teamMonthTotal() + 960000)), findsNothing);

    // 소속 상태는 [팀원] 탭에서 — 초대 대기·나감이 함께 보인다.
    await tapVisible(tester, find.byKey(const Key('team-tab-members')));
    expect(find.text('초대 대기'), findsOneWidget);
    expect(find.text('나감'), findsOneWidget);
  });

  testWidgets('팀장이 내보내면 그 사람은 정산에서 빠진다', (tester) async {
    await pumpApp(tester);
    await switchMode(tester, '워커');
    await tester.tap(navLabel('팀'));
    await tester.pumpAndSettle();

    // 내보내기는 [팀원] 탭 — 첫 팀원(김성호) → 확인 시트
    await tapVisible(tester, find.byKey(const Key('team-tab-members')));
    await tapVisible(tester, find.byIcon(Icons.person_remove_outlined).first);
    expect(find.text('팀에서 내보낼까요?'), findsOneWidget);

    await tester.tap(find.text('내보내기'));
    await tester.pumpAndSettle();

    expect(find.text('내보냄'), findsOneWidget);
    // 정산 탭으로 돌아오면 합계에서 빠져 있다 — 첫 팀원(김성호) 금액만큼 줄어듭니다.
    await tapVisible(tester, find.byKey(const Key('team-tab-settlement')));
    expect(
      find.text(MoneyFormat.won(teamMonthTotal(withoutFirst: true))),
      findsWidgets,
    );
    expect(find.text(MoneyFormat.won(teamMonthTotal())), findsNothing);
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

  testWidgets('초대 대기·나감은 정산 확인에서도 제외된다', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(teamSettlementProvider.notifier);
    TeamMember byId(String id) =>
        container.read(teamSettlementProvider).firstWhere((m) => m.id == id);

    // 초대 대기 한지훈: 팀원이 아니라서 내보내기도 막혀 있다.
    expect(byId('m5').membership, TeamMembership.invited);
    expect(byId('m5').settledAmount, 0);
    notifier.removeMember('m5');
    expect(byId('m5').membership, TeamMembership.invited);

    // 전체 정산 확인은 팀원에게만.
    notifier.confirmAllLeader();
    expect(byId('m6').stage, PayStage.before);
    expect(byId('m1').stage, PayStage.leaderOk);

    // 팀원 본인이 나가면 정산에서 빠진다.
    notifier.leaveTeam('m1');
    expect(byId('m1').membership, TeamMembership.left);
    expect(byId('m1').settledAmount, 0);
  });
}
