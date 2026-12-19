import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/features/worker/team/presentation/widgets/team_month_calendar_section.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-19 팀 월 달력 배경·테두리 통일 회귀 테스트 —
/// 월 이동 헤더 ~ 요일 행 ~ 주별 그리드가 개인·업체 달력과 같은
/// `Card > Padding(all AppSpacing.sm) > Column` 안에 들어갑니다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  testWidgets('팀 월 달력 헤더·요일·주 그리드가 Card(Padding sm, Column) 안에 있다', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(modeProvider.notifier).setMode(AppMode.worker);
    await tester.binding.setSurfaceSize(const Size(420, 1700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const OrderKingApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(of: find.byType(NavigationBar), matching: find.text('팀')),
    );
    await tester.pumpAndSettle();

    final section = find.byType(TeamMonthCalendarSection);
    expect(section, findsOneWidget);

    final cardFinder = find.byKey(const Key('team-calendar-card'));
    expect(cardFinder, findsOneWidget);
    expect(tester.widget<Card>(cardFinder), isA<Card>());
    expect(find.descendant(of: section, matching: cardFinder), findsOneWidget);

    // Card > Padding(EdgeInsets.all(AppSpacing.sm)) > Column
    final card = tester.widget<Card>(cardFinder);
    final padding = card.child! as Padding;
    expect(padding.padding, const EdgeInsets.all(AppSpacing.sm));
    expect(padding.child, isA<Column>());

    // 월 이동 헤더·요일 행·주별 그리드가 모두 카드 안에 있다.
    for (final key in const ['team-calendar-prev', 'team-calendar-next']) {
      expect(
        find.descendant(of: cardFinder, matching: find.byKey(Key(key))),
        findsOneWidget,
        reason: '$key 는 카드 안',
      );
    }
    for (final w in const ['일', '월', '화', '수', '목', '금', '토']) {
      expect(
        find.descendant(of: cardFinder, matching: find.text(w)),
        findsWidgets,
        reason: '요일 $w 는 카드 안',
      );
    }
    expect(
      find.descendant(
        of: cardFinder,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>).value.startsWith(
                'team-week-bars-',
              ),
        ),
      ),
      findsWidgets,
      reason: '주별 막대 그리드는 카드 안',
    );

    // 제목 줄과 세 탭은 카드 밖(위)에 그대로 남는다.
    expect(
      find.descendant(of: cardFinder, matching: find.text('팀장 월 달력')),
      findsNothing,
    );
    expect(
      find.descendant(
        of: cardFinder,
        matching: find.byKey(const Key('team-calendar-tabs')),
      ),
      findsNothing,
    );
    expect(
      find.descendant(of: section, matching: find.text('팀장 월 달력')),
      findsOneWidget,
    );
  });
}
