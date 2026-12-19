import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/common/job_board/presentation/job_board_page.dart';
import 'package:order_king/features/worker/jobs/application/worker_job_board_provider.dart';
import 'package:order_king/features/worker/jobs/presentation/job_seeking_history_page.dart';
import 'package:order_king/features/worker/team/application/team_role_provider.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';
import 'package:order_king/features/worker/team/presentation/widgets/team_month_calendar_section.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-19 확정 회귀 테스트 — **구인구직 분리 + 팀 자동 분기**:
/// 1. 일감 게시판의 `내 일감 현황` 버튼 제거 (업체 `내 구인 현황`은 유지)
/// 2. `개인` 탭 `구인구직` → 개인으로 지원·체결·입금대기·완료한 건만 (개인 구인구직)
/// 3. `팀` 탭 `구인구직` → 우리 팀으로 지원·체결한 건 + 팀 계약 현황만 (팀 구인구직)
/// 4. 팀 탭 자동 분기 — 팀장 / 팀원 / 팀 미소속 (팀장·팀원 수동 전환 토글 없음)
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    Size size = const Size(420, 1400),
    AppMode? mode,
  }) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    if (mode != null) container.read(modeProvider.notifier).setMode(mode);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const OrderKingApp(),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Finder navLabel(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  // ─────────────────────────────────────────────────────────────────
  // 0. 단위 — 역할 판정 · 범위 분리 · 팀 구인구직 보드
  // ─────────────────────────────────────────────────────────────────
  group('0. 팀 역할 판정 · 구인구직 범위 분리', () {
    test('user_id == team_leader_id → 팀장, 다르면 팀원, 비면 팀 미소속', () {
      expect(
        resolveWorkerTeamRole(userId: '봉담 목수', teamLeaderId: '봉담 목수'),
        WorkerTeamRole.leader,
      );
      expect(
        resolveWorkerTeamRole(userId: '봉담 목수', teamLeaderId: '한빛소장'),
        WorkerTeamRole.member,
      );
      expect(
        resolveWorkerTeamRole(userId: '봉담 목수', teamLeaderId: null),
        WorkerTeamRole.none,
      );
      expect(
        resolveWorkerTeamRole(userId: '봉담 목수', teamLeaderId: ''),
        WorkerTeamRole.none,
      );
    });

    test('개인 구인구직은 개인 건만, 팀 구인구직은 팀 공고 지원·팀 계약만', () {
      final now = DateTime.now();
      final teamApplication = JobApplication(
        id: 'app-team-1',
        jobId: 'team-job-2',
        workerName: '봉담 목수',
        trade: '목공',
        techTier: '기공',
        phone: '010-0000-0000',
        appliedAt: now,
        status: ApplicationStatus.applied,
      );
      final teamContract = ContractMock(
        id: 'contract-team-1',
        jobId: 'team-job-2',
        siteId: 'site-t1',
        workerName: '봉담 목수',
        workerPhone: '010-0000-0000',
        trade: '목공',
        startDate: now,
        endDate: now.add(const Duration(days: 2)),
        dailyWage: 280000,
        contractType: ContractType.team,
        teamLeaderName: '봉담 목수',
      );

      final personal = buildWorkerJobBoard(
        applications: [...Mocks.applications, teamApplication],
        contracts: [...Mocks.contracts, teamContract],
        jobs: Mocks.jobPostings,
        today: now,
      );
      // 개인 — 팀 공고 지원·팀 계약은 섞이지 않는다.
      expect(personal.rows.any((r) => r.id == 'app-team-1'), isFalse);
      expect(
        personal.rows.any((r) => r.contractId == 'contract-team-1'),
        isFalse,
      );
      // 개인으로 지원·체결한 건은 그대로 있다.
      expect(personal.rows.any((r) => r.jobId == 'job-5'), isFalse);
      expect(personal.rows.any((r) => r.contractId == 'contract-w1'), isTrue);

      final team = buildWorkerJobBoard(
        applications: [...Mocks.applications, teamApplication],
        contracts: [...Mocks.contracts, teamContract],
        jobs: Mocks.jobPostings,
        today: now,
        scope: JobSeekingScope.team,
      );
      // 팀 — 팀으로 구하는 공고(recruitAsTeam)에서 생긴 건만.
      expect(team.rows.map((r) => r.id), contains('app-team-1'));
      expect(team.rows.map((r) => r.contractId), contains('contract-team-1'));
      expect(team.rows.any((r) => r.contractId == 'contract-w1'), isFalse);
    });

    test('팀 구인구직 보드 — 팀 공고 지원·팀 계약을 4단계로 묶는다', () {
      final now = DateTime.now();
      final jobs = TeamJobsNotifier(clock: () => now);
      final calendar = TeamCalendarNotifier(clock: () => now);

      WorkerJobBoard board() => buildWorkerTeamJobBoard(
        applications: const [],
        contracts: const [],
        jobs: const [],
        teamJobs: jobs.state,
        teamContracts: calendar.state.contracts,
        teamMembers: Mocks.teamMembers,
        today: now,
      );

      final first = board();
      // 진행 중 팀 계약(봉담 다가구주택) → 체결확정
      final ongoing = first.rows.firstWhere(
        (r) => r.id.contains('team-contract-1'),
      );
      expect(ongoing.stage, WorkerJobStage.hired);
      expect(ongoing.isTeam, isTrue);
      expect(ongoing.teamLabel, '체결확정');
      // 기간이 끝난 팀 계약(동탄 빌라) → 팀 정산 확인 전이라 입금대기
      final ended = first.rows.firstWhere(
        (r) => r.id.contains('team-contract-2'),
      );
      expect(ended.stage, WorkerJobStage.paymentDue);
      expect(ended.teamLabel, '입금대기');
      expect(ended.teamNote, contains('팀 정산 확인'));
      // 체결됐지만 배치 전인 팀 계약(영통 상가) → 체결확정 · 배치 전 (계약 줄 하나만)
      final pending = first.rows.where((r) => r.jobId == 'team-job-2').toList();
      expect(pending, hasLength(1));
      expect(pending.first.teamLabel, '체결확정 · 배치 전');
      expect(pending.first.teamNote, contains('달력 배치 전'));
      // 아직 지원하지 않은 팀 공고(광교 신축 빌라)는 목록에 없다.
      expect(first.rows.any((r) => r.jobId == 'team-job-1'), isFalse);

      // 팀 공고에 지원하면 지원·제안 단계에 올라온다.
      expect(jobs.apply('team-job-1'), isTrue);
      final second = board();
      final applied = second.rows.firstWhere((r) => r.jobId == 'team-job-1');
      expect(applied.stage, WorkerJobStage.applied);
      expect(applied.teamLabel, '지원함 · 체결 대기');

      // 팀원 확인까지 끝나면 기간이 끝난 팀 계약은 완료로 옮겨진다.
      final settled = [
        for (final m in Mocks.teamMembers)
          if (m.membership.isMember)
            m.copyWith(stage: PayStage.memberOk)
          else
            m,
      ];
      final done = buildWorkerTeamJobBoard(
        applications: const [],
        contracts: const [],
        jobs: const [],
        teamJobs: jobs.state,
        teamContracts: calendar.state.contracts,
        teamMembers: settled,
        today: now,
      );
      final finished = done.rows.firstWhere(
        (r) => r.id.contains('team-contract-2'),
      );
      expect(finished.stage, WorkerJobStage.done);
      expect(finished.teamLabel, '완료');
    });

    test('팀원 화면에서는 단가·총액을 가린다 (공유 비대칭)', () {
      final now = DateTime.now();
      final board = buildWorkerTeamJobBoard(
        applications: const [],
        contracts: const [],
        jobs: const [],
        teamJobs: TeamJobsNotifier(clock: () => now).state,
        teamContracts: TeamCalendarNotifier(clock: () => now).state.contracts,
        teamMembers: Mocks.teamMembers,
        today: now,
        hideAmounts: true,
      );
      expect(board.rows, isNotEmpty);
      for (final row in board.rows) {
        expect(row.hideMoney, isTrue, reason: row.siteName);
        expect(row.dailyWage, 0, reason: row.siteName);
      }
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 1. 일감 게시판 — 워커 현황 버튼 제거, 업체 버튼 유지
  // ─────────────────────────────────────────────────────────────────
  group('1. 일감 게시판 버튼', () {
    testWidgets('워커 일감 게시판에는 현황 버튼이 없고, 업체 구인 게시판에는 내 구인 현황이 남는다', (
      tester,
    ) async {
      final container = await pumpApp(tester, mode: AppMode.worker);
      expect(find.byType(JobBoardPage), findsWidgets);
      expect(find.byKey(const Key('job-board-my-status')), findsNothing);
      expect(find.text('내 일감 현황'), findsNothing);

      // 업체 모드로 바꾸면 구인 게시판의 `내 구인 현황` 버튼은 그대로 있다.
      container.read(modeProvider.notifier).setMode(AppMode.order);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('job-board-employer-status')),
        findsOneWidget,
      );
      expect(find.text('내 구인 현황'), findsOneWidget);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 2. 개인 구인구직 — 개인 건만
  // ─────────────────────────────────────────────────────────────────
  group('2. 개인 탭 구인구직', () {
    testWidgets('개인 제목 줄의 구인구직 버튼 → 개인 구인구직 화면, 개인 건만 보인다', (tester) async {
      await pumpApp(tester, mode: AppMode.worker);
      await tester.tap(navLabel('개인'));
      await tester.pumpAndSettle();

      final button = find.byKey(const Key('personal-jobseeking-button'));
      expect(button, findsOneWidget);
      expect(
        find.descendant(of: button, matching: find.text('구인·구직 현황')),
        findsOneWidget,
      );
      // 제목 줄 오른쪽 — `개인` 제목보다 오른쪽에 있다.
      expect(
        tester.getRect(button).left,
        greaterThan(tester.getRect(find.text('개인').first).right),
      );

      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(JobSeekingHistoryPage), findsOneWidget);
      expect(find.text('구인·구직 현황'), findsWidgets);

      // 입금대기 — 개인 계약(영통종합인테리어)만.
      await tester.tap(find.byKey(const ValueKey('worker-stage-paymentDue')));
      await tester.pumpAndSettle();
      expect(find.textContaining('영통종합인테리어'), findsWidgets);
      // 완료 — 개인 계약(대성인테리어)만.
      await tester.tap(find.byKey(const ValueKey('worker-stage-done')));
      await tester.pumpAndSettle();
      expect(find.textContaining('대성인테리어'), findsWidgets);

      // 팀 계약·팀 공고(봉담 다가구주택·동탄 빌라·영통 상가)는 어느 단계에도 없다.
      for (final stage in WorkerJobStage.values) {
        await tester.tap(find.byKey(ValueKey('worker-stage-${stage.name}')));
        await tester.pumpAndSettle();
        expect(find.textContaining('봉담 다가구주택 목공'), findsNothing);
        expect(find.textContaining('동탄 빌라 목공'), findsNothing);
        expect(find.textContaining('영통 상가 목공'), findsNothing);
      }
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 3. 팀 구인구직 — 우리 팀 건만 + 팀 관련 현황
  // ─────────────────────────────────────────────────────────────────
  group('3. 팀 탭 구인구직', () {
    testWidgets('팀 제목 줄의 구인구직 버튼 → 팀 구인구직 화면, 팀 공고·팀 계약만 보인다', (tester) async {
      await pumpApp(tester, mode: AppMode.worker);
      await tester.tap(navLabel('팀'));
      await tester.pumpAndSettle();

      // 팀장/팀원 수동 전환 토글은 없다.
      expect(find.byKey(const Key('team-view-mode-bar')), findsNothing);
      expect(find.byKey(const Key('team-view-leader')), findsNothing);
      expect(find.byKey(const Key('team-view-member')), findsNothing);

      final button = find.byKey(const Key('team-status-button'));
      expect(button, findsOneWidget);
      expect(
        find.descendant(of: button, matching: find.text('구인·구직 현황')),
        findsOneWidget,
      );
      expect(find.text('팀 현황'), findsNothing);

      await tapAt(tester, button);

      expect(find.byType(JobSeekingHistoryPage), findsOneWidget);
      expect(find.text('팀 구인·구직 현황'), findsWidgets);
      // 팀 관련 현황 한 줄 — 우리 팀 이름·팀원 수·팀 계약·팀 공고.
      expect(find.byKey(const Key('team-jobseek-summary')), findsOneWidget);
      expect(find.textContaining('봉담 목수팀 · 팀장'), findsOneWidget);
      expect(find.textContaining('팀 계약 3건'), findsOneWidget);

      // 지원·제안 — 아직 지원한 팀 공고가 없다.
      expect(find.textContaining('아직 팀으로 지원한 공고가 없습니다'), findsOneWidget);

      // 체결확정 — 진행 중 팀 계약 2건(봉담 다가구주택 목공 · 영통 상가 목공).
      await tester.tap(find.byKey(const ValueKey('worker-stage-hired')));
      await tester.pumpAndSettle();
      expect(find.textContaining('봉담 다가구주택 목공'), findsWidgets);
      expect(find.textContaining('영통 상가 목공'), findsWidgets);
      expect(find.textContaining('팀 계약'), findsWidgets);
      // 개인 건(대성인테리어)은 없다.
      expect(find.textContaining('대성인테리어'), findsNothing);

      // 입금대기 — 기간이 끝난 팀 계약(동탄 빌라 목공) · 팀 정산 확인 전.
      await tester.tap(find.byKey(const ValueKey('worker-stage-paymentDue')));
      await tester.pumpAndSettle();
      expect(find.textContaining('동탄 빌라 목공'), findsWidgets);
      expect(find.textContaining('팀 정산 확인'), findsWidgets);

      // 완료 — 아직 없다.
      await tester.tap(find.byKey(const ValueKey('worker-stage-done')));
      await tester.pumpAndSettle();
      expect(find.textContaining('끝난 팀 계약이 아직 없습니다'), findsOneWidget);

      // 팀 공고에 지원하면 지원·제안 단계에 올라온다.
      await tester.tap(find.byTooltip('뒤로'));
      await tester.pumpAndSettle();
      await tapAt(tester, find.byKey(const Key('team-tab-jobs')));
      await tapAt(tester, find.byKey(const Key('team-job-apply-team-job-1')));
      await tester.pumpAndSettle();
      await tapAt(tester, find.byKey(const Key('team-apply-confirm-submit')));
      await tapAt(tester, find.byKey(const Key('team-status-button')));
      expect(find.textContaining('광교 신축 빌라 목공'), findsWidgets);
      expect(find.textContaining('지원함 · 체결 대기'), findsWidgets);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 4. 팀 탭 자동 분기 — 팀장 / 팀원 / 미소속
  // ─────────────────────────────────────────────────────────────────
  group('4. 팀 탭 자동 분기', () {
    testWidgets('팀장(기본) — 팀장 화면이 바로 보인다', (tester) async {
      final container = await pumpApp(tester, mode: AppMode.worker);
      expect(container.read(workerTeamRoleProvider), WorkerTeamRole.leader);

      await tester.tap(navLabel('팀'));
      await tester.pumpAndSettle();
      expect(find.byType(TeamMonthCalendarSection), findsOneWidget);
      expect(find.byKey(const Key('team-sub-tabs')), findsOneWidget);
      expect(find.byKey(const Key('team-member-view-banner')), findsNothing);
      expect(find.text('확인 진행'), findsOneWidget);
      expect(find.byKey(const Key('team-invite-button')), findsNothing);
    });

    testWidgets('팀원 — 팀원 화면(공유 일정·내 정산만)이 바로 보이고, 팀 구인구직은 단가·총액을 가린다', (
      tester,
    ) async {
      final container = await pumpApp(tester, mode: AppMode.worker);
      container.read(cachedTeamLeaderIdProvider.notifier).becomeMember('한빛소장');
      await tester.pumpAndSettle();
      expect(container.read(workerTeamRoleProvider), WorkerTeamRole.member);

      await tester.tap(navLabel('팀'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('team-member-view-banner')), findsOneWidget);
      expect(find.byType(TeamMonthCalendarSection), findsOneWidget);
      // 정산 탭 — 내 정산만 (전체 확인 버튼·팀원 단가 없음)
      expect(
        find.byKey(const Key('team-member-self-settlement')),
        findsOneWidget,
      );
      expect(find.text('전체 정산 확인'), findsNothing);

      // 공고·초대 — 팀 공고는 보기 전용, 지원·초대 버튼 없음 + 팀 나가기.
      await tapAt(tester, find.byKey(const Key('team-tab-jobs')));
      expect(find.byKey(const Key('team-job-apply-team-job-1')), findsNothing);
      expect(find.byKey(const Key('team-invite-button')), findsNothing);
      expect(find.byKey(const Key('team-member-leave-button')), findsOneWidget);

      // 팀 구인구직 — 팀 계약이 보이고 단가·총액은 가려진다.
      await tapAt(tester, find.byKey(const Key('team-status-button')));
      expect(find.text('팀 구인·구직 현황'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('worker-stage-hired')));
      await tester.pumpAndSettle();
      expect(find.textContaining('봉담 다가구주택 목공'), findsWidgets);
      expect(find.textContaining('단가·총액 비공개'), findsWidgets);
      expect(find.textContaining('260,000원'), findsNothing);
      expect(find.textContaining('280,000원'), findsNothing);
    });

    testWidgets('팀 미소속 — 팀 만들기/받은 초대 설정 화면이 바로 보이고, 초대를 수락하면 팀원 화면으로 바뀐다', (
      tester,
    ) async {
      final container = await pumpApp(tester, mode: AppMode.worker);
      container
          .read(cachedTeamLeaderIdProvider.notifier)
          .mockSet(WorkerTeamRole.none);
      await tester.pumpAndSettle();
      expect(container.read(workerTeamRoleProvider), WorkerTeamRole.none);

      await tester.tap(navLabel('팀'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('team-setup-card')), findsOneWidget);
      expect(find.text('아직 팀에 속해 있지 않습니다'), findsOneWidget);
      expect(find.byKey(const Key('team-create-button')), findsOneWidget);
      expect(find.byKey(const Key('team-sub-tabs')), findsNothing);
      expect(find.byType(TeamMonthCalendarSection), findsNothing);
      expect(find.byKey(const Key('team-member-view-banner')), findsNothing);

      // 받은 초대가 보인다.
      final accept = find.byKey(const ValueKey('invite-accept-invite-1'));
      expect(accept, findsOneWidget);

      await tapAt(tester, accept);

      expect(container.read(workerTeamRoleProvider), WorkerTeamRole.member);
      expect(find.byKey(const Key('team-member-view-banner')), findsOneWidget);
      expect(find.byKey(const Key('team-sub-tabs')), findsOneWidget);
    });

    testWidgets('팀 미소속 — 팀 만들기로 팀 이름을 정하면 팀장 화면이 바로 열린다', (tester) async {
      final container = await pumpApp(tester, mode: AppMode.worker);
      container
          .read(cachedTeamLeaderIdProvider.notifier)
          .mockSet(WorkerTeamRole.none);
      await tester.pumpAndSettle();

      await tester.tap(navLabel('팀'));
      await tester.pumpAndSettle();
      await tapAt(tester, find.byKey(const Key('team-create-button')));
      await tester.enterText(
        find.byKey(const Key('team-name-field')),
        '광교 목수팀',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('team-create-save')));
      await tester.pumpAndSettle();

      expect(container.read(workerTeamRoleProvider), WorkerTeamRole.leader);
      expect(container.read(teamInfoProvider).name, '광교 목수팀');
      expect(find.byKey(const Key('team-sub-tabs')), findsOneWidget);
      expect(find.byType(TeamMonthCalendarSection), findsOneWidget);
    });

    testWidgets('팀원 화면에서 팀 나가기 → 팀 미소속 설정 화면으로 돌아간다', (tester) async {
      final container = await pumpApp(tester, mode: AppMode.worker);
      container.read(cachedTeamLeaderIdProvider.notifier).becomeMember('한빛소장');
      await tester.pumpAndSettle();
      await tester.tap(navLabel('팀'));
      await tester.pumpAndSettle();
      await tapAt(tester, find.byKey(const Key('team-tab-jobs')));

      await tapAt(tester, find.byKey(const Key('team-member-leave-button')));
      expect(find.text('팀을 나갈까요?'), findsOneWidget);
      await tester.tap(find.text('나가기'));
      await tester.pumpAndSettle();

      expect(container.read(workerTeamRoleProvider), WorkerTeamRole.none);
      expect(find.byKey(const Key('team-setup-card')), findsOneWidget);
      expect(find.byKey(const Key('team-create-button')), findsOneWidget);
    });

    testWidgets('My 맨 아래 "내 팀 상태 바꿔 보기" — 팀 탭 자체에는 수동 토글 없이 세 상태를 확인한다', (
      tester,
    ) async {
      final container = await pumpApp(tester, mode: AppMode.worker);
      await tester.tap(navLabel('My'));
      await tester.pumpAndSettle();

      final card = find.byKey(const Key('my-browse-settings'));
      await tester.scrollUntilVisible(
        card,
        300,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('my-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      // 기본 화면에는 `검수용` 같은 내부 용어가 보이지 않고, `둘러보기 설정`(접힘) 안에만 있습니다.
      expect(find.text('둘러보기 설정'), findsOneWidget);
      expect(find.textContaining('검수용'), findsNothing);

      // 접혀 있다가 펼치면 `팀 역할 바꿔 보기(둘러보기)`와 팀장·팀원·미소속 칩.
      await tester.tap(find.text('둘러보기 설정'));
      await tester.pumpAndSettle();
      expect(find.text('팀 역할 바꿔 보기(둘러보기)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('my-team-role-member')));
      await tester.pumpAndSettle();
      expect(container.read(workerTeamRoleProvider), WorkerTeamRole.member);
      await tester.tap(find.byKey(const Key('my-team-role-none')));
      await tester.pumpAndSettle();
      expect(container.read(workerTeamRoleProvider), WorkerTeamRole.none);
      await tester.tap(find.byKey(const Key('my-team-role-leader')));
      await tester.pumpAndSettle();
      expect(container.read(workerTeamRoleProvider), WorkerTeamRole.leader);

      // 팀 탭에는 수동 전환 토글이 없고, 상태에 맞는 화면만 보인다.
      await tester.tap(navLabel('팀'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('team-view-mode-bar')), findsNothing);
      expect(find.byKey(const Key('team-sub-tabs')), findsOneWidget);
    });
  });
}
