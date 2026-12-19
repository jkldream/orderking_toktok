import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/router/app_router.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/applications/presentation/contract_document_page.dart';
import 'package:order_king/features/common/contacts/application/directory_providers.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/contacts/presentation/employer_contacts_page.dart';
import 'package:order_king/features/employer/job_manage/presentation/applicant_management_page.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/job_registration_page.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';
import 'package:order_king/features/worker/team/application/team_role_provider.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// **v1.9.0 + v1.10.0 누적 스펙** 회귀 테스트 (2026-12-18).
///
/// 1. 첫 화면은 공개 구인공고 게시판 · 무료 유입 안내 · 최신순/시작일순
/// 2. 구인공고 추가는 무조건 공개 · 새 현장이면 월 스케줄 장부에 현장·공종 자동 등록
/// 3. 인맥 장부 팀/개인 분리 필터 · 한글 등급 표기만
/// 4. 인맥 다이렉트 새 비공개 공고 → 월 스케줄 자동 등록
/// 5. 희망 구성 / 제안 등급 구성 + 메모 → 업체 수락 → 계약 확정 구성
/// 6. 계약 방식·최종 확정 문서 한 장 — 선택·양쪽 확인·잠금
/// 7. 팀장 달력 세 탭 · 토글 배치 · 임시 저장/확정 알림 · 용병 · 인지 비차단
/// 8. 팀원 화면 공유 비대칭 — 오더 일정은 보이고 단가·총액은 가림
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

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    ProviderContainer? container,
    Size size = const Size(900, 1500),
  }) async {
    final scope = container ?? ProviderContainer();
    if (container == null) addTearDown(scope.dispose);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(container: scope, child: const OrderKingApp()),
    );
    await tester.pumpAndSettle();
    return scope;
  }

  Finder navLabel(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  // ─────────────────────────────────────────────────────────────────
  // 1. 첫 화면 · 게시판
  // ─────────────────────────────────────────────────────────────────
  group('1. 첫 화면 & 게시판 (0.1·0.4·1.1)', () {
    testWidgets('앱을 열면 업체 모드 구인 게시판이 먼저 보이고 무료 안내가 있다', (tester) async {
      final container = await pumpApp(tester);

      // 첫 화면 = 구인구직 게시판 (업체 탭 1 구인)
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      expect(find.byKey(const Key('job-board-free-line')), findsOneWidget);
      expect(find.textContaining('회원가입 무료'), findsWidgets);
      expect(find.textContaining('구인공고'), findsWidgets);
      expect(find.text('구인공고 추가'), findsOneWidget);

      // 기본 정렬 최신순 · 시작일순 전환 가능 (스펙 2.2)
      expect(container.read(jobSortOrderProvider), JobSortOrder.latest);
      await tester.tap(find.text('시작일순'));
      await tester.pumpAndSettle();
      expect(container.read(jobSortOrderProvider), JobSortOrder.startDate);
      final sorted = container.read(filteredJobsProvider);
      for (var i = 1; i < sorted.length; i++) {
        expect(
          sorted[i - 1].workStartDate.isAfter(sorted[i].workStartDate),
          isFalse,
          reason: '시작일순은 근무 시작일이 가까운 순',
        );
      }
    });

    testWidgets('기술자 모드 첫 화면(일감)에도 무료·무장벽 안내가 보인다', (tester) async {
      final container = await pumpApp(tester);
      container.read(modeProvider.notifier).setMode(AppMode.worker);
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );
      expect(find.byKey(const Key('job-board-free-line')), findsOneWidget);
      expect(find.textContaining('지원 무료'), findsWidgets);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 2. 구인공고 추가는 무조건 공개 + 월 스케줄 장부 자동 등록
  // ─────────────────────────────────────────────────────────────────
  group('2. 구인공고 입구 (0.4·1.1·2.2)', () {
    testWidgets('구인공고 추가는 무조건 공개 — 등록 화면에 공개/비공개 선택이 없고 새 현장이 스케줄에 올라간다', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const _JobRegistrationHost(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('등록 열기'));
      await tester.pumpAndSettle();

      // 공개/비공개 선택 칸이 없습니다 (비공개는 인맥 다이렉트 경로만).
      expect(find.text('비공개'), findsNothing);
      expect(find.text('공개'), findsNothing);

      await tester.enterText(find.byType(TextField).first, '자동등록 확인 현장');
      await tester.tap(find.byType(DropdownButtonFormField<String>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('목공').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('우편번호 찾기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('서울 강남'));
      await tester.pumpAndSettle();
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

      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).last),
      );
      final job = container.read(jobBoardJobsProvider).first;
      expect(job.siteName, '자동등록 확인 현장');
      // 게시판 입구 — 무조건 공개
      expect(job.isPrivate, isFalse);
      expect(job.entryPath, JobEntryPath.board);
      // 월 스케줄 장부에 같은 현장·공종이 자동 등록됩니다 (스펙 0.4)
      final site = container
          .read(employerSitesProvider)
          .sites
          .firstWhere((s) => s.siteName == '자동등록 확인 현장');
      expect(site.processes.any((p) => p.name == '목공'), isTrue);
      expect(job.siteId, site.id);
    });

    testWidgets('인맥 다이렉트 새 비공개 공고 → 월 스케줄에 현장·공종 자동 등록 + 입구 NETWORK', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.binding.setSurfaceSize(const Size(1100, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(body: EmployerContactsPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final aceContact = Mocks.directory.firstWhere(
        (c) =>
            c.grade == DirectoryGrade.ace && c.kind == DirectoryKind.personal,
      );
      final beforeSites = container.read(employerSitesProvider).sites.length;
      final beforeJobs = container.read(jobBoardJobsProvider).length;

      await tapAt(
        tester,
        find.byKey(Key('contact-propose-${aceContact.workerId}')),
      );
      expect(find.textContaining('새 비공개 공고로 일 보내기'), findsOneWidget);
      await tapAt(tester, find.byKey(const Key('propose-submit')));

      final job = container.read(jobBoardJobsProvider).first;
      expect(container.read(jobBoardJobsProvider).length, beforeJobs + 1);
      expect(job.isPrivate, isTrue);
      expect(job.entryPath, JobEntryPath.network);

      // 월 스케줄 장부에 현장·공종이 자동 등록됩니다 (스펙 0.4·1.8)
      final sites = container.read(employerSitesProvider).sites;
      expect(sites.length, beforeSites + 1);
      final site = sites.firstWhere((s) => s.id == job.siteId);
      expect(site.siteName, job.siteName);
      expect(site.processes.any((p) => p.name == aceContact.tradeCode), isTrue);
      expect(
        container.read(applicationsProvider).any((a) => a.fromNetwork),
        isTrue,
      );
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 3. 인맥 팀/개인 분리 · 한글 등급 표기
  // ─────────────────────────────────────────────────────────────────
  group('3. 인맥 팀/개인 분리 (1.8·2.3)', () {
    testWidgets('인맥 장부에 팀/개인 필터와 배지가 있고 한글 등급만 보인다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.binding.setSurfaceSize(const Size(1100, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(body: EmployerContactsPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        container.read(employerDirectoryProvider).contacts.any((c) => c.isTeam),
        isTrue,
      );
      // 팀/개인 필터 칩
      expect(find.byKey(const Key('contact-kind-all')), findsOneWidget);
      expect(find.byKey(const Key('contact-kind-personal')), findsOneWidget);
      expect(find.byKey(const Key('contact-kind-team')), findsOneWidget);

      // 한글 등급만 — A/B/C 글자 미노출 (검수 32)
      expect(find.textContaining('최우선 A'), findsNothing);
      expect(find.textContaining('예비 B'), findsNothing);
      expect(find.textContaining('제외 C'), findsNothing);

      // 팀 필터 — 팀 항목만 남고 팀 배지·등급별 인원 구성이 보인다
      await tapAt(tester, find.byKey(const Key('contact-kind-team')));
      final team = Mocks.directory.firstWhere((c) => c.isTeam);
      final personal = Mocks.directory.firstWhere((c) => !c.isTeam);
      expect(find.byKey(Key('contact-card-${team.workerId}')), findsOneWidget);
      expect(
        find.byKey(Key('contact-card-${personal.workerId}')),
        findsNothing,
      );
      expect(
        find.byKey(Key('contact-kind-badge-${team.workerId}')),
        findsOneWidget,
      );
      expect(find.textContaining(team.teamMixLabel), findsWidgets);

      await tapAt(tester, find.byKey(const Key('contact-kind-personal')));
      expect(
        find.byKey(Key('contact-card-${personal.workerId}')),
        findsOneWidget,
      );
      expect(find.byKey(Key('contact-card-${team.workerId}')), findsNothing);

      // 분류별 합 = 전체 (팀/개인 필터 안에서)
      await tapAt(tester, find.byKey(const Key('contact-kind-all')));
      final total = Mocks.directory.length;
      expect(find.text('전체 $total'), findsOneWidget);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 4. 희망/제안 구성 · 계약 확정 문서
  // ─────────────────────────────────────────────────────────────────
  group('4. 희망 구성 / 제안 구성 (1.2)', () {
    test('지원에 제안 등급 구성·메모를 담고, 업체가 수락하면 계약 확정 구성이 된다', () {
      final center = NotificationCenter();
      final container = ProviderContainer(
        overrides: [notificationCenterProvider.overrideWith((ref) => center)],
      );
      addTearDown(container.dispose);

      final job = Mocks.jobPostings.firstWhere((j) => j.id == 'job-5');
      final notifier = container.read(applicationsProvider.notifier);
      final outcome = notifier.apply(
        job,
        phone: '010-1234-5678',
        techTier: '준공',
        proposedGradeMix: const {'기공': 1, '준공': 2, '초공': 0},
        proposalMemo: '지금 팀에 준공이 둘 있어요',
      );
      expect(outcome, ApplyOutcome.applied);

      final application = container
          .read(applicationsProvider)
          .firstWhere((a) => a.jobId == 'job-5');
      expect(application.proposedGradeMix, {'기공': 1, '준공': 2, '초공': 0});
      expect(application.proposalMemo, '지금 팀에 준공이 둘 있어요');
      expect(application.proposalPending, isTrue);

      // 업체가 제안 구성을 수락(컨펌)
      expect(notifier.confirmProposal(application.id), isTrue);
      final confirmed = container
          .read(applicationsProvider)
          .firstWhere((a) => a.id == application.id);
      expect(confirmed.confirmedGradeMix, {'기공': 1, '준공': 2, '초공': 0});
      expect(confirmed.proposalConfirmedAt, isNotNull);

      // 채용 → 계약 확정 구성이 컨펌된 제안 구성과 같습니다
      final hireOutcome = notifier.hire(application.id);
      expect(hireOutcome, HireOutcome.hired);
      final contract = container
          .read(contractsProvider)
          .firstWhere((c) => c.id == 'contract-${application.id}');
      expect(contract.gradeComposition, {'기공': 1, '준공': 2, '초공': 0});
      expect(contract.effectiveMethod, ContractMethod.daily);
      expect(contract.isDocumentLocked, isFalse);
    });

    testWidgets('지원 전 확인 시트에서 제안 등급 구성과 메모를 적어 지원한다', (tester) async {
      final container = await pumpApp(tester);
      container.read(modeProvider.notifier).setMode(AppMode.worker);
      await tester.pumpAndSettle();

      final card = find.text('송도 카페 샷시');
      await tester.scrollUntilVisible(
        card,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('지원하기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('지원하기'));
      await tester.pumpAndSettle();

      // 확인 시트 — 희망 구성 + 제안 등급 구성 편집 + 메모
      // (프로필에 전화번호가 이미 있어 지원 정보 시트는 건너뜁니다)
      expect(
        find.byKey(const Key('worker-apply-confirm-title')),
        findsOneWidget,
      );
      expect(find.text('제안 등급 구성 (선택)'), findsOneWidget);
      expect(find.byKey(const Key('worker-apply-desired-mix')), findsOneWidget);
      // 제안 등급 구성은 **기본 접힘** — 요약 한 줄과 토글만 보입니다 (2026-12-19 다현 검수 3).
      expect(find.text('모집 등급 그대로 지원합니다'), findsOneWidget);
      expect(find.byKey(const Key('apply-proposal-toggle')), findsOneWidget);
      expect(find.byKey(const Key('apply-proposal-plus-준공')), findsNothing);

      // 토글을 누르면 설명과 스테퍼·메모가 펼쳐집니다.
      await tapAt(tester, find.byKey(const Key('apply-proposal-toggle')));
      expect(
        find.textContaining('등급을 바꿔 제안해도 일당은 공고에 적힌 금액 그대로입니다'),
        findsOneWidget,
      );

      await tapAt(tester, find.byKey(const Key('apply-proposal-plus-준공')));
      expect(find.textContaining('제안 구성 —'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('worker-apply-proposal-memo')),
        '준공이 둘 있습니다',
      );
      await tester.pumpAndSettle();
      await tapAt(tester, find.byKey(const Key('worker-apply-confirm-submit')));

      expect(find.textContaining('제안 등급 구성으로 지원했습니다'), findsOneWidget);
      final application = container
          .read(applicationsProvider)
          .firstWhere((a) => a.jobId == 'job-5');
      expect(application.proposedGradeMix, isNotNull);
      // 원래 희망 구성(준공 2명)보다 준공이 1명 늘어난 제안
      expect((application.proposedGradeMix!['준공'] ?? 0), greaterThan(0));
      expect(application.proposalMemo, '준공이 둘 있습니다');
    });

    testWidgets('지원자 관리 — 제안 구성·메모가 보이고 [제안 구성 수락]으로 확정 구성이 된다', (
      tester,
    ) async {
      final job = Mocks.jobPostings.firstWhere((j) => j.id == 'job-5');
      final container = ProviderContainer(
        overrides: [
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(
              ref,
              initial: [
                JobApplication(
                  id: 'app-prop',
                  jobId: job.id,
                  workerName: '봉담 목수',
                  trade: job.tradeName,
                  techTier: '준공',
                  phone: '010-1234-5678',
                  appliedAt: DateTime.now(),
                  status: ApplicationStatus.applied,
                  proposedGradeMix: const {'기공': 1, '준공': 2, '초공': 0},
                  proposalMemo: '준공이 둘 있습니다',
                ),
              ],
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.binding.setSurfaceSize(const Size(900, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: ApplicantManagementPage(jobId: job.id),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 상단에 '희망 구성' 표기
      expect(
        find.byKey(const Key('applicant-desired-mix-label')),
        findsOneWidget,
      );
      // 제안 상자 — 제안 구성과 메모
      expect(
        find.byKey(const Key('application-proposal-app-prop')),
        findsOneWidget,
      );
      expect(find.textContaining('제안 등급 구성 · 기공 1 · 준공 2'), findsOneWidget);
      expect(find.textContaining('메모 · 준공이 둘 있습니다'), findsOneWidget);

      await tapAt(
        tester,
        find.byKey(const Key('application-confirm-proposal-app-prop')),
      );
      final confirmed = container
          .read(applicationsProvider)
          .firstWhere((a) => a.id == 'app-prop');
      expect(confirmed.confirmedGradeMix, {'기공': 1, '준공': 2, '초공': 0});
      expect(find.textContaining('확정 구성 · 기공 1 · 준공 2'), findsOneWidget);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 5. 계약 방식·최종 확정 문서 한 장
  // ─────────────────────────────────────────────────────────────────
  group('5. 계약 확정 문서 한 장 (1.2)', () {
    ContractMock makeContract() => ContractMock(
      id: 'contract-doc-1',
      jobId: '',
      siteId: '',
      workerName: '김성호',
      workerPhone: '010-4412-7788',
      trade: '목공',
      techTier: '기공',
      startDate: DateTime(2026, 12, 18),
      endDate: DateTime(2026, 12, 20),
      dailyWage: 260000,
      employerName: '봉담 인테리어',
      employerPhone: '010-1111-2222',
      payMethod: '당일',
      snapshot: JobConditionSnapshot(
        siteName: '봉담 다가구주택 목공',
        trade: '목공',
        region: '화성 봉담',
        addressDetail: '',
        grades: const [
          GradeRequirement(
            skillLevel: SkillLevel.senior,
            headcount: 2,
            dailyWageWon: 260000,
          ),
          GradeRequirement(
            skillLevel: SkillLevel.mid,
            headcount: 1,
            dailyWageWon: 220000,
          ),
        ],
        headcount: 3,
        dailyWage: 260000,
        workStartDate: DateTime(2026, 12, 18),
        workEndDate: DateTime(2026, 12, 20),
        workStartTime: '08:00',
        workEndTime: '17:00',
        payMethod: '당일',
        description: '',
        equipmentNeeded: const [],
        employerName: '봉담 인테리어',
        round: 1,
        takenAt: DateTime(2026, 12, 17),
      ),
      gradeComposition: const {'기공': 2, '준공': 1, '초공': 0},
    );

    testWidgets('계약 방식 선택·금액/품수·메모 저장 → 양쪽 확인 시각 → 잠금', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(contractsProvider.notifier).add(makeContract());

      await tester.binding.setSurfaceSize(const Size(900, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const ContractDocumentPage(contractId: 'contract-doc-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 문서 한 장의 양식 — 현장명·기간·공종·계약 방식·등급 구성·지급 방식
      expect(find.byKey(const Key('contract-doc-site')), findsOneWidget);
      expect(find.text('봉담 다가구주택 목공'), findsOneWidget);
      expect(find.byKey(const Key('contract-doc-period')), findsOneWidget);
      expect(find.byKey(const Key('contract-doc-mix')), findsOneWidget);
      expect(find.textContaining('기공 2 · 준공 1'), findsOneWidget);
      expect(find.byKey(const Key('contract-doc-pay-method')), findsOneWidget);
      expect(find.text('최종 확정 · 잠금'), findsNothing);
      // 전자서명·파일 첨부 없음
      expect(find.textContaining('전자서명·파일 첨부는 두지 않으며'), findsOneWidget);

      // 네 가지 계약 방식
      for (final m in ContractMethod.values) {
        expect(find.byKey(Key('contract-method-${m.name}')), findsOneWidget);
      }

      // 도급(총 품수) 선택 → 총 품수·총 금액·메모 저장
      await tapAt(tester, find.byKey(const Key('contract-method-lumpPoom')));
      expect(
        container.read(contractsProvider).first.contractMethod,
        ContractMethod.lumpPoom,
      );

      await tester.enterText(
        find.byKey(const Key('contract-doc-poom-field')),
        '12.5',
      );
      await tester.enterText(
        find.byKey(const Key('contract-doc-amount-field')),
        '3250000',
      );
      await tester.enterText(
        find.byKey(const Key('contract-doc-memo-field')),
        '자재비 별도 · 별도 사인 계약서 있음',
      );
      await tester.pumpAndSettle();
      await tapAt(tester, find.byKey(const Key('contract-doc-save')));

      var c = container.read(contractsProvider).first;
      expect(c.contractPoom, 12.5);
      expect(c.contractAmount, 3250000);
      expect(c.contractMemo, '자재비 별도 · 별도 사인 계약서 있음');

      // 업체 확인 → 시각 기록, 아직 잠금 아님
      await tapAt(
        tester,
        find.byKey(const Key('contract-doc-employer-confirm')),
      );
      c = container.read(contractsProvider).first;
      expect(c.employerConfirmedAt, isNotNull);
      expect(c.workerConfirmedAt, isNull);
      expect(c.isDocumentLocked, isFalse);
      expect(find.byKey(const Key('contract-doc-locked')), findsNothing);

      // 기술자 확인 → 둘 다 확인 시각이 찍히고 잠금
      await tapAt(tester, find.byKey(const Key('contract-doc-worker-confirm')));
      c = container.read(contractsProvider).first;
      expect(c.workerConfirmedAt, isNotNull);
      expect(c.isDocumentLocked, isTrue);
      expect(find.byKey(const Key('contract-doc-locked')), findsOneWidget);
      expect(find.text('최종 확정 · 잠금'), findsOneWidget);

      // 잠긴 뒤에는 방식·금액·품수를 고칠 수 없다 (DB contracts_guard_lock)
      final outcome = container
          .read(contractsProvider.notifier)
          .updateContractDocument(
            'contract-doc-1',
            method: ContractMethod.lumpAmount,
          );
      expect(outcome, ContractDocumentOutcome.locked);
      expect(
        container.read(contractsProvider).first.contractMethod,
        ContractMethod.lumpPoom,
      );
      // 저장 버튼이 사라집니다
      expect(find.byKey(const Key('contract-doc-save')), findsNothing);
    });

    test('도급(총 금액)·현장 방문 견적 확정 방식도 같은 구조로 저장된다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(contractsProvider.notifier)
        ..add(makeContract());
      notifier.updateContractDocument(
        'contract-doc-1',
        method: ContractMethod.estimateFixed,
        contractAmount: 4500000,
      );
      final c = container.read(contractsProvider).first;
      expect(c.effectiveMethod, ContractMethod.estimateFixed);
      expect(c.documentAmount, 4500000);
      expect(c.isDocumentLocked, isFalse);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 6. 팀장 달력 세 탭 · 토글 배치
  // ─────────────────────────────────────────────────────────────────
  group('6. 팀원 배치 (3.3)', () {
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
      await tapAt(tester, navLabel('팀'));
      return container;
    }

    testWidgets('임시 저장은 알림 없음·초안 · 확정 알림은 관련 팀원 알림 + 달력 반영 + 용병 구분', (
      tester,
    ) async {
      final center = NotificationCenter();
      final container = await pumpWorkerTeam(
        tester,
        overrides: [notificationCenterProvider.overrideWith((ref) => center)],
      );
      // 토글 배치 화면으로 직접 이동 (구인 게시판에서 구인하기 버튼 확인용)
      container.read(routerProvider).push('/team/dispatch/team-job-2');
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('team-dispatch-site')), findsOneWidget);
      expect(find.textContaining('계약 등급 구성'), findsWidgets);
      expect(find.byKey(const Key('team-dispatch-period-bar')), findsOneWidget);

      // 김성호(m1) 투입 → 계약 구성(기공 2·준공 1·초공 0)과 달라 인지 표시 (막지 않음)
      await tapAt(tester, find.byKey(const Key('team-dispatch-member-m1')));
      final mixText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('team-dispatch-mix')),
          matching: find.textContaining('배치 구성 ·'),
        ),
      );
      expect(mixText.data, contains('기공 1'));
      expect(
        find.byKey(const Key('team-dispatch-composition-warning')),
        findsOneWidget,
      );
      // 다른 현장(봉담 다가구주택 목공)과 겹침 — 인지만 시키고 막지 않음
      expect(
        find.descendant(
          of: find.byKey(const Key('team-dispatch-overlap-box')),
          matching: find.textContaining('불가/겹침'),
        ),
        findsWidgets,
      );

      // 용병 투입 — 구분 표시
      await tapAt(tester, find.byKey(const Key('team-dispatch-add-mercenary')));
      expect(
        find.byKey(const Key('team-dispatch-mercenary-0')),
        findsOneWidget,
      );
      expect(find.textContaining('용병 1'), findsWidgets);

      // 임시 저장 — 알림 없음, 초안(isDraft), TEAM_MEMBER 계약 isTempSaved
      final beforeNotices = center.items.length;
      await tapAt(tester, find.byKey(const Key('team-dispatch-save-draft')));
      await tester.pumpAndSettle();
      expect(center.items.length, beforeNotices, reason: '임시 저장은 알림 없음');
      final draftAssignments = container
          .read(teamCalendarProvider)
          .assignments
          .where((a) => a.jobId == 'team-job-2')
          .toList();
      expect(draftAssignments, isNotEmpty);
      expect(draftAssignments.every((a) => a.isDraft), isTrue);
      final draftContracts = container
          .read(teamCalendarProvider)
          .memberContractsOf('team-job-2');
      expect(draftContracts, isNotEmpty);
      expect(draftContracts.every((c) => c.isTempSaved), isTrue);
      // 임시 저장은 팀원 달력·정산에 안 들어갑니다 — 확정 배치에 team-job-2 초안은 빠집니다
      final calendar = container.read(teamCalendarProvider);
      expect(
        calendar.confirmedAssignments.any((a) => a.jobId == 'team-job-2'),
        isFalse,
      );
      final beforeWorked = calendar.workedDaysForMember(
        'm1',
        DateTime.now(),
        DateTime.now(),
      );
      expect(beforeWorked, greaterThan(0));

      // 다시 열어 확정 알림 — 알림 발송, 초안 해제, notifiedAt
      container.read(routerProvider).push('/team/dispatch/team-job-2');
      await tester.pumpAndSettle();
      await tapAt(tester, find.byKey(const Key('team-dispatch-confirm')));
      await tester.pumpAndSettle();
      expect(center.items.length, greaterThan(beforeNotices));
      final confirmedAssignments = container
          .read(teamCalendarProvider)
          .assignments
          .where((a) => a.jobId == 'team-job-2')
          .toList();
      expect(confirmedAssignments.every((a) => !a.isDraft), isTrue);
      expect(confirmedAssignments.any((a) => a.isMercenary), isTrue);

      final contracts = container
          .read(teamCalendarProvider)
          .memberContractsOf('team-job-2');
      expect(contracts.every((c) => !c.isTempSaved), isTrue);
      expect(contracts.every((c) => c.notifiedAt != null), isTrue);
      expect(contracts.any((c) => c.isMercenary), isTrue);
      expect(
        container
            .read(teamCalendarProvider)
            .contracts
            .firstWhere((c) => c.id == 'team-job-2')
            .placementConfirmed,
        isTrue,
      );
      expect(
        container
            .read(teamJobsProvider)
            .firstWhere((j) => j.id == 'team-job-2')
            .stage,
        TeamJobStage.placed,
      );
    });

    testWidgets('배치 화면 오른쪽 [구인 게시판에서 구인하기] — 현장 정보를 물고 구인공고 등록으로', (
      tester,
    ) async {
      await pumpWorkerTeam(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      container.read(routerProvider).push('/team/dispatch/team-contract-1');
      await tester.pumpAndSettle();

      await tapAt(tester, find.byKey(const Key('team-dispatch-post-job')));
      expect(find.text('구인공고 등록'), findsOneWidget);
      final form = container.read(jobRegistrationProvider);
      expect(form.siteName, '봉담 다가구주택 목공');
      expect(form.tradeName, '목공');
      // 월 달력 입구(SCHEDULE)로 넘어온 공고 — 공개 공고
      expect(form.entryPath, JobEntryPath.schedule);
    });

    testWidgets('팀원 화면 — 오더 일정은 보이고 업체 단가·총액·다른 팀원 단가는 가려진다', (tester) async {
      final container = await pumpWorkerTeam(tester);

      // 팀장 화면(기본)에서는 금액이 보인다
      await tapAt(tester, find.byKey(const Key('team-tab-jobs')));
      expect(find.textContaining('270,000원'), findsWidgets);
      // 팀 탭에는 팀장/팀원 수동 전환 토글이 없다 (2026-12-19 확정).
      expect(find.byKey(const Key('team-view-mode-bar')), findsNothing);

      // 내 팀 상태가 팀원이다 — user_id != team_leader_id (스펙 0.3) — 팀원 화면이 바로 뜬다.
      container.read(cachedTeamLeaderIdProvider.notifier).becomeMember('한빛소장');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('team-member-view-banner')), findsOneWidget);
      expect(find.textContaining('팀원 화면 — 팀장 오더 일정과 내 일정'), findsOneWidget);
      // 공고·초대 탭 — 단가·총액 비공개, 지원·초대 버튼 숨김
      expect(find.textContaining('단가·총액 비공개'), findsWidgets);
      expect(find.textContaining('270,000원'), findsNothing);
      expect(find.byKey(const Key('team-job-apply-team-job-1')), findsNothing);
      expect(find.byKey(const Key('team-invite-button')), findsNothing);
      // 팀원도 스스로 팀을 나갈 수 있다.
      expect(find.byKey(const Key('team-member-leave-button')), findsOneWidget);

      // 정산 탭 — 내 정산만 (전체 합계 바·다른 팀원 금액 없음)
      await tapAt(tester, find.byKey(const Key('team-tab-settlement')));
      expect(
        find.byKey(const Key('team-member-self-settlement')),
        findsOneWidget,
      );
      expect(find.text('내 정산 — 봉담 목수 · 기공'), findsOneWidget);
      expect(find.byKey(const Key('team-member-self-amount')), findsOneWidget);
      expect(find.text('전체 정산 확인'), findsNothing);
      expect(find.text('팀원 단가·발자취'), findsNothing);

      // 팀원 탭 — 단가 없이 이름·등급·근무일만
      await tapAt(tester, find.byKey(const Key('team-tab-members')));
      expect(find.text('팀원 목록 (단가 비공개)'), findsOneWidget);
      expect(find.byKey(const Key('team-wage-edit-m1')), findsNothing);

      // 팀 월 달력 — 팀원 화면에서는 `팀장`을 붙이지 않습니다 (2026-12-19 다현 검수 5).
      expect(find.text('팀 월 달력'), findsOneWidget);
      expect(find.text('보기 전용'), findsOneWidget);
      await tapAt(
        tester,
        find.byKey(Key('team-cal-day-${DateTime.now().day}')),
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
        findsNothing,
      );
      expect(find.textContaining('현장 일정만 보입니다'), findsOneWidget);

      // 팀장으로 되돌리기 — user_id == team_leader_id
      container.read(cachedTeamLeaderIdProvider.notifier).becomeLeader();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('team-member-view-banner')), findsNothing);
    });
  });
}

/// 구인공고 등록 화면을 Navigator.push로 여는 테스트용 껍데기.
class _JobRegistrationHost extends StatelessWidget {
  const _JobRegistrationHost();

  @override
  Widget build(BuildContext context) {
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
  }
}
