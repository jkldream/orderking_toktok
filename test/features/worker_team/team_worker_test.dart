import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:order_king/shared/widgets/month_bar_layout.dart';

/// 기술자 팀 (스펙 3.4) — 한 번에 1팀·초대 7일 만료·오픈 이벤트 무료 표기·
/// 팀장 월 달력 [현장별|팀원별]·팀원 고유 색상·단가/발자취 대시보드·
/// 팀 공고 지원·달력 배치·펑크 교체·정산 3일 자동 완료·팀장 탈퇴/해산.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// 팀 화면의 하위 탭 — [정산 | 팀원 | 일정 | 공고·초대] (검수 3.4-1).
  Future<void> openTeamTab(WidgetTester tester, String tabName) async {
    await tapAt(tester, find.byKey(Key('team-tab-$tabName')));
  }

  Future<ProviderContainer> pumpWorkerTeam(
    WidgetTester tester, {
    List<Override> overrides = const [],
  }) async {
    final container = ProviderContainer(overrides: overrides);
    addTearDown(container.dispose);
    container.read(modeProvider.notifier).setMode(AppMode.worker);
    await tester.binding.setSurfaceSize(const Size(900, 1600));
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
    return container;
  }

  group('팀 소속·초대 규칙', () {
    test('한 번에 1팀에만 소속 — 다른 팀에 팀원이면 수락이 막힌다', () {
      final notifier = TeamInviteNotifier(
        initial: [
          TeamInvite(
            id: 'a',
            leaderName: '한빛소장',
            teamName: '한빛건설',
            trade: '목공',
            dailyWage: 270000,
            sentAt: DateTime(2026, 12, 15),
            status: TeamInviteStatus.member,
          ),
          TeamInvite(
            id: 'b',
            leaderName: '박팀장',
            teamName: '대성인테리어',
            trade: '목공',
            dailyWage: 260000,
            sentAt: DateTime(2026, 12, 16),
          ),
        ],
        clock: () => DateTime(2026, 12, 17, 9),
      );

      expect(notifier.accept('b'), isFalse);
      expect(notifier.acceptBlockReason('b'), contains('한 번에 1팀'));
      expect(notifier.byId('b')!.status, TeamInviteStatus.waiting);

      expect(notifier.leave('a'), isTrue);
      expect(notifier.accept('b'), isTrue);
      expect(notifier.byId('b')!.status, TeamInviteStatus.member);
      expect(notifier.acceptBlockReason('b'), '이미 답한 초대입니다.');
    });

    test('초대는 7일 뒤 만료된다', () {
      final now = DateTime(2026, 12, 17, 9);
      final notifier = TeamInviteNotifier(
        initial: [
          TeamInvite(
            id: 'old',
            leaderName: '한빛소장',
            teamName: '한빛건설',
            trade: '목공',
            dailyWage: 270000,
            sentAt: now.subtract(const Duration(days: 8)),
          ),
        ],
        clock: () => now,
      );
      expect(
        notifier.byId('old')!.expiresAt,
        now.subtract(const Duration(days: 1)),
      );
      expect(notifier.acceptBlockReason('old'), contains('만료'));
      expect(notifier.accept('old'), isFalse);
      expect(notifier.byId('old')!.status, TeamInviteStatus.expired);
    });
  });

  group('팀 정산 — 3일 자동 완료', () {
    test('팀장 확인 뒤 3일이 지나면 자동 확인 완료가 된다', () {
      final t0 = DateTime(2026, 12, 10, 9);
      var now = t0;
      final center = NotificationCenter();
      final notifier = TeamSettlementNotifier(
        notifications: center,
        clock: () => now,
      );
      TeamMember byId(String id) =>
          notifier.state.firstWhere((m) => m.id == id);

      notifier.confirmLeader('m1');
      expect(byId('m1').stage, PayStage.leaderOk);
      expect(byId('m1').leaderConfirmedAt, t0);
      expect(byId('m1').autoConfirmAt, t0.add(const Duration(days: 3)));
      expect(byId('m1').daysUntilAutoConfirm(t0), 3);

      now = t0.add(const Duration(days: 2));
      expect(notifier.autoConfirmDue(), 0);
      expect(byId('m1').stage, PayStage.leaderOk);

      now = t0.add(const Duration(days: 3));
      expect(notifier.autoConfirmDue(), 1);
      expect(byId('m1').stage, PayStage.memberOk);
      expect(byId('m1').autoConfirmed, isTrue);
      expect(center.items.first.title, contains('자동 완료'));
      // 다른 팀원은 그대로
      expect(byId('m2').stage, PayStage.before);
    });

    test('일당·색상 수정은 기록과 알림을 남긴다', () {
      final center = NotificationCenter();
      final notifier = TeamSettlementNotifier(notifications: center);
      expect(notifier.setWage('m1', 300000), isTrue);
      expect(notifier.state.firstWhere((m) => m.id == 'm1').dailyWage, 300000);
      expect(center.items.first.title, contains('일당이 수정되었습니다'));
      expect(notifier.setWage('m1', 0), isFalse);

      expect(notifier.setColor('m1', 5), isTrue);
      expect(
        notifier.state.firstWhere((m) => m.id == 'm1').memberColorIndex,
        5,
      );
      expect(notifier.setColor('m1', 5), isFalse); // 같은 색
      // 초대 대기·나감은 일당 수정 대상이 아니다
      expect(notifier.setWage('m5', 300000), isFalse);
      expect(notifier.setWage('m6', 300000), isFalse);
    });
  });

  group('팀 정보·탈퇴·해산', () {
    test('무료 기한 필드를 갖고, 위임·해산·팀 만들기가 동작한다', () {
      final now = DateTime(2026, 12, 17, 9);
      final notifier = TeamInfoNotifier(clock: () => now);
      expect(notifier.state.name, '봉담 목수팀');
      expect(notifier.state.freeUntil, isNull);
      expect(notifier.state.premiumExpiresAt, isNull);
      expect(notifier.state.currentLeader, Mocks.myProfile.nickname);

      expect(notifier.delegateTo('김성호'), isTrue);
      expect(notifier.state.currentLeader, '김성호');
      expect(notifier.disband(), isTrue);
      expect(notifier.state.disbanded, isTrue);
      expect(notifier.state.disbandedAt, now);
      expect(notifier.delegateTo('박정수'), isFalse); // 해산 뒤에는 위임 불가

      expect(notifier.createTeam('  '), isFalse);
      expect(notifier.createTeam('광교 목수팀'), isTrue);
      expect(notifier.state.name, '광교 목수팀');
      expect(notifier.state.disbanded, isFalse);
      expect(notifier.state.delegatedTo, '');
    });

    test('진행 중인 팀 계약이 있으면 팀장 탈퇴·해산이 막힌다', () {
      final today = DateTime(2026, 12, 17);
      TeamContract c(int id, DateTime s, DateTime e) => TeamContract(
        id: 'c$id',
        siteName: '현장$id',
        trade: '목공',
        employerName: '업체',
        startDate: s,
        endDate: e,
        headcount: 4,
        dailyWage: 270000,
      );
      final contracts = [
        c(1, DateTime(2026, 12, 14), DateTime(2026, 12, 19)), // 진행 중
        c(2, DateTime(2026, 12, 1), DateTime(2026, 12, 5)), // 끝남
      ];
      final blockers = leaderLeaveBlockers(contracts, today: today);
      expect(blockers, hasLength(1));
      expect(blockers.first.id, 'c1');
      expect(
        leaderLeaveBlockers(contracts, today: DateTime(2026, 12, 20)),
        isEmpty,
      );
    });
  });

  group('팀 달력·공고·교체', () {
    test('팀 공고 지원은 팀장 단독, 지원 시 팀원 수는 업체에 보이지 않는다', () {
      final center = NotificationCenter();
      final notifier = TeamJobsNotifier(
        notifications: center,
        clock: () => DateTime(2026, 12, 17),
      );
      final open = notifier.state.firstWhere(
        (j) => j.stage == TeamJobStage.open,
      );
      expect(notifier.apply(open.id), isTrue);
      expect(notifier.byId(open.id)!.stage, TeamJobStage.applied);
      expect(notifier.apply(open.id), isFalse);
      expect(center.items.first.title, '팀 공고에 지원했습니다');
      expect(center.items.first.body, contains('팀원 수는 업체에 보이지 않습니다'));
      // 팀 금액은 1인당 일당 × 인원
      expect(open.totalAmount, open.dailyWage * open.headcount);
    });

    test('달력 배치 확정 → 팀원에게 알림만(수락·거절 없음), 교체 기록·업체 알림', () {
      final center = NotificationCenter();
      final now = DateTime(2026, 12, 17, 9);
      final calendar = TeamCalendarNotifier(
        notifications: center,
        clock: () => now,
      );
      final jobs = TeamJobsNotifier(notifications: center, clock: () => now);
      final hired = jobs.state.firstWhere((j) => j.stage == TeamJobStage.hired);
      final d1 = DateTime(2026, 12, 18);
      final d2 = DateTime(2026, 12, 19);

      final count = calendar.placeTeam(
        job: hired,
        memberDays: {
          'm1': {d1, d2},
          'm2': {d1},
        },
      );
      expect(count, 3);
      expect(center.items.first.title, '팀원 2명에게 배치 알림을 보냈습니다');
      expect(
        calendar.state.assignments.where((a) => a.jobId == hired.id).length,
        3,
      );
      final contract = calendar.state.contracts.firstWhere(
        (c) => c.id == hired.id,
      );
      expect(contract.placementConfirmed, isTrue);
      expect(
        calendar.state.assignments
            .where((a) => a.jobId == hired.id && a.day == d1)
            .length,
        2,
      );

      jobs.markPlaced(hired.id);
      expect(jobs.byId(hired.id)!.stage, TeamJobStage.placed);

      // 펑크 교체 — m1을 용병(일반 구인)으로
      final target = calendar.state.assignments.firstWhere(
        (a) => a.jobId == hired.id && a.memberId == 'm1' && a.day == d1,
      );
      final record = calendar.replaceAssignment(
        target.id,
        mercenaryName: '용병 모집 중',
        fromMemberName: '김성호',
        toLabel: '용병(일반 구인)',
      );
      expect(record, isNotNull);
      expect(record!.isMercenary, isTrue);
      expect(record.toLabel, '용병(일반 구인)');
      expect(calendar.state.replacements, hasLength(1));
      final updated = calendar.state.assignments.firstWhere(
        (a) => a.id == target.id,
      );
      expect(updated.isMercenary, isTrue);
      expect(updated.memberId, '');
      expect(center.items.first.title, '팀원 교체 — 업체에 알렸습니다');

      // 다른 팀원으로 교체
      final target2 = calendar.state.assignments.firstWhere(
        (a) => a.jobId == hired.id && a.memberId == 'm1' && a.day == d2,
      );
      final r2 = calendar.replaceAssignment(
        target2.id,
        withMemberId: 'm3',
        fromMemberName: '김성호',
        toLabel: '이현우',
      );
      expect(r2, isNotNull);
      expect(r2!.isMercenary, isFalse);
      expect(
        calendar.state.assignments
            .firstWhere((a) => a.id == target2.id)
            .memberId,
        'm3',
      );
      expect(calendar.state.replacements, hasLength(2));
      // 교체할 대상이 없으면 아무 일도 없음
      expect(
        calendar.replaceAssignment(
          target2.id,
          fromMemberName: '이현우',
          toLabel: '',
        ),
        isNull,
      );
    });
  });

  group('팀 화면', () {
    testWidgets('팀 화면 — 하위 탭 3개와 각 탭 내용(달력·단가·공고·해산)', (tester) async {
      await pumpWorkerTeam(tester);

      // 팀 이름과 무료 표기는 어느 탭에서나 위에 보인다.
      expect(find.text('오픈 이벤트 무료 이용 중 — 팀 기능 포함 전원 무료'), findsOneWidget);
      expect(find.textContaining('봉담 목수팀 · 팀장 봉담 목수'), findsOneWidget);
      expect(find.textContaining('팀 만들기 자리는 준비 중'), findsNothing);

      // 하위 탭 세 개 — 일정 탭은 없어지고 팀장 월 달력이 맨 위에 항상 있다 (검수안 4).
      expect(find.byKey(const Key('team-sub-tabs')), findsOneWidget);
      for (final label in ['정산', '팀원', '공고·초대']) {
        expect(
          find.descendant(
            of: find.byKey(const Key('team-sub-tabs')),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(
          of: find.byKey(const Key('team-sub-tabs')),
          matching: find.text('일정'),
        ),
        findsNothing,
      );

      // 첫 탭은 정산 — 확인 진행 카드가 바로 보이고, 달력은 그 위(맨 위)에 있다.
      expect(find.text('확인 진행'), findsOneWidget);
      expect(find.text('팀장 월 달력'), findsOneWidget);
      // 달력이 하위 탭보다 위에 있다 — 들어오자마자 상단에 월 달력.
      expect(
        tester.getRect(find.text('팀장 월 달력')).top,
        lessThan(tester.getRect(find.byKey(const Key('team-sub-tabs'))).top),
      );
      // 업체·개인 달력과 통일된 월 달력(2026-12-19) — 날짜 숫자 줄은 납작하고,
      // 그 아래 막대 안에 현장 이름이 직접 찍힙니다.
      final dayCell = find.byKey(const Key('team-cal-day-10'));
      expect(dayCell, findsOneWidget);
      expect(tester.getSize(dayCell).height, lessThanOrEqualTo(40));
      final now10 = DateTime.now();
      final month10 = DateTime(now10.year, now10.month);
      final day10 = DateTime(now10.year, now10.month, 10);
      final weekOf10 = monthCalendarWeeks(month10).firstWhere(
        (w) =>
            !w.isAfter(day10) && w.add(const Duration(days: 6)).isAfter(day10),
      );
      final weekBars = find.byKey(
        ValueKey<String>(
          'team-week-bars-${weekOf10.year}-${weekOf10.month}-${weekOf10.day}',
        ),
      );
      expect(weekBars, findsOneWidget);
      expect(
        tester.getRect(weekBars).top,
        greaterThanOrEqualTo(tester.getRect(dayCell).bottom - 1),
        reason: '막대는 날짜 숫자 아래',
      );
      // 상단 세 탭 — ① 현장 일정 ② 출역한 날 ③ 출역 + 배치 예정 (2026-12-19 라벨 다듬음)
      expect(find.byKey(const Key('team-calendar-tabs')), findsOneWidget);
      for (final label in ['현장 일정', '출역한 날', '출역 + 배치 예정']) {
        expect(
          find.descendant(
            of: find.byKey(const Key('team-calendar-tabs')),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
      }
      // 오더 탭 — 현장 막대, 오늘 날짜를 누르면 하단 현장 박스 → 펼치면 인원 배치 버튼
      expect(find.text('봉담 다가구주택 목공'), findsWidgets);
      await tapAt(
        tester,
        find.byKey(Key('team-cal-day-${DateTime.now().day}')),
      );
      expect(
        find.byKey(const Key('team-cal-day-site-box-title')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('team-cal-site-box-team-contract-1')),
        findsOneWidget,
      );
      await tapAt(
        tester,
        find.byKey(const Key('team-cal-site-box-toggle-team-contract-1')),
      );
      expect(
        find.byKey(const Key('team-cal-dispatch-team-contract-1')),
        findsOneWidget,
      );
      // 근무한 날 탭 → 팀원별 실제 근무일 목록
      await tapAt(tester, find.byKey(const Key('team-calendar-tab-worked')));
      expect(find.byKey(const Key('team-member-row-m1')), findsOneWidget);
      expect(find.byKey(const Key('team-member-row-m4')), findsOneWidget);
      // 근무한 날 + 배치 예정 탭 — 앞으로의 확정 배치까지
      await tapAt(
        tester,
        find.byKey(const Key('team-calendar-tab-workedPlanned')),
      );
      expect(find.byKey(const Key('team-member-row-m1')), findsOneWidget);

      // 팀원 탭 — 내부 단가·발자취 (팀장 전용)
      await openTeamTab(tester, 'members');
      expect(find.text('팀원 단가·발자취'), findsOneWidget);
      expect(find.text('팀장 전용'), findsOneWidget);
      expect(find.byKey(const Key('team-wage-edit-m1')), findsOneWidget);
      // 달력은 탭과 상관없이 맨 위에 그대로 있다.
      expect(find.text('팀장 월 달력'), findsOneWidget);

      // 공고·초대 탭 — 팀 공고 · 초대 · 나가기/해산
      await openTeamTab(tester, 'jobs');
      expect(find.text('팀 공고'), findsOneWidget);
      expect(find.byKey(const Key('team-invite-button')), findsOneWidget);
      expect(find.text('팀장 탈퇴 · 해산'), findsWidgets);
    });

    testWidgets('팀원별 목록 짧게 누르면 토글, 길게 누르면 색상 변경', (tester) async {
      final container = await pumpWorkerTeam(tester);
      await tapAt(tester, find.byKey(const Key('team-calendar-tab-worked')));

      final row = find.byKey(const Key('team-member-row-m1'));
      await tapAt(tester, row);
      expect(
        find.descendant(of: row, matching: find.text('숨김')),
        findsOneWidget,
      );

      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.longPress(row);
      await tester.pumpAndSettle();
      expect(find.text('김성호 달력 색상'), findsOneWidget);
      await tester.tap(find.byKey(const Key('team-color-option-5')));
      await tester.pumpAndSettle();
      expect(
        container
            .read(teamSettlementProvider)
            .firstWhere((m) => m.id == 'm1')
            .memberColorIndex,
        5,
      );
      expect(
        container.read(teamActivityProvider).first.summary,
        contains('달력 색상 변경'),
      );
    });

    testWidgets('정산 확인을 누르면 3일 뒤 자동 확인 완료 표시가 뜬다', (tester) async {
      final container = await pumpWorkerTeam(tester);

      await tapAt(tester, find.text('전체 정산 확인'));
      expect(
        container.read(teamSettlementProvider).first.leaderConfirmedAt,
        isNotNull,
      );
      expect(find.textContaining('3일 뒤 자동 확인 완료'), findsWidgets);
    });

    testWidgets('펑크 교체 — 용병으로 교체하면 기록과 업체 알림이 남는다', (tester) async {
      final container = await pumpWorkerTeam(tester);

      final replaceButtons = find.text('교체');
      expect(replaceButtons, findsWidgets);
      await tapAt(tester, replaceButtons.first);
      expect(find.textContaining('팀원 교체 ·'), findsOneWidget);
      await tapAt(tester, find.byKey(const Key('team-replace-mercenary')));

      expect(container.read(teamCalendarProvider).replacements, hasLength(1));
      expect(
        container.read(teamCalendarProvider).replacements.first.toLabel,
        '용병(일반 구인)',
      );
      expect(
        find.textContaining('용병(일반 구인) 교체 · 등급 구성이 달라 업체에 알렸습니다'),
        findsOneWidget,
      );
      expect(find.text('펑크 교체 기록'), findsOneWidget);
    });

    testWidgets('팀 공고 지원 → 체결된 공고 달력에 팀원 배치 → 업체 카드 노출 범위', (tester) async {
      final container = await pumpWorkerTeam(tester);
      await openTeamTab(tester, 'jobs');

      await tapAt(tester, find.byKey(const Key('team-job-apply-team-job-1')));
      // 지원 전 확인 — 현장·기간·1인당 일당·총액을 보여 주고 한 번 더 받습니다 (검수 1).
      expect(find.byKey(const Key('team-apply-confirm-terms')), findsOneWidget);
      await tapAt(tester, find.byKey(const Key('team-apply-confirm-submit')));
      expect(
        container
            .read(teamJobsProvider)
            .firstWhere((j) => j.id == 'team-job-1')
            .stage,
        TeamJobStage.applied,
      );
      expect(find.textContaining('팀원 수는 업체에 보이지 않습니다'), findsWidgets);
      // 지원 스낵바가 내려간 뒤로 시간을 넘긴다 (다음 스낵바가 바로 보이게)
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // 체결된 공고(team-job-2)는 배치 전 — 업체에는 팀(팀장·인원수)만 보인다.
      final employerCard = find.byKey(const Key('team-employer-card'));
      expect(
        find.descendant(
          of: employerCard,
          matching: find.textContaining('영통 상가 목공 · 팀(팀장 봉담 목수 · 3명) · 배치 전'),
        ),
        findsOneWidget,
      );

      await tapAt(tester, find.byKey(const Key('team-job-place-team-job-2')));
      // 토글 배치 화면 — 공사 기간 날짜 막대 아래 팀원 1탭=투입, 재탭=제거 (스펙 3.3, v1.10.0)
      expect(find.text('팀원 배치'), findsWidgets);
      expect(find.byKey(const Key('team-dispatch-site')), findsOneWidget);
      expect(find.textContaining('영통 상가 목공'), findsWidgets);
      expect(find.byKey(const Key('team-dispatch-period-bar')), findsOneWidget);
      expect(find.textContaining('계약 등급 구성'), findsWidgets);
      expect(find.byKey(const Key('team-dispatch-save-draft')), findsOneWidget);
      expect(find.byKey(const Key('team-dispatch-confirm')), findsOneWidget);
      expect(find.byKey(const Key('team-dispatch-post-job')), findsOneWidget);

      // 김성호(m1)를 한 번 누르면 투입 — 같은 날 다른 현장(봉담 다가구주택 목공)과
      // 겹쳐도 막지 않고 하단에 인지만 시켜 줍니다 (비차단 원칙).
      await tapAt(tester, find.byKey(const Key('team-dispatch-member-m1')));
      expect(find.textContaining('불가/겹침'), findsWidgets);
      expect(find.textContaining('겹침'), findsWidgets);
      // 다시 누르면 제거 — 투입 표시가 사라집니다
      await tapAt(tester, find.byKey(const Key('team-dispatch-member-m1')));
      expect(
        find.descendant(
          of: find.byKey(const Key('team-dispatch-member-m1')),
          matching: find.text('누르면 투입'),
        ),
        findsOneWidget,
      );
      // 다시 투입하고 확정 알림
      await tapAt(tester, find.byKey(const Key('team-dispatch-member-m1')));
      await tapAt(tester, find.byKey(const Key('team-dispatch-confirm')));

      expect(find.textContaining('팀원 배치를 저장했습니다'), findsOneWidget);
      expect(
        container
            .read(teamJobsProvider)
            .firstWhere((j) => j.id == 'team-job-2')
            .stage,
        TeamJobStage.placed,
      );
      // 확정 알림으로 팀원 달력·팀 정산에 깔림 (임시 저장은 알림 없음)
      final confirmedRows = container
          .read(teamCalendarProvider)
          .assignments
          .where((a) => a.jobId == 'team-job-2' && a.memberId == 'm1');
      expect(confirmedRows, isNotEmpty);
      expect(confirmedRows.every((a) => !a.isDraft), isTrue);
      expect(
        container
            .read(teamCalendarProvider)
            .contracts
            .firstWhere((c) => c.id == 'team-job-2')
            .placementConfirmed,
        isTrue,
      );

      // 배치 확정 후 업체 카드 — **팀장 + 등급별 인원수만**, 이름·연락처·내부 일당은 없다.
      // (스펙 3.3, 2026-12-18 개정: 팀원 이름 비공개)
      final card = find.byKey(const Key('team-employer-card'));
      expect(
        find.descendant(of: card, matching: find.textContaining('기공 1명')),
        findsWidgets,
      );
      expect(
        find.descendant(of: card, matching: find.textContaining('김성호')),
        findsNothing,
      );
      expect(
        find.descendant(of: card, matching: find.textContaining('010-')),
        findsNothing,
      );
      final moneyPattern = RegExp(r'\d[\d,]*원');
      expect(
        find.descendant(
          of: card,
          matching: find.byWidgetPredicate(
            (w) =>
                w is Text && w.data != null && moneyPattern.hasMatch(w.data!),
          ),
        ),
        findsNothing,
      );
    });

    testWidgets('팀원 단가 수정 — 다이얼로그에서 바꾸면 단가·기록·알림이 갱신된다', (tester) async {
      final container = await pumpWorkerTeam(tester);
      await openTeamTab(tester, 'members');

      await tapAt(tester, find.byKey(const Key('team-wage-edit-m1')));
      expect(find.text('김성호 님 내부 일당'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('team-wage-field')),
        '300000',
      );
      await tapAt(tester, find.byKey(const Key('team-wage-save')));

      expect(
        container
            .read(teamSettlementProvider)
            .firstWhere((m) => m.id == 'm1')
            .dailyWage,
        300000,
      );
      expect(
        container.read(teamActivityProvider).first.summary,
        contains('내부 일당'),
      );
      expect(
        container.read(notificationCenterProvider).items.first.title,
        contains('일당이 수정되었습니다'),
      );
    });

    testWidgets('진행 중인 팀 계약이 있으면 팀장 탈퇴·해산이 막히고 안내한다', (tester) async {
      await pumpWorkerTeam(tester);
      await openTeamTab(tester, 'jobs');

      expect(find.byKey(const Key('team-leave-blockers')), findsOneWidget);
      // 목업: 진행 중 팀 계약 2건(봉담 다가구주택 · 영통 상가)
      expect(find.textContaining('진행 중인 팀 계약 2건'), findsOneWidget);
      await tapAt(tester, find.byKey(const Key('team-leave-button')));
      expect(find.text('진행 중인 팀 계약이 있어요'), findsOneWidget);
      expect(find.textContaining('계약이 종료된 뒤에 위임하거나 해산할 수 있습니다'), findsWidgets);
      await tapAt(tester, find.byKey(const Key('team-leave-blocked-ok')));
      expect(find.text('진행 중인 팀 계약이 있어요'), findsNothing);
    });

    testWidgets('진행 중 계약이 없으면 팀장 위임·해산을 고르고, 해산 뒤 팀을 다시 만든다', (tester) async {
      final container = await pumpWorkerTeam(
        tester,
        overrides: [
          teamCalendarProvider.overrideWith(
            (ref) => TeamCalendarNotifier(
              initial: const TeamCalendarState(
                contracts: [],
                assignments: [],
                replacements: [],
              ),
            ),
          ),
        ],
      );

      expect(find.byKey(const Key('team-leave-blockers')), findsNothing);
      await openTeamTab(tester, 'jobs');
      await tapAt(tester, find.byKey(const Key('team-leave-button')));
      expect(find.byKey(const Key('team-leave-delegate')), findsOneWidget);
      await tapAt(tester, find.byKey(const Key('team-leave-disband')));

      expect(find.text('팀을 해산할까요?'), findsOneWidget);
      await tapAt(tester, find.byKey(const Key('team-disband-confirm')));
      expect(container.read(teamInfoProvider).disbanded, isTrue);
      expect(find.text('팀이 해산되었습니다'), findsOneWidget);

      // 스낵바가 사라진 뒤 [팀 만들기]를 누른다 (스낵바가 버튼을 잠시 덮습니다).
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tapAt(tester, find.byKey(const Key('team-create-button')));
      await tester.enterText(
        find.byKey(const Key('team-name-field')),
        '광교 목수팀',
      );
      await tapAt(tester, find.byKey(const Key('team-create-save')));
      expect(container.read(teamInfoProvider).name, '광교 목수팀');
      expect(container.read(teamInfoProvider).disbanded, isFalse);
    });

    testWidgets('진행 중 계약이 없을 때 팀장 위임을 고르면 새 팀장이 된다', (tester) async {
      final container = await pumpWorkerTeam(
        tester,
        overrides: [
          teamCalendarProvider.overrideWith(
            (ref) => TeamCalendarNotifier(
              initial: const TeamCalendarState(
                contracts: [],
                assignments: [],
                replacements: [],
              ),
            ),
          ),
        ],
      );

      await openTeamTab(tester, 'jobs');
      await tapAt(tester, find.byKey(const Key('team-leave-button')));
      await tapAt(tester, find.byKey(const Key('team-leave-delegate')));
      expect(find.text('새 팀장 고르기'), findsOneWidget);
      await tapAt(tester, find.byKey(const Key('team-delegate-m2')));
      expect(container.read(teamInfoProvider).currentLeader, '박정수');
      expect(find.textContaining('팀장을 박정수 님에게 위임했습니다'), findsOneWidget);
    });
  });
}
