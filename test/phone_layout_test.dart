import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 실제 폰 폭(360dp)에서 업체 네 메뉴·기술자 다섯 메뉴가 넘침 없이 그려지는지 확인합니다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({
        // 시작 화면을 지나온 상태 (입구 동작은 start_flow_test.dart)
        'ok_start_passed': true,
        'ok_first_run_guide_seen': true,
      }));

  Future<void> tapNav(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: label);
  }

  testWidgets('갤럭시 폭(360)에서 업체 네 메뉴가 넘치지 않는다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '스케줄');

    for (final label in ['구인', '인맥', 'My', '스케줄']) {
      await tapNav(tester, label);
    }
  });

  testWidgets('갤럭시 폭(360)에서 기술자 다섯 메뉴가 넘치지 않는다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '업체 스케줄');

    // 상단 칩으로 기술자 모드 전환 — 메뉴가 네 개에서 다섯 개로 늘어난다.
    await tester.tap(
      find.descendant(
        of: find.byType(ModeSwitcher),
        matching: find.text('기술자'),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '모드 전환');

    for (final label in ['내 스케줄', '인맥', '팀', 'My', '일감']) {
      await tapNav(tester, label);
    }

    // 다시 업체 모드로 — 팀이 사라진다.
    await tester.tap(
      find.descendant(
        of: find.byType(ModeSwitcher),
        matching: find.text('업체'),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '업체로 복귀');
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).destinations,
        hasLength(4));
  });
}
