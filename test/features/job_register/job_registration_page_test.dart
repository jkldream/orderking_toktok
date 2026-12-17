import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/job_registration_page.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('01~05 섹션과 등록 CTA가 표시된다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const JobRegistrationPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('구인공고 등록'), findsOneWidget);
    expect(find.text('기본 현장 정보'), findsOneWidget);
    expect(find.text('기본 주소'), findsOneWidget);
    expect(find.text('모집 요건'), findsOneWidget);
    expect(find.text('준비물 및 상세내용'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('노무비 지급 방식'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('노무비 지급 방식'), findsOneWidget);
    expect(find.text('구인자 정보'), findsOneWidget);
    // 2026-12-18 팀장 직접 검수 29: 번호가 감지되면 입력·저장이 막힌다는 안내까지 적습니다.
    expect(
      find.textContaining('※ 전화번호등 연락처 기재는 할 수 없으며 이용이 제한될 수 있습니다.'),
      findsOneWidget,
    );
    // 식사 제공은 고르는 옵션이 아니라 고정 표시입니다 (검수 28).
    expect(find.byKey(const Key('job-meal-fixed')), findsOneWidget);
    expect(find.text('등록 주의사항'), findsNothing);
    expect(find.text('꿀팁'), findsNothing);
    expect(find.text('구인 공고 등록하기'), findsOneWidget);
  });

  testWidgets('등록하면 보드에 추가되고 화면이 pop된다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    late List<JobPostingMock> jobsAfterSubmit;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const JobRegistrationPage(),
                        ),
                      );
                    },
                    child: const Text('등록 열기'),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('등록 열기'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '등록테스트현장');

    // 첫 드롭다운은 '현장 선택'(검수 26·27), 공종 드롭다운은 두 번째입니다.
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('목공').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('우편번호 찾기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('서울 강남'));
    await tester.pumpAndSettle();

    // 지급 방식도 필수 — 고르기 전에는 안내가 보이고 단추가 잠긴다.
    expect(find.textContaining('필수 항목을 채워 주세요'), findsOneWidget);
    expect(find.textContaining('지급 방식'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('노무비 지급 방식'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('당일'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('구인 공고 등록하기'));
    await tester.pumpAndSettle();

    expect(find.text('등록 열기'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold)),
    );
    jobsAfterSubmit = container.read(jobBoardJobsProvider);
    expect(jobsAfterSubmit.first.siteName, '등록테스트현장');
  });
}
