import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 실제 폰 폭(360dp)에서 다섯 메뉴가 넘침 없이 그려지는지 확인합니다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('갤럭시 폭(360)에서 오버플로 없이 다섯 메뉴를 넘긴다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '스케줄');

    for (final label in ['구인', '인맥', '팀', 'My', '스케줄']) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: label);
    }
  });
}
