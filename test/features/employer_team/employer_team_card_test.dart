import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/employer/job_manage/presentation/widgets/team_contract_exposure_card.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 업체가 보는 팀 카드 노출 범위 (스펙 3.4·1.5) —
/// 체결 직후 팀(팀장·인원수)만 → 배치 후 이름·등급·날짜만.
/// 연락처·내부 일당은 업체에 보이지 않는다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpCard(WidgetTester tester, ProviderContainer container) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: TeamContractExposureCard(jobId: 'team-job-2'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  TeamContract contract({required bool placed}) => TeamContract(
    id: 'team-job-2',
    siteName: '영통 상가 목공',
    trade: '목공',
    employerName: '영통종합인테리어',
    startDate: DateTime(2026, 12, 18),
    endDate: DateTime(2026, 12, 24),
    headcount: 3,
    dailyWage: 280000,
    placementConfirmed: placed,
  );

  TeamJob job() => TeamJob(
    id: 'team-job-2',
    siteName: '영통 상가 목공',
    trade: '목공',
    region: '수원 영통',
    employerName: '영통종합인테리어',
    startDate: DateTime(2026, 12, 18),
    endDate: DateTime(2026, 12, 24),
    headcount: 3,
    dailyWage: 280000,
  );

  testWidgets('배치 전에는 팀(팀장·인원수)만 보인다', (tester) async {
    final container = ProviderContainer(
      overrides: [
        teamCalendarProvider.overrideWith(
          (ref) => TeamCalendarNotifier(
            initial: TeamCalendarState(
              contracts: [contract(placed: false)],
              assignments: const [],
              replacements: const [],
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await pumpCard(tester, container);

    expect(find.text('팀 계약 · 영통 상가 목공'), findsOneWidget);
    expect(
      find.byKey(const Key('employer-team-before-placement')),
      findsOneWidget,
    );
    expect(find.textContaining('지금은 팀(팀장·인원수)만 보입니다'), findsOneWidget);
    // 배치 전에는 팀원 이름·연락처가 없다
    expect(find.textContaining('김성호'), findsNothing);
    expect(find.textContaining('010-'), findsNothing);
  });

  testWidgets('배치 확정 후에는 이름·등급·투입 날짜만 보이고 연락처·일당은 없다', (tester) async {
    final calendar = TeamCalendarNotifier();
    calendar.placeTeam(
      job: job(),
      memberDays: {
        'm1': {DateTime(2026, 12, 18), DateTime(2026, 12, 19)},
        'm2': {DateTime(2026, 12, 18)},
      },
    );

    final container = ProviderContainer(
      overrides: [
        teamCalendarProvider.overrideWith((ref) => calendar),
        teamSettlementProvider.overrideWith(
          (ref) => TeamSettlementNotifier(initial: Mocks.teamMembers),
        ),
      ],
    );
    addTearDown(container.dispose);
    await pumpCard(tester, container);

    expect(find.byKey(const Key('employer-team-member-m1')), findsOneWidget);
    expect(find.textContaining('김성호 · 기공 · 12/18, 12/19'), findsOneWidget);
    expect(find.textContaining('박정수 · 기공 · 12/18'), findsOneWidget);
    expect(find.textContaining('팀원 연락처와 받는 일당은 업체에 표시되지 않습니다'), findsOneWidget);

    // 연락처·금액은 카드에 없다
    final moneyPattern = RegExp(r'\d[\d,]*원');
    expect(find.textContaining('010-'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && w.data != null && moneyPattern.hasMatch(w.data!),
      ),
      findsNothing,
    );
  });
}
