import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/job_board/presentation/job_board_page.dart';
import 'package:order_king/shared/widgets/job_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('구인공고 페이지에 건수·카드·목업 현장명이 보인다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(
            body: JobBoardPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 모집 중인 공고 5건 — 근무일이 지난 공고(team-job-2)와 정원 충족 자동 마감(filled, job-1)은
    // 활성 목록에서 빠집니다.
    expect(find.textContaining('구인공고 5건'), findsOneWidget);
    expect(find.byType(JobCard), findsWidgets);
    expect(find.textContaining('분당'), findsOneWidget);
  });
}
