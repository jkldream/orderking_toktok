import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/features/worker/dashboard/presentation/worker_dashboard_page.dart';
import 'package:order_king/features/worker/team/application/team_role_provider.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-19 확정 — `개인`·`팀` 탭 제목 줄 정리 회귀 테스트:
/// 1. `개인` 제목 줄: 오른쪽 `구인·구직 현황` 버튼만, 월 표기(`YYYY년 M월`)는 달력 헤더 한 곳에만.
/// 2. `팀` 제목 줄: `팀 (팀원 4명)` — 월·초대 수 없이 팀원 수만, 오른쪽 `구인·구직 현황` 버튼.
/// 3. 360dp에서 두 제목 줄 모두 넘침 없이 한 줄.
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
  }) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(modeProvider.notifier).setMode(AppMode.worker);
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

  testWidgets('개인 탭 제목 줄 — 월 표기 제거, 개인 | 구인·구직 현황', (tester) async {
    await pumpApp(tester);
    await tester.tap(navLabel('개인'));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final monthText = '${now.year}년 ${now.month}월';
    // 월 표기는 달력 헤더 한 곳에만 남는다 (제목 줄에서 제거).
    expect(find.text(monthText), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(WorkerDashboardPage),
        matching: find.text(monthText),
      ),
      findsOneWidget,
    );

    final button = find.byKey(const Key('personal-jobseeking-button'));
    expect(button, findsOneWidget);
    expect(
      find.descendant(of: button, matching: find.text('구인·구직 현황')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: button, matching: find.text('구인구직')),
      findsNothing,
    );

    final title = find.text('개인').first;
    // 제목 줄은 왼쪽 `개인`, 오른쪽 끝 버튼 — 같은 줄에 놓인다.
    expect(
      tester.getRect(button).left,
      greaterThan(tester.getRect(title).right),
    );
    expect(
      (tester.getRect(button).center.dy - tester.getRect(title).center.dy)
          .abs(),
      lessThan(24),
    );
  });

  testWidgets('팀 탭 제목 줄 — 팀 (팀원 4명)만, 월·초대 수 없음, 구인·구직 현황 버튼', (tester) async {
    await pumpApp(tester);
    await tester.tap(navLabel('팀'));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    final count = find.text('(팀원 4명)');
    expect(count, findsOneWidget);
    // 제목 줄 부제에서 월·초대 수가 사라졌다.
    expect(find.textContaining('${now.month}월 · 팀원'), findsNothing);
    expect(find.textContaining(' · 초대 '), findsNothing);

    final title = find.text('팀').first;
    final button = find.byKey(const Key('team-status-button'));
    expect(button, findsOneWidget);
    expect(
      find.descendant(of: button, matching: find.text('구인·구직 현황')),
      findsOneWidget,
    );

    // `팀` 바로 옆에 `(팀원 4명)` — 제목 줄 왼쪽, 버튼보다 왼쪽.
    final titleRect = tester.getRect(title);
    final countRect = tester.getRect(count);
    expect(countRect.left, greaterThan(titleRect.right));
    expect(countRect.left - titleRect.right, lessThan(20));
    expect(countRect.right, lessThan(tester.getRect(button).left));
    // 부제는 bodySmall 크기 그대로다.
    final countText = tester.widget<Text>(count);
    final bodySmall = Theme.of(tester.element(count)).textTheme.bodySmall;
    expect(countText.style?.fontSize, bodySmall?.fontSize);
  });

  testWidgets('팀원 화면 제목 줄도 팀 (팀원 4명) + 구인·구직 현황', (tester) async {
    final container = await pumpApp(tester);
    container.read(cachedTeamLeaderIdProvider.notifier).becomeMember('한빛소장');
    await tester.pumpAndSettle();
    expect(container.read(workerTeamRoleProvider), WorkerTeamRole.member);

    await tester.tap(navLabel('팀'));
    await tester.pumpAndSettle();

    expect(find.text('(팀원 4명)'), findsOneWidget);
    expect(find.textContaining(' · 팀원'), findsNothing);
    final button = find.byKey(const Key('team-status-button'));
    expect(
      find.descendant(of: button, matching: find.text('구인·구직 현황')),
      findsOneWidget,
    );
  });

  testWidgets('360dp에서 개인·팀 제목 줄 넘침 없음', (tester) async {
    await pumpApp(tester, size: const Size(360, 740));
    await tester.tap(navLabel('개인'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final personalButton = find.byKey(const Key('personal-jobseeking-button'));
    expect(tester.getRect(personalButton).right, lessThanOrEqualTo(360));

    await tester.tap(navLabel('팀'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final teamButton = find.byKey(const Key('team-status-button'));
    expect(tester.getRect(teamButton).right, lessThanOrEqualTo(360));
    expect(find.text('(팀원 4명)'), findsOneWidget);
    expect(tester.getRect(find.text('(팀원 4명)')).right, lessThanOrEqualTo(360));
  });
}
