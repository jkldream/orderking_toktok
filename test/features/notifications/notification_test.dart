import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/notifications/application/notification_time.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_site_card.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 알림 — 종 배지 · 목록(안 읽음/오늘·이전) · 눌러 읽음 처리와 화면 이동 ·
/// 모두 읽음 · 360dp 넘침 없음 · 팀 초대/정산 확인이 실제로 알림을 남기는지.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // 시작 화면을 지나온 상태로 시작합니다 (입구 동작은 start_flow_test.dart).
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  /// 위젯 테스트용 앱 — 알림 창구를 내가 만든 것으로 바꿔 끼웁니다.
  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    required NotificationCenter center,
    Size size = const Size(900, 1400),
  }) async {
    final container = ProviderContainer(
      overrides: [notificationCenterProvider.overrideWith((ref) => center)],
    );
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

  Finder navLabel(String label) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );

  Future<void> openBell(WidgetTester tester) async {
    await tester.tap(find.byTooltip('공지&알림'));
    await tester.pumpAndSettle();
  }

  bool badgeVisible(WidgetTester tester) =>
      tester.widget<Badge>(find.byType(Badge)).isLabelVisible;

  AppNotification sample({
    required String id,
    required String title,
    String body = '본문',
    AlertKind kind = AlertKind.teamInvite,
    String targetRoute = 'team',
    DateTime? createdAt,
    bool read = false,
    AlertAudience audience = AlertAudience.both,
  }) =>
      AppNotification(
        id: id,
        kind: kind,
        title: title,
        body: body,
        createdAt: createdAt ?? DateTime.now(),
        targetRoute: targetRoute,
        read: read,
        audience: audience,
      );

  group('상대 시간', () {
    final now = DateTime(2026, 12, 15, 10);

    test('방금 · N분 전 · N시간 전 · 어제 · 날짜', () {
      expect(relativeTimeLabel(now.subtract(const Duration(seconds: 20)), now: now), '방금');
      expect(relativeTimeLabel(now.subtract(const Duration(minutes: 12)), now: now), '12분 전');
      expect(relativeTimeLabel(now.subtract(const Duration(hours: 3)), now: now), '3시간 전');
      expect(relativeTimeLabel(DateTime(2026, 12, 14, 23), now: now), '어제');
      expect(relativeTimeLabel(DateTime(2026, 12, 9, 9), now: now), '12월 9일');
    });
  });

  testWidgets('종 배지 — 알림이 없으면 숨김, 새 알림이 생기면 안 읽은 수만큼', (tester) async {
    final center = NotificationCenter();
    await pumpApp(tester, center: center);

    expect(badgeVisible(tester), isFalse);

    center.emit(
      kind: AlertKind.paymentConfirm,
      title: '입금 확인 요청',
      body: '확인해 주세요',
      targetRoute: 'schedule',
    );
    await tester.pumpAndSettle();

    expect(badgeVisible(tester), isTrue);
    expect(
      find.descendant(of: find.byType(Badge), matching: find.text('1')),
      findsOneWidget,
    );

    // 읽으면 배지가 사라진다.
    center.markAllRead();
    await tester.pumpAndSettle();
    expect(badgeVisible(tester), isFalse);
  });

  testWidgets('알림 목록 — 종류·제목·본문·상대시간, 안 읽음 표시, 오늘/이전 구분', (tester) async {
    final now = DateTime.now();
    final center = NotificationCenter(
      initial: [
        sample(
          id: 'a',
          title: '김성호 정산 확인 요청',
          body: '3,120,000원 · 팀원 확인을 기다립니다',
          kind: AlertKind.settlementConfirm,
          createdAt: now,
        ),
        sample(
          id: 'b',
          title: '채용 제안서가 왔습니다',
          body: '강남 라인파트너스 · 목공 기공',
          kind: AlertKind.hireOffer,
          targetRoute: 'jobs',
          createdAt: now.subtract(const Duration(minutes: 12)),
        ),
        sample(
          id: 'c',
          title: '오더킹 점검 안내',
          body: '12월 17일 새벽 점검',
          kind: AlertKind.system,
          targetRoute: '',
          createdAt: now.subtract(const Duration(days: 2)),
          read: true,
        ),
      ],
    );
    await pumpApp(tester, center: center);
    await openBell(tester);

    expect(find.text('안 읽음 2건'), findsOneWidget);
    expect(find.text('모두 읽음'), findsOneWidget);

    expect(find.text('김성호 정산 확인 요청'), findsOneWidget);
    expect(find.text('3,120,000원 · 팀원 확인을 기다립니다'), findsOneWidget);
    expect(find.text('12분 전'), findsOneWidget);
    expect(find.text('방금'), findsOneWidget);
    expect(find.text('어제'), findsNothing);

    expect(find.text('오늘'), findsOneWidget);
    expect(find.text('이전'), findsOneWidget);

    // 종류별 아이콘 — 정산·채용·공지
    expect(find.byIcon(Icons.receipt_long_outlined), findsOneWidget);
    expect(find.byIcon(Icons.work_outline_rounded), findsOneWidget);
    expect(find.byIcon(Icons.campaign_outlined), findsOneWidget);
  });

  testWidgets('알림을 누르면 읽음 처리되고 그 화면(팀)으로 이동한다', (tester) async {
    final center = NotificationCenter(
      initial: [
        sample(id: 'a', title: '최민재 님이 팀 초대를 수락했습니다', targetRoute: 'team'),
      ],
    );
    await pumpApp(tester, center: center);
    expect(badgeVisible(tester), isTrue);

    await openBell(tester);
    await tester.tap(find.text('최민재 님이 팀 초대를 수락했습니다'));
    await tester.pumpAndSettle();

    // 팀은 기술자 모드 메뉴 — 모드까지 따라가서 팀 화면(하위 탭)이 열린다.
    expect(find.byKey(const Key('team-sub-tabs')), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
      reason: '기술자 세 번째 탭(팀)',
    );
    // 읽음 처리 → 배지 없음
    expect(center.unreadCount, 0);
    expect(badgeVisible(tester), isFalse);
  });

  testWidgets('모두 읽음 — 안 읽음 0건, 배지 없음', (tester) async {
    final center = NotificationCenter(
      initial: [
        sample(id: 'a', title: '알림 하나'),
        sample(id: 'b', title: '알림 둘', kind: AlertKind.paymentConfirm),
      ],
    );
    await pumpApp(tester, center: center);
    await openBell(tester);
    expect(find.text('안 읽음 2건'), findsOneWidget);

    await tester.tap(find.text('모두 읽음'));
    await tester.pumpAndSettle();

    expect(find.text('안 읽음 0건'), findsOneWidget);
    expect(center.unreadCount, 0);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(badgeVisible(tester), isFalse);
  });

  testWidgets('알림이 없으면 새 알림이 없습니다', (tester) async {
    await pumpApp(tester, center: NotificationCenter());
    await openBell(tester);

    expect(find.text('새 알림이 없습니다'), findsOneWidget);
    expect(find.text('모두 읽음'), findsNothing);
  });

  testWidgets('갤럭시 폭(360)에서 알림 목록이 넘치지 않는다', (tester) async {
    final center = NotificationCenter(initial: Mocks.notifications);
    await pumpApp(tester, center: center, size: const Size(360, 740));

    // 심어 둔 알림은 모드별로 나뉩니다 — 기술자 알림(정산·팀·채용)은 기술자 모드에서 봅니다.
    await tester.tap(
      find.descendant(
        of: find.byType(ModeSwitcher),
        matching: find.text('워커'),
      ),
    );
    await tester.pumpAndSettle();
    await openBell(tester);
    expect(find.text('안 읽음 2건'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('모두 읽음'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('팀원 초대를 보내면 초대 대기 + 내 알림에 남는다', (tester) async {
    final center = NotificationCenter();
    await pumpApp(tester, center: center);

    await tester.tap(
      find.descendant(
        of: find.byType(ModeSwitcher),
        matching: find.text('워커'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(navLabel('팀'));
    await tester.pumpAndSettle();
    // 초대 자리는 [공고·초대] 하위 탭 한 곳에 있습니다 (검수 3.4-1).
    // 팀 월 달력이 맨 위로 올라와 탭은 화면 안으로 옮긴 뒤 누릅니다 (검수안 4).
    await tester.ensureVisible(find.byKey(const Key('team-tab-jobs')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('team-tab-jobs')));
    await tester.pumpAndSettle();

    final inviteButton = find.text('팀원 초대');
    await tester.scrollUntilVisible(
      inviteButton,
      300,
      scrollable: find.descendant(
        of: find.byKey(const Key('team-scroll')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(inviteButton);
    await tester.pumpAndSettle();

    expect(find.text('정민규'), findsOneWidget);
    await tester.tap(find.text('초대').first);
    await tester.pumpAndSettle();

    // 상대를 '팀원'으로 만들지 않고 '초대 대기'까지만.
    // 초대 상태는 [팀원] 하위 탭의 명단에 남습니다 (검수 3.4-1).
    await tester.ensureVisible(find.byKey(const Key('team-tab-members')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('team-tab-members')));
    await tester.pumpAndSettle();
    expect(find.text('초대 대기'), findsWidgets);
    expect(center.items, hasLength(1));
    expect(center.items.first.kind, AlertKind.teamInvite);
    expect(center.items.first.title, contains('정민규'));
    expect(center.unreadCount, 1);
  });

  testWidgets('스케줄에서 입금 확인 요청을 누르면 알림이 남는다 (두 번 눌러도 한 줄)', (tester) async {
    final center = NotificationCenter();
    await pumpApp(tester, center: center);

    // 스펙 1.1 (v1.9.0): 첫 화면은 게시판 — 업체 스케줄 탭으로 옮깁니다.
    await tester.tap(navLabel('현장'));
    await tester.pumpAndSettle();

    // 오늘 목록의 입금대기 현장을 펼치면 '입금 확인 요청' 버튼이 있다.
    // (2026-12-19 — 카드 탭은 인력배치로 가므로 펼침은 카드의 화살표 버튼으로)
    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.descendant(
            of: find.byType(EmployerSiteCard),
            matching: find.text('분당 정자 오피스'),
          ),
          matching: find.byType(EmployerSiteCard),
        ),
        matching: find.byKey(const ValueKey('site-expand-toggle')),
      ),
    );
    await tester.pumpAndSettle();

    final button = find.text('입금 확인 요청');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(center.items, hasLength(1));
    expect(center.items.first.kind, AlertKind.paymentConfirm);
    expect(center.items.first.title, '분당 정자 오피스 입금 확인 요청');
    expect(center.unreadCount, 1);

    // 다시 눌러도 목록은 한 줄 그대로. (앞 스낵바가 지나간 뒤 확인)
    await tester.tap(button);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(center.items, hasLength(1));
    expect(find.text('이미 입금 확인을 요청했습니다.'), findsOneWidget);
  });

  testWidgets('팀장 정산 확인·팀원 확인이 알림으로 남는다', (tester) async {
    final center = NotificationCenter();
    final container = ProviderContainer(
      overrides: [notificationCenterProvider.overrideWith((ref) => center)],
    );
    addTearDown(container.dispose);

    final team = container.read(teamSettlementProvider.notifier);
    team.confirmAllLeader();
    expect(center.items.first.title, '팀원 4명 정산 확인 요청');
    expect(center.items.first.kind, AlertKind.settlementConfirm);

    team.confirmMember('m1');
    expect(center.items.first.title, '김성호 정산 확인 완료');
    expect(center.unreadCount, 2);
  });
}
