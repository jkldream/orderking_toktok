import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/employer/calendar/presentation/employer_calendar_page.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_site_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('캘린더·추가·오늘 현장 카드가 보인다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: EmployerCalendarPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('현장명 입력 후 추가'), findsOneWidget);
    expect(find.text('추가'), findsOneWidget);
    expect(find.textContaining('현장'), findsWidgets);
    expect(
      find.descendant(
        of: find.byType(EmployerSiteCard),
        matching: find.text('강남 자이 아파트 인테리어'),
      ),
      findsOneWidget,
    );
  });
}
