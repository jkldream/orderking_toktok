import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/employer/job_manage/presentation/widgets/team_contract_exposure_card.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 업체가 보는 팀 카드 노출 범위 — 스펙 3.3 (2026-12-18 개정).
///
/// 업체에게는 **팀장 닉네임과 등급별(기공/준공/초공) 인원수만** 보입니다.
/// 팀원 이름·연락처·받는 일당은 배치 전·후 모두 비공개입니다.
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
    leaderName: '찬우',
    gradeHeadcounts: const {'기공': 2, '준공': 1, '초공': 0},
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

  testWidgets('배치 전에도 팀장과 등급별 인원수만 보인다', (tester) async {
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
    expect(find.byKey(const Key('employer-team-leader')), findsOneWidget);
    expect(find.textContaining('팀장 찬우'), findsOneWidget);
    // 등급별 인원수 — 기공 2 · 준공 1 · 초공 0
    expect(find.byKey(const Key('employer-team-grade-기공')), findsOneWidget);
    expect(find.text('기공'), findsOneWidget);
    expect(find.text('2명'), findsOneWidget);
    expect(find.text('1명'), findsOneWidget);
    expect(find.text('0명'), findsOneWidget);
    expect(
      find.byKey(const Key('employer-team-placement-state')),
      findsOneWidget,
    );
    // 팀원 이름·연락처는 배치 전에도 없다
    expect(find.textContaining('김성호'), findsNothing);
    expect(find.textContaining('010-'), findsNothing);
  });

  testWidgets('배치 확정 후에도 이름은 없고 등급별 인원수만 보인다', (tester) async {
    final calendar = TeamCalendarNotifier();
    calendar.placeTeam(
      job: job(),
      memberDays: {
        'm1': {DateTime(2026, 12, 18), DateTime(2026, 12, 19)},
        'm2': {DateTime(2026, 12, 18)},
      },
      memberProfiles: {
        for (final m in Mocks.teamMembers)
          if (m.membership.isMember) m.id: m,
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

    // 김성호·박정수 모두 기공 → 기공 2명. 이름은 어디에도 없다 (스펙 3.3).
    expect(find.byKey(const Key('employer-team-grade-기공')), findsOneWidget);
    expect(find.text('2명'), findsOneWidget);
    expect(find.textContaining('김성호'), findsNothing);
    expect(find.textContaining('박정수'), findsNothing);
    expect(find.textContaining('010-'), findsNothing);
    expect(find.textContaining('팀원 이름·연락처·받는 일당은 업체에 표시되지 않습니다'), findsOneWidget);

    // 금액(일당)도 카드에 없다
    final moneyPattern = RegExp(r'\d[\d,]*원');
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && w.data != null && moneyPattern.hasMatch(w.data!),
      ),
      findsNothing,
    );
  });
}
