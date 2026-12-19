import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/applications/application/contract_change_provider.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/employer/calendar/application/input_check_table.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/site_dispatch_page.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_input_check_table.dart';
import 'package:order_king/features/worker/jobs/application/worker_job_status.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// **v1.8.0 느슨한 연동 원칙** 회귀 테스트 (스펙 1.3 · 1.4 · 2.1.3 · 3.3).
///
/// 1.3 기록은 연동·결정은 각자·확인은 돈에서 / 줄어드는 변경은 통보, 늘어나는 변경은 수락
/// 1.4 일별 투입 기록 3단계 · 3일 무응답 자동 확정 · 미입금 이의 제기 & 3일 유예
/// 2.1.3 업체 투입 체킹 표 (날짜 행 × 기공/준공/초공 열, 오늘 크게·내일 예정·누적)
/// 3.3 팀 계약 업체 노출(등급별 인원수만) · 펑크 교체 통보 규칙 · 팀 정산 3일
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  DateTime d(int month, int day) => DateTime(2026, month, day);

  ContractMock contract({
    String id = 'c-1',
    String siteId = 'site-1',
    DateTime? start,
    DateTime? end,
    int wage = 260000,
    String payMethod = '당일',
    Map<DateTime, double> workDays = const {},
    Map<DateTime, DateTime> paid = const {},
    DateTime? paymentSentAt,
    String techTier = '기공',
    ContractType type = ContractType.personal,
  }) => ContractMock(
    id: id,
    jobId: '',
    siteId: siteId,
    workerName: Mocks.myProfile.nickname,
    workerPhone: '010-1111-2222',
    trade: '목공',
    startDate: start ?? d(12, 14),
    endDate: end ?? d(12, 16),
    dailyWage: wage,
    employerName: '한빛건설',
    employerPhone: '010-8877-1200',
    techTier: techTier,
    payMethod: payMethod,
    workDays: workDays,
    paidConfirmedAt: paid,
    paymentSentAt: paymentSentAt,
    contractType: type,
  );

  group('1.3 계약 — 느슨한 연동 (줄어들면 통보, 늘어나면 수락)', () {
    test('기간 단축은 즉시 반영하고 통보만 한다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final contracts = container.read(contractsProvider.notifier);
      final c = contract();
      contracts.add(c);

      final outcome = contracts.changeEndDate(c.id, d(12, 15), at: d(12, 14));
      expect(outcome, ContractPeriodOutcome.shortened);

      // 계약 값은 바로 바뀌고, 기록은 '통보함'
      expect(contracts.byId(c.id)!.endDate, d(12, 15));
      final change = container.read(contractChangeProvider).single;
      expect(change.kind, ContractChangeKind.periodShorten);
      expect(change.effect, ContractChangeEffect.notifyOnly);
      expect(change.status, ContractChangeStatus.notified);
      expect(change.byLabel, '업체');
      // 상대(기술자)에게 알림이 남습니다.
      final notes = container.read(notificationCenterProvider).items;
      expect(
        notes.any(
          (n) =>
              n.title.contains('줄었습니다') && n.audience == AlertAudience.worker,
        ),
        isTrue,
      );
    });

    test('기간 연장은 수락 전까지 계약 값이 바뀌지 않고, 수락하면 반영된다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final contracts = container.read(contractsProvider.notifier);
      final c = contract();
      contracts.add(c);

      final outcome = contracts.changeEndDate(c.id, d(12, 20), at: d(12, 14));
      expect(outcome, ContractPeriodOutcome.pendingAccept);
      expect(contracts.byId(c.id)!.endDate, d(12, 16)); // 그대로

      final change = container.read(contractChangeProvider).single;
      expect(change.kind, ContractChangeKind.periodExtend);
      expect(change.effect, ContractChangeEffect.needsAccept);
      expect(change.isWaiting, isTrue);
      expect(container.read(contractChangeProvider.notifier).waiting.length, 1);

      // 상대 수락 → 그때 종료일이 바뀝니다.
      expect(contracts.acceptChange(change.id, at: d(12, 15)), isTrue);
      expect(contracts.byId(c.id)!.endDate, d(12, 20));
      expect(
        container.read(contractChangeProvider).single.status,
        ContractChangeStatus.accepted,
      );
    });

    test('기간 연장을 거절하면 계약 조건은 그대로다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final contracts = container.read(contractsProvider.notifier);
      final c = contract();
      contracts.add(c);

      contracts.changeEndDate(c.id, d(12, 22), at: d(12, 14));
      final change = container.read(contractChangeProvider).single;
      expect(contracts.declineChange(change.id), isTrue);
      expect(contracts.byId(c.id)!.endDate, d(12, 16));
      expect(
        container.read(contractChangeProvider).single.status,
        ContractChangeStatus.declined,
      );
    });

    test('정산이 확정(잠금)된 계약은 기간을 바꿀 수 없다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final contracts = container.read(contractsProvider.notifier);
      final c = contract(
        start: d(12, 10),
        end: d(12, 11),
        paid: {d(12, 10): d(12, 10), d(12, 11): d(12, 11)},
      );
      contracts.add(c);
      expect(
        contracts.changeEndDate(c.id, d(12, 12), at: d(12, 15)),
        ContractPeriodOutcome.locked,
      );
    });

    test('품수 조정은 방향과 무관하게 통보만 — 기록·상대 알림, 수락 대기 없음', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final ledger = container.read(poomLedgerProvider.notifier);
      final c = contract(start: d(12, 20), end: d(12, 22)); // 미래 계약(잠금 아님)

      final ok = ledger.setDay(
        contract: c,
        day: d(12, 21),
        value: 0.5,
        reason: PoomReason.rain,
      );
      expect(ok, isTrue);

      final change = container.read(contractChangeProvider).single;
      expect(change.kind, ContractChangeKind.poomAdjust);
      expect(change.effect, ContractChangeEffect.notifyOnly);
      expect(change.status, ContractChangeStatus.notified);
      expect(change.before, '1');
      expect(change.after, '0.5');
      expect(change.reason, '우천');
      expect(container.read(contractChangeProvider.notifier).waiting, isEmpty);

      final notes = container.read(notificationCenterProvider).items;
      expect(notes.any((n) => n.title.contains('품수 변경')), isTrue);
      expect(
        container.read(poomLedgerProvider).logs.single.before,
        1.0,
      );
    });

    test('팀원 배치 = 비공개 계약 — contracts 모형(TEAM_MEMBER)으로 만들어져 같은 정산 로직을 쓴다', () {
      final now = d(12, 18);
      final calendar = TeamCalendarNotifier(clock: () => now);
      final job = TeamJob(
        id: 'team-job-9',
        siteName: '광교 빌라 목공',
        trade: '목공',
        region: '수원 영통',
        employerName: '하늘인테리어',
        startDate: d(12, 18),
        endDate: d(12, 20),
        headcount: 2,
        dailyWage: 270000,
      );
      calendar.placeTeam(
        job: job,
        memberDays: {
          'm1': {d(12, 18), d(12, 19)},
        },
        memberProfiles: {for (final m in Mocks.teamMembers) m.id: m},
      );

      final rows = calendar.state.memberContracts;
      expect(rows, hasLength(1));
      final row = rows.single;
      expect(row.contractType, ContractType.teamMember);
      expect(row.jobId, 'team-job-9');
      expect(row.workerName, '김성호');
      expect(row.techTier, '기공');
      expect(row.dailyWage, 260000); // 팀 내부 일당
      expect(row.startDate, d(12, 18));
      expect(row.endDate, d(12, 19));
      // 개인 계약과 같은 일정·품수·정산 계산을 그대로 씁니다.
      expect(row.totalPoom, 2.0);
      expect(row.totalAmount, 520000);
      expect(row.settlementOn(now), ContractSettlement.scheduled);
    });
  });

  group('1.4 정산 — 일별 기록 3단계 · 3일 무응답 자동 확정 · 미입금 이의 3일 유예', () {
    test('한쪽만 확인하고 3일이 지나면 무응답 자동 확정된다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final contracts = container.read(contractsProvider.notifier);
      final c = contract(
        start: d(12, 10),
        end: d(12, 11),
        paymentSentAt: d(12, 12),
      );
      contracts.add(c);

      // 2일째 — 아직 자동 확정 전
      expect(contracts.autoConfirmDue(at: d(12, 14)), 0);
      expect(contracts.byId(c.id)!.unpaidDays, hasLength(2));

      // 3일째 — 남은 날이 모두 확인 처리되고 자동 확정 시각이 남습니다.
      expect(contracts.autoConfirmDue(at: d(12, 15)), 1);
      final done = contracts.byId(c.id)!;
      expect(done.unpaidDays, isEmpty);
      expect(done.autoConfirmedAt, d(12, 15));
      expect(done.settlementOn(d(12, 15)), ContractSettlement.done);
      final notes = container.read(notificationCenterProvider).items;
      expect(notes.any((n) => n.title.contains('무응답 자동 확정')), isTrue);
    });

    test('미입금 이의 제기 — 기한 전엔 안 되고, 누르면 업체 알림 + 3일 유예', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final contracts = container.read(contractsProvider.notifier);
      final c = contract(start: d(12, 10), end: d(12, 11), payMethod: '당일');
      contracts.add(c);

      // 기한(12/11) 전
      expect(contracts.claimUnpaid(c.id, at: d(12, 11)), UnpaidClaimOutcome.notDue);

      // 기한 다음 날 — 이의 제기 가능. 바로 미지불이 아닙니다.
      expect(contracts.claimUnpaid(c.id, at: d(12, 12)), UnpaidClaimOutcome.claimed);
      final claimed = contracts.byId(c.id)!;
      expect(
        claimed.unpaidClaimStateOn(d(12, 12)),
        UnpaidClaimState.grace,
      );
      expect(claimed.unpaidClaimStateOn(d(12, 14)), UnpaidClaimState.grace);
      expect(claimed.unpaidClaimStateOn(d(12, 15)), UnpaidClaimState.confirmed);
      // 유예 중에는 '미지불 N일'이 아니라 '미지불 유예 중'으로만 보입니다.
      final board = buildWorkerJobBoard(
        applications: const [],
        contracts: [claimed],
        jobs: const [],
        today: d(12, 13),
      );
      expect(board.rows.single.statusLabel, '미지불 유예 중');
      // 유예 중에도 지급 기한 경과일은 실제 경과일(12/13 − 12/11)로 셈합니다
      // (2026-12-19 P3: `0일 지났습니다` 대신 오늘/경과일을 바르게 적기 위해).
      expect(board.rows.single.overdueDays, 2);

      // 업체에게만 알림이 갑니다.
      final notes = container.read(notificationCenterProvider).items;
      final claimNote = notes.firstWhere((n) => n.title.contains('미입금 이의 제기'));
      expect(claimNote.audience, AlertAudience.order);
      expect(claimNote.body, contains('3일 유예'));

      // 유예가 지나면 미지불로 표시·카운트되고 경과일이 붙습니다.
      final later = buildWorkerJobBoard(
        applications: const [],
        contracts: [claimed],
        jobs: const [],
        today: d(12, 15),
      );
      expect(later.rows.single.statusLabel, '미지불 4일');
      expect(later.rows.single.overdueDays, 4);
    });

    test('지난 미확인 건은 내 일감 현황에 이의 제기 버튼(가능 표시)으로 뜬다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final c = contract(start: d(12, 10), end: d(12, 11));
      final board = buildWorkerJobBoard(
        applications: const [],
        contracts: [c],
        jobs: const [],
        today: d(12, 15),
      );
      final row = board.rows.single;
      expect(row.stage, WorkerJobStage.paymentDue);
      expect(row.statusLabel, '입금대기');
      expect(row.canClaimUnpaid, isTrue);
      expect(row.claimState, UnpaidClaimState.none);
      // 이의 제기 전에는 `미지불 N일`로 표시하지 않지만, 지급 기한 경과일은 바르게 담습니다.
      expect(row.statusLabel, '입금대기');
      expect(row.overdueDays, 4);
      expect(row.payDueNote, '지급 기한이 4일 지났습니다');
    });

    test('유예 안에 철회하면 표시가 남지 않는다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final contracts = container.read(contractsProvider.notifier);
      final c = contract(start: d(12, 10), end: d(12, 11));
      contracts.add(c);
      contracts.claimUnpaid(c.id, at: d(12, 12));

      expect(
        contracts.withdrawUnpaidClaim(c.id, at: d(12, 13)),
        UnpaidClaimOutcome.withdrawn,
      );
      final after = contracts.byId(c.id)!;
      expect(after.unpaidClaimAt, isNull);
      expect(after.unpaidClaimStateOn(d(12, 20)), UnpaidClaimState.none);
      // 유예가 지나면 철회할 수 없습니다.
      contracts.claimUnpaid(c.id, at: d(12, 20));
      expect(
        contracts.withdrawUnpaidClaim(c.id, at: d(12, 25)),
        UnpaidClaimOutcome.graceOver,
      );
    });

    test('이의 제기 뒤 입금 확인을 하면 미지불 표시가 사라진다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final contracts = container.read(contractsProvider.notifier);
      final c = contract(start: d(12, 10), end: d(12, 11));
      contracts.add(c);
      contracts.claimUnpaid(c.id, at: d(12, 12));
      expect(
        contracts.byId(c.id)!.unpaidClaimStateOn(d(12, 16)),
        UnpaidClaimState.confirmed,
      );

      contracts.confirmPaymentAll(c.id, at: d(12, 16));
      final paid = contracts.byId(c.id)!;
      expect(paid.unpaidDays, isEmpty);
      expect(paid.unpaidClaimStateOn(d(12, 16)), UnpaidClaimState.none);
    });

    test('일별 투입 기록 단계 — 예정 / 당일 기록 / 최종 확정(잠금)', () {
      final target = contract(start: d(12, 16), end: d(12, 18));
      // 오늘(12/18)보다 뒤인 날은 '예정', 오늘은 '당일 기록'
      expect(target.inputStageOn(d(12, 19), d(12, 18)), InputDayStage.planned);
      expect(target.inputStageOn(d(12, 18), d(12, 18)), InputDayStage.recorded);
      expect(target.inputStageOn(d(12, 17), d(12, 18)), InputDayStage.recorded);

      final locked = contract(
        start: d(12, 16),
        end: d(12, 18),
        paid: {
          d(12, 16): d(12, 16),
          d(12, 17): d(12, 17),
          d(12, 18): d(12, 18),
        },
      );
      expect(locked.lockedAt(d(12, 20)), isTrue);
      expect(locked.inputStageOn(d(12, 17), d(12, 20)), InputDayStage.locked);
    });

    test('잠긴 계약은 품수를 고칠 수 없다 (최종 확정에서 잠근다)', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final ledger = container.read(poomLedgerProvider.notifier);
      // 지난 계약 + 모든 날 입금 확인 = 최종 확정(잠금)
      final locked = contract(
        start: DateTime(2025, 1, 1),
        end: DateTime(2025, 1, 2),
        paid: {
          DateTime(2025, 1, 1): DateTime(2025, 1, 1),
          DateTime(2025, 1, 2): DateTime(2025, 1, 2),
        },
      );
      expect(ledger.setDay(
        contract: locked,
        day: DateTime(2025, 1, 1),
        value: 0.5,
        reason: PoomReason.other,
      ), isFalse);
      expect(container.read(poomLedgerProvider).logs, isEmpty);
      expect(container.read(contractChangeProvider), isEmpty);
    });
  });

  group('2.1.3 업체 투입 체킹 표', () {
    SiteProcessMock process() => SiteProcessMock(
      id: 'proc-x',
      name: '목공',
      startDate: d(12, 16),
      endDate: d(12, 19),
      seniorHeadcount: 2,
      midHeadcount: 1,
      juniorHeadcount: 0,
      seniorWageWon: 260000,
      midWageWon: 220000,
      juniorWageWon: 180000,
    );

    test('날짜가 행, 기공/준공/초공이 열이고 계획 인원이 전 기간 깔린다', () {
      final table = buildInputCheckTable(
        process: process(),
        contracts: const [],
        poomValues: const {},
        today: d(12, 17),
      );
      expect(table.grades, ['기공', '준공', '초공']);
      expect(table.days, hasLength(4));
      for (final day in table.days) {
        expect(day.plannedHeadcount('기공'), 2);
        expect(day.plannedHeadcount('준공'), 1);
        expect(day.plannedHeadcount('초공'), 0);
        expect(day.headcount('기공'), 0); // 배치 전
        expect(day.cells['기공']!.label, '2→0');
      }
      expect(table.today!.monthDayLabel, '12/17');
      expect(table.tomorrow!.monthDayLabel, '12/18');
      expect(table.today!.stage, InputDayStage.recorded);
      expect(table.tomorrow!.stage, InputDayStage.planned);
    });

    test('오늘 투입 크게·내일 예정·누적 품수·예상 정산액 — 변경된 날은 원래 숫자와 함께', () {
      final contracts = [
        contract(
          id: 'p1',
          start: d(12, 16),
          end: d(12, 19),
          techTier: '기공',
          wage: 260000,
        ),
        contract(
          id: 'p2',
          start: d(12, 16),
          end: d(12, 19),
          techTier: '준공',
          wage: 220000,
        ),
      ];
      final table = buildInputCheckTable(
        process: process(),
        contracts: contracts,
        // 12/18 기공 한 명이 0품 휴무 → 인원 1, 품수 2.0 (준공 1)
        poomValues: {
          'p1': {20261218: 0.0},
        },
        today: d(12, 17),
      );

      expect(table.today!.headcount('기공'), 1);
      expect(table.today!.headcount('준공'), 1);
      expect(table.today!.cells['기공']!.changed, isTrue);
      expect(table.today!.cells['기공']!.label, '2→1');
      expect(table.todaySummary, '기공 1 · 준공 1 · 초공 0');
      // 12/18 기공 한 명이 0품 → 내일 예정에도 그대로 반영됩니다.
      expect(table.tomorrowSummary, '12/18 · 기공 0 · 준공 1 · 초공 0');

      // 누적(오늘까지 16·17일) = 기공 2 + 준공 2 = 4품
      expect(table.cumulativePoom, 4.0);
      // 전 기간 4일 × 2명 = 8품 - 0품 1 = 7품 → 예상 정산액
      expect(table.plannedPoom, 7.0);
      expect(
        table.expectedAmount,
        (260000 * 3) + (220000 * 4),
      );
      expect(table.totalsLine, contains('누적 4품'));
      expect(table.totalsLine, contains('예상 정산액'));
      expect(
        table.changedDays.map((day) => day.monthDayLabel),
        contains('12/18'),
      );
    });

    testWidgets('인력배치 화면의 투입 체킹 표 위젯이 오늘·내일·누적을 보여 준다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(
              body: SingleChildScrollView(
                child: EmployerInputCheckTable(
                  siteId: 'site-1',
                  processId: 'proc-1a',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('input-check-table')), findsOneWidget);
      expect(find.byKey(const Key('input-check-today')), findsOneWidget);
      expect(find.byKey(const Key('input-check-tomorrow')), findsOneWidget);
      expect(find.byKey(const Key('input-check-totals')), findsOneWidget);
      // 목업: site-1 ·proc-1a 목공 = 기공 2 · 준공 1, 배치 계약도 2·1
      expect(find.byKey(const Key('input-check-today-기공')), findsOneWidget);
      expect(find.text('약속 2'), findsWidgets);
      expect(find.textContaining('예상 정산액'), findsOneWidget);
    });
  });

  group('3.3 팀 — 등급별 인원수만 · 펑크 교체 통보 규칙 · 정산 3일', () {
    test('같은 등급으로 교체하면 업체 무통보, 등급이 바뀌면 자동 통보', () {
      final now = d(12, 18);
      final calendar = TeamCalendarNotifier(clock: () => now);
      final assignments = calendar.state.assignments
          .where((a) => a.jobId == 'team-contract-1')
          .toList();
      final target = assignments.first;

      // m1(기공) → m3(준공) : 등급 구성이 바뀜 → 통보
      final changed = calendar.replaceAssignment(
        target.id,
        withMemberId: 'm3',
        fromMemberName: '김성호',
        toLabel: '이현우',
        fromTier: '기공',
        toTier: '준공',
        compositionBefore: '기공 2 · 준공 2',
        compositionAfter: '기공 1 · 준공 3',
      );
      expect(changed, isNotNull);
      expect(changed!.notifiedEmployer, isTrue);

      // m2(기공) → 다른 기공 팀원 : 등급 구성 동일 → 무통보(팀장 장부만)
      final second = calendar.state.assignments
          .where((a) => a.jobId == 'team-contract-1' && a.memberId == 'm2')
          .first;
      final same = calendar.replaceAssignment(
        second.id,
        withMemberId: 'm3',
        fromMemberName: '박정수',
        toLabel: '이현우',
        fromTier: '기공',
        toTier: '기공',
      );
      expect(same!.notifiedEmployer, isFalse);
      // 기록은 둘 다 남습니다.
      expect(calendar.state.replacements, hasLength(2));
    });

    test('팀 정산 — 3일 무응답 자동 확정, 미입금 이의를 제기한 팀원은 자동 확정하지 않는다', () {
      final t0 = d(12, 10);
      var now = t0;
      final notifier = TeamSettlementNotifier(clock: () => now);
      TeamMember byId(String id) => notifier.state.firstWhere((m) => m.id == id);

      notifier.confirmAllLeader();
      expect(byId('m1').stage, PayStage.leaderOk);
      expect(byId('m1').autoConfirmAt, t0.add(const Duration(days: 3)));

      // m1만 이의 제기 → 3일 유예
      expect(notifier.claimUnpaid('m1'), UnpaidClaimState.grace);
      expect(byId('m1').unpaidClaimStateOn(t0), UnpaidClaimState.grace);

      now = t0.add(const Duration(days: 3));
      // 이의 제기한 m1은 무응답이 아니므로 자동 확정하지 않습니다.
      final autoConfirmed = notifier.autoConfirmDue();
      expect(autoConfirmed, 3); // m2·m3·m4
      expect(byId('m1').stage, PayStage.leaderOk);
      // 나머지 팀원은 자동 확정
      expect(byId('m2').stage, PayStage.memberOk);
      // 3일이 지나면 m1은 미지불로 표시됩니다.
      expect(byId('m1').unpaidClaimStateOn(now), UnpaidClaimState.confirmed);
    });

    test('팀 계약 카드 데이터 — 등급별 인원수와 팀장만 남고 이름은 없다', () {
      final calendar = TeamCalendarNotifier();
      final job = TeamJob(
        id: 'team-job-7',
        siteName: '영통 상가 목공',
        trade: '목공',
        region: '수원 영통',
        employerName: '영통종합인테리어',
        startDate: d(12, 18),
        endDate: d(12, 20),
        headcount: 2,
        dailyWage: 280000,
      );
      calendar.placeTeam(
        job: job,
        memberDays: {
          'm1': {d(12, 18)},
          'm3': {d(12, 18)},
        },
        memberProfiles: {for (final m in Mocks.teamMembers) m.id: m},
      );
      final placed = calendar.state.contracts
          .firstWhere((c) => c.id == 'team-job-7');
      expect(placed.leaderName, Mocks.myProfile.nickname);
      expect(placed.gradeHeadcounts['기공'], 1);
      expect(placed.gradeHeadcounts['준공'], 1);
      expect(placed.gradeHeadcounts['초공'], 0);
      // 팀원별 비공개 계약도 함께 생깁니다.
      expect(calendar.state.memberContractsOf('team-job-7'), hasLength(2));
    });
  });

  _dispatchPageTests();
}

/// 인력배치 화면 전체 — 투입 체킹 표와 계약 기간 변경(연장=수락 대기)이 실제 화면에서 동작하는지.
void _dispatchPageTests() {
  testWidgets('인력배치 화면 — 투입 체킹 표·변경 통보 기록·계약 기간 연장(수락 대기)', (tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const SiteDispatchPage(siteId: 'site-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('인력배치'), findsOneWidget);
    expect(find.byKey(const Key('dispatch-total-period')), findsOneWidget);

    // 투입 체킹 표는 체결 리스트 아래 — 스크롤해서 찾습니다.
    await tester.scrollUntilVisible(
      find.byKey(const Key('input-check-table')),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.byKey(const Key('input-check-table')), findsOneWidget);
    expect(find.byKey(const Key('input-check-today')), findsOneWidget);
    expect(find.byKey(const Key('input-check-totals')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('변경 통보 기록'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('변경 통보 기록'), findsOneWidget);
    expect(find.textContaining('줄어드는 변경'), findsOneWidget);

    // 계약 기간 연장 — 돈이 늘어나는 변경이라 상대 수락을 기다립니다 (스펙 1.3).
    await tester.scrollUntilVisible(
      find.text('계약 기간').first,
      400,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('계약 기간').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('period-target')), findsOneWidget);

    await tester.tap(find.byKey(const Key('period-plus')));
    await tester.pumpAndSettle();
    expect(find.textContaining('기간 연장'), findsWidgets);
    expect(find.textContaining('상대 수락'), findsWidgets);

    await tester.tap(find.byKey(const Key('period-apply')));
    await tester.pumpAndSettle();
    expect(find.textContaining('상대 수락을 기다립니다'), findsOneWidget);
    expect(
      container.read(contractChangeProvider).any((c) => c.isWaiting),
      isTrue,
    );
  });
}
