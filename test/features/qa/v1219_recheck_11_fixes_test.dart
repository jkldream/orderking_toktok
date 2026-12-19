import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/contacts/application/directory_providers.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/contacts/presentation/employer_contacts_page.dart';
import 'package:order_king/features/employer/job_manage/presentation/applicant_management_page.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/job_registration_page.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_role_provider.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/widgets/job_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-19 재검수 보완 11건 회귀 테스트 —
/// 조민2·정다현 님 피클의 `?v=65668e1` 재검수 지적과 찬우 님 확정 인맥 정렬·다중 제안.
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
    Size size = const Size(420, 1500),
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

  Future<ProviderContainer> pumpPage(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(900, 1500),
    ProviderContainer? container,
  }) async {
    final scope = container ?? ProviderContainer();
    if (container == null) addTearDown(scope.dispose);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(body: page),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return scope;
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

  EmployerSiteMock makeSite({
    String id = 'site-x',
    String name = '봉담 테스트 현장',
    String address = '서울특별시 강남구 역삼동 123-45',
  }) {
    final now = DateTime.now();
    return EmployerSiteMock(
      id: id,
      siteName: name,
      address: address,
      startDate: now,
      endDate: now.add(const Duration(days: 4)),
      rainbowIndex: 0,
      processes: [
        SiteProcessMock(
          id: 'proc-x',
          name: '목공',
          startDate: now,
          endDate: now.add(const Duration(days: 4)),
          seniorHeadcount: 1,
          seniorWageWon: 250000,
          plannedDays: 5,
        ),
      ],
    );
  }

  // ────────────────────────────────────────────────────────────────
  // 1. 360px `체결 마감` 도장 — 카드 메타 줄을 덮지 않는다
  // ────────────────────────────────────────────────────────────────
  group('1. 체결 마감 도장 360px', () {
    testWidgets('청담 빌라 전기 360px 카드 — 도장이 메타 줄(기간)과 일당을 덮지 않고 체결자 줄 오른쪽에 붙는다', (
      tester,
    ) async {
      final base = Mocks.jobPostings.firstWhere((j) => j.id == 'job-4');
      final now = DateTime.now();
      final job = base.copyWith(
        status: JobPostStatus.filled,
        workStartDate: now.add(const Duration(days: 7)),
        workEndDate: now.add(const Duration(days: 9)),
      );
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  JobCard(
                    job: job,
                    filled: true,
                    filledNames: const ['김성호'],
                    expanded: false,
                    onToggle: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final stampFinder = find.byKey(Key('job-filled-stamp-${job.id}'));
      expect(stampFinder, findsOneWidget);
      final stamp = tester.getRect(stampFinder);
      final card = tester.getRect(find.byType(Card));
      final meta = tester.getRect(find.textContaining('–'));

      // 메타 줄(지역·등급·기간)과 겹치지 않습니다.
      expect(stamp.overlaps(meta), isFalse, reason: 'stamp=$stamp meta=$meta');
      // 도장은 카드 안 오른쪽 끝(체결자 줄 오른쪽)에 들어갑니다 (카드 밖으로 나가지 않음).
      expect(stamp.right, lessThanOrEqualTo(card.right));
      expect(stamp.left, greaterThan(card.left + card.width / 2));
      expect(stamp.top, greaterThan(card.top));
      expect(card.right - stamp.right, greaterThanOrEqualTo(4));
    });

    testWidgets('체결되지 않은 공고에는 도장이 찍히지 않는다', (tester) async {
      final job = Mocks.jobPostings.firstWhere((j) => j.id == 'job-4');
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  JobCard(
                    job: job,
                    filled: false,
                    expanded: false,
                    onToggle: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(Key('job-filled-stamp-${job.id}')), findsNothing);
      expect(find.text('체결 마감'), findsNothing);
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 2. 구인 탭 헤더 요약 — 어절/토막 단위 줄바꿈
  // ────────────────────────────────────────────────────────────────
  group('2. 헤더 요약 토막 줄바꿈', () {
    testWidgets('360px 구인 탭 헤더가 ` · ` 토막 단위로 나뉘어 단어 중간에서 쪼개지지 않는다', (
      tester,
    ) async {
      await pumpApp(tester, mode: AppMode.order, size: const Size(360, 1400));

      final wrap = find.byKey(const Key('ok-section-header-tokens'));
      expect(wrap, findsOneWidget);
      final texts = tester
          .widgetList<Text>(
            find.descendant(of: wrap, matching: find.byType(Text)),
          )
          .map((t) => t.data)
          .whereType<String>()
          .toList();
      // 토막은 ` · ` 로 나눈 단위 그대로 — `마감 1건` 안에서 줄이 바뀌지 않습니다.
      expect(texts, contains('구인공고 5건'));
      expect(texts, contains('체결 마감 1건'));
      expect(texts, contains('마감 1건'));
      expect(texts, isNot(contains('마')));
      expect(texts, isNot(contains('감 1건')));
      // 각 토막 Text는 줄바꿈을 허용하지 않습니다.
      for (final t in tester.widgetList<Text>(
        find.descendant(of: wrap, matching: find.byType(Text)),
      )) {
        expect(t.softWrap, isFalse);
      }
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 3. 기존 현장 → 새 현장 입력 전환 시 옛 입력값 초기화
  // ────────────────────────────────────────────────────────────────
  group('3. 새 현장 입력 전환 초기화', () {
    test('기존 현장 불러오기로 채운 값은 새 현장 입력으로 바꾸면 비워진다', () {
      final n = JobRegistrationNotifier();
      addTearDown(n.dispose);
      final start = DateTime(2027, 1, 4);
      final end = DateTime(2027, 1, 9);
      n.applySite(
        siteId: 'site-x',
        siteName: '봉담 테스트 현장',
        region: '서울 강남',
        addressDetail: '서울특별시 강남구 역삼동 123-45',
        startDate: start,
        endDate: end,
      );
      n.setTrade('전기');
      n.setGradeWageManwon(SkillLevel.senior, 400);

      expect(n.state.savedSiteFromPicker, isTrue);
      expect(n.state.siteName, '봉담 테스트 현장');
      expect(n.state.tradeName, '전기');
      expect(n.state.workStartDate, start);

      n.useNewSite();

      expect(n.state.savedSiteMode, isFalse);
      expect(n.state.siteId, '');
      expect(n.state.siteName, '');
      expect(n.state.tradeName, isNull);
      expect(n.state.region, '');
      expect(n.state.addressDetail, '');
      expect(n.state.latitude, isNull);
      expect(n.state.workStartDate, isNot(start));
      expect(n.state.workEndDate, isNot(end));
      final senior = n.state.gradeSlots.firstWhere(
        (s) => s.skillLevel == SkillLevel.senior,
      );
      expect(senior.dailyWageManwon, 25);
      expect(n.state.totalHeadcount, 1);
    });

    test('인력배치에서 넘어온 초기값은 새 현장 입력으로 바꿔도 보존된다', () {
      final n = JobRegistrationNotifier();
      addTearDown(n.dispose);
      final start = DateTime(2027, 2, 1);
      n.applyPrefill(
        JobPrefillData(
          siteName: '현장 배치 현장',
          trade: '목공',
          startDate: start,
          endDate: start.add(const Duration(days: 3)),
          siteId: 'site-dispatch',
          senior: 2,
          region: '경기 성남',
          addressDetail: '경기도 성남시 분당구 정자동 88',
          latitude: 37.36,
          longitude: 127.11,
        ),
      );
      expect(n.state.savedSiteMode, isTrue);
      expect(n.state.savedSiteFromPicker, isFalse);

      n.useNewSite();

      expect(n.state.savedSiteMode, isFalse);
      expect(n.state.siteName, '현장 배치 현장');
      expect(n.state.tradeName, '목공');
      expect(n.state.workStartDate, start);
      expect(n.state.addressDetail, '');
    });

    testWidgets('기존 현장을 고르고 새 현장 입력을 누르면 현장명 칸도 비워진다', (tester) async {
      final site = makeSite(id: 'site-reset', name: '초기화 현장');
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(initialSites: [site]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await pumpPage(tester, const JobRegistrationPage(), container: container);

      await tapAt(tester, find.byKey(const Key('job-site-mode-saved')));
      await tapAt(
        tester,
        find.byKey(const ValueKey('job-saved-site-picker--1')),
      );
      await tapAt(tester, find.text(site.siteName).last);

      final picked = container.read(jobRegistrationProvider);
      expect(picked.siteName, site.siteName);
      expect(picked.tradeName, '목공');

      await tapAt(tester, find.byKey(const Key('job-site-mode-new')));
      final form = container.read(jobRegistrationProvider);
      expect(form.siteName, '');
      expect(form.tradeName, isNull);
      expect(form.addressDetail, '');
      final nameField = tester.widget<TextField>(
        find.byKey(const Key('job-site-name')),
      );
      expect(nameField.controller!.text, '');
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 4. 공고 복제 / 최근 공고 불러오기 — 기존 현장 자동 매칭
  // ────────────────────────────────────────────────────────────────
  group('4. 공고 복제·최근 공고 현장 자동 매칭', () {
    testWidgets('공고 복제 — 현장 id가 같으면 기존 현장 불러오기로 연결된다', (tester) async {
      final site = makeSite(id: 'site-match', name: '잠실 매칭 현장');
      final base = Mocks.jobPostings.firstWhere((j) => j.id == 'job-2');
      final job = base.copyWith(
        siteId: site.id,
        siteName: site.siteName,
        addressDetail: site.address,
        region: '서울 강남',
      );
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(initialSites: [site]),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(jobRegistrationPrefillProvider.notifier).state =
          JobPrefillData.fromJob(job);

      await pumpPage(tester, const JobRegistrationPage(), container: container);

      final form = container.read(jobRegistrationProvider);
      expect(form.savedSiteMode, isTrue);
      expect(form.siteId, site.id);
      expect(
        find.byKey(ValueKey('job-saved-site-picker-${site.id}-1')),
        findsOneWidget,
      );
    });

    testWidgets('최근 공고 불러오기 — 현장 id가 없어도 현장명+기본 주소가 같으면 연결된다', (tester) async {
      final site = makeSite(
        id: 'site-name-match',
        name: '현장명 일치 현장',
        address: '서울특별시 마포구 망원동 67-8',
      );
      final base = Mocks.jobPostings.firstWhere((j) => j.id == 'job-4');
      final job = base.copyWith(
        id: 'job-recent-match',
        siteId: '',
        siteName: site.siteName,
        addressDetail: site.address,
        region: '서울 마포',
      );
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(initialSites: [site]),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(jobBoardJobsProvider.notifier).addJob(job);

      await pumpPage(
        tester,
        const JobRegistrationPage(),
        container: container,
        size: const Size(420, 1600),
      );
      await tapAt(tester, find.byKey(const Key('job-recent-load')));
      await tapAt(tester, find.byKey(const Key('job-recent-job-recent-match')));

      final form = container.read(jobRegistrationProvider);
      expect(form.savedSiteMode, isTrue);
      expect(form.siteId, site.id);
      expect(
        find.byKey(ValueKey('job-saved-site-picker-${site.id}-1')),
        findsOneWidget,
      );
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 5. 360px FAB가 `마감·지난 공고` 행 우측 화살표를 가리지 않는다
  // ────────────────────────────────────────────────────────────────
  group('5. FAB 가림 완화', () {
    testWidgets('구인 탭 맨 아래 마감·지난 공고 화살표가 FAB와 겹치지 않는다', (tester) async {
      await pumpApp(tester, mode: AppMode.order, size: const Size(360, 740));

      final list = find.byKey(const ValueKey('job-board-list'));
      await tester.drag(list, const Offset(0, -5000));
      await tester.pumpAndSettle();
      await tester.drag(list, const Offset(0, -5000));
      await tester.pumpAndSettle();

      final archived = find.byKey(const ValueKey('archived-jobs-section'));
      expect(archived, findsOneWidget);
      final arrow = find.descendant(
        of: archived,
        matching: find.byIcon(Icons.expand_more),
      );
      expect(arrow, findsOneWidget);
      final arrowRect = tester.getRect(arrow);
      final fab = find.byType(FloatingActionButton);
      expect(fab, findsOneWidget);
      final fabRect = tester.getRect(fab);

      expect(
        arrowRect.overlaps(fabRect),
        isFalse,
        reason: 'arrow=$arrowRect fab=$fabRect',
      );
      // 목록 하단 여백도 넉넉합니다.
      final lv = tester.widget<ListView>(list);
      final padding = lv.padding as EdgeInsetsGeometry;
      expect(
        padding.resolve(TextDirection.ltr).bottom,
        greaterThanOrEqualTo(160),
      );
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 6. 지원자 관리 — 정원 충족 마감 문구에 `모집:` 표시
  // ────────────────────────────────────────────────────────────────
  group('6. 마감 문구', () {
    testWidgets('정원 충족 공고 칩이 `모집 마감 · 모집: 기공 2명`으로 모집 기준임을 밝힌다', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await pumpPage(
        tester,
        const ApplicantManagementPage(jobId: 'job-1'),
        container: container,
        size: const Size(900, 1700),
      );
      expect(find.text('모집 마감 · 모집: 기공 2명'), findsOneWidget);
      expect(find.text('모집 마감 · 기공 2명'), findsNothing);
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 7·8. 워커 문구 통일 — `현장 일정`, `구인·구직 현황`
  // ────────────────────────────────────────────────────────────────
  group('7·8. 워커 문구 통일', () {
    testWidgets('팀원 배너·공고·초대 안내가 `팀장 현장 일정`을 쓰고 `오더 일정`이 없다', (tester) async {
      final container = await pumpApp(
        tester,
        mode: AppMode.worker,
        size: const Size(900, 1600),
      );
      container.read(cachedTeamLeaderIdProvider.notifier).becomeMember('한빛소장');
      await tester.pumpAndSettle();
      await tapAt(tester, navLabel('팀'));

      expect(
        find.textContaining('팀원 화면 — 팀장 현장 일정과 내 일정·내 정산은 보이고'),
        findsOneWidget,
      );
      await tapAt(tester, find.byKey(const Key('team-tab-jobs')));
      expect(find.textContaining('팀원 화면에서는 팀장 현장 일정과 내 일정만 보이고'), findsWidgets);
      expect(find.textContaining('오더 일정'), findsNothing);
    });

    testWidgets('구인·구직 현황 페이지 제목과 지원 토스트가 `구인·구직 현황`을 쓴다', (tester) async {
      await pumpApp(tester, mode: AppMode.worker, size: const Size(420, 1700));

      // 개인 탭 제목 줄의 `구인·구직 현황` 버튼 → 페이지 제목도 같은 이름
      await tapAt(tester, navLabel('개인'));
      final statusButton = find.text('구인·구직 현황').first;
      await tapAt(tester, statusButton);
      expect(find.text('개인 구인구직'), findsNothing);
      expect(find.text('구인·구직 현황'), findsWidgets);
      await tester.tap(find.byTooltip('뒤로'));
      await tester.pumpAndSettle();

      // 일감 탭에서 지원 직후 토스트
      await tapAt(tester, navLabel('일감'));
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
      await tapAt(tester, find.byKey(const Key('worker-apply-confirm-submit')));
      expect(find.text('지원했습니다 · 구인·구직 현황에 바로 올라갑니다'), findsOneWidget);
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 9. `지원 전 확인` 시트 — 제안 등급 구성 토글 터치 높이 44px 이상
  // ────────────────────────────────────────────────────────────────
  group('9. 제안 등급 구성 토글 터치 영역', () {
    testWidgets('토글 버튼 높이가 44px 이상이다', (tester) async {
      await pumpApp(tester, mode: AppMode.worker, size: const Size(420, 1700));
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

      final toggle = find.byKey(const Key('apply-proposal-toggle'));
      expect(toggle, findsOneWidget);
      final size = tester.getSize(toggle);
      expect(size.height, greaterThanOrEqualTo(44));
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 10. 팀장 정산 — 미입금 이의 제기 버튼은 팀원 본인 화면에서만
  // ────────────────────────────────────────────────────────────────
  group('10. 미입금 이의 제기 버튼 위치', () {
    List<TeamMember> claimReadyMembers() {
      final now = DateTime.now();
      return [
        for (final m in Mocks.teamMembers)
          m.id == 'm1'
              ? m.copyWith(stage: PayStage.leaderOk, leaderConfirmedAt: now)
              : m,
      ];
    }

    testWidgets('팀장 화면 팀원 카드에는 이의 제기·철회 버튼이 없고 상태만 보인다', (tester) async {
      final container = ProviderContainer(
        overrides: [
          teamSettlementProvider.overrideWith(
            (ref) => TeamSettlementNotifier(initial: claimReadyMembers()),
          ),
        ],
      );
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

      expect(find.byKey(const Key('team-claim-unpaid-m1')), findsNothing);
      expect(find.byKey(const Key('team-withdraw-claim-m1')), findsNothing);
      expect(find.text('미입금 이의 제기'), findsNothing);
      expect(find.text('이의 철회'), findsNothing);
    });

    testWidgets('팀원 본인 `내 정산`에서 이의 제기를 누르면 3일 유예가 시작된다', (tester) async {
      final container = ProviderContainer(
        overrides: [
          teamSettlementProvider.overrideWith(
            (ref) => TeamSettlementNotifier(initial: claimReadyMembers()),
          ),
        ],
      );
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
      container.read(cachedTeamLeaderIdProvider.notifier).becomeMember('한빛소장');
      await tester.pumpAndSettle();
      await tapAt(tester, navLabel('팀'));

      expect(
        find.byKey(const Key('team-member-self-settlement')),
        findsOneWidget,
      );
      final claimButton = find.byKey(const Key('team-member-self-claim'));
      expect(claimButton, findsOneWidget);

      await tapAt(tester, claimButton);

      final m1 = container
          .read(teamSettlementProvider)
          .firstWhere((m) => m.id == 'm1');
      expect(m1.unpaidClaimAt, isNotNull);
      expect(
        find.byKey(const Key('team-member-self-withdraw')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('team-member-self-claim')), findsNothing);
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 11. 인맥 2차 정렬 + 다중 선택 일괄 제안
  // ────────────────────────────────────────────────────────────────
  group('11. 인맥 정렬·다중 선택 제안', () {
    test('정렬 — 최우선→예비→제외, 같은 분류 안에서는 기공→준공→초공', () {
      final now = DateTime.now();
      DirectoryContactMock c(
        String id,
        DirectoryGrade grade,
        String tier, {
        int ago = 1,
      }) => DirectoryContactMock(
        workerId: id,
        nickname: id,
        tradeCode: '목공',
        techTier: tier,
        phone: '010-0000-0000',
        grade: grade,
        lastWorked: now.subtract(Duration(days: ago)),
      );
      final list = [
        c('normal-senior', DirectoryGrade.normal, '기공'),
        c('reserve-junior', DirectoryGrade.reserve, '초공', ago: 1),
        c('reserve-senior', DirectoryGrade.reserve, '기공', ago: 30),
        c('ace-junior', DirectoryGrade.ace, '초공'),
        c('ace-mid', DirectoryGrade.ace, '준공'),
        c('ace-senior', DirectoryGrade.ace, '기공', ago: 40),
      ]..sort(compareDirectoryContacts);
      expect(list.map((e) => e.workerId).toList(), [
        'ace-senior',
        'ace-mid',
        'ace-junior',
        'reserve-senior',
        'reserve-junior',
        'normal-senior',
      ]);
    });

    testWidgets('업체 인맥 `전체` 책갈피 — 화면에서도 같은 2차 정렬 순서다', (tester) async {
      final now = DateTime.now();
      DirectoryContactMock c(
        String id,
        DirectoryGrade grade,
        String tier, {
        int ago = 2,
      }) => DirectoryContactMock(
        workerId: id,
        nickname: id,
        tradeCode: '목공',
        techTier: tier,
        phone: '010-1111-2222',
        grade: grade,
        lastWorked: now.subtract(Duration(days: ago)),
      );
      final contacts = [
        c('n1', DirectoryGrade.normal, '기공'),
        c('r1', DirectoryGrade.reserve, '초공'),
        c('r2', DirectoryGrade.reserve, '기공', ago: 20),
        c('a1', DirectoryGrade.ace, '초공'),
        c('a2', DirectoryGrade.ace, '기공', ago: 15),
      ];
      final container = ProviderContainer(
        overrides: [
          employerDirectoryProvider.overrideWith(
            (ref) => EmployerDirectoryNotifier(
              initialContacts: contacts,
              initialEvents: const [],
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      await pumpPage(
        tester,
        const EmployerContactsPage(),
        container: container,
        size: const Size(900, 1600),
      );

      final ys = {
        for (final id in ['a2', 'a1', 'r2', 'r1', 'n1'])
          id: tester.getTopLeft(find.byKey(Key('contact-card-$id'))).dy,
      };
      expect(ys['a2']!, lessThan(ys['a1']!));
      expect(ys['a1']!, lessThan(ys['r2']!));
      expect(ys['r2']!, lessThan(ys['r1']!));
      expect(ys['r1']!, lessThan(ys['n1']!));
    });

    testWidgets('360px — 체크박스로 여러 명을 골라 한 번에 비공개 공고로 제안한다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await pumpPage(
        tester,
        const EmployerContactsPage(),
        container: container,
        size: const Size(360, 1400),
      );
      expect(tester.takeException(), isNull);

      await tapAt(tester, find.byKey(const Key('contact-multi-select-toggle')));
      expect(find.byKey(const Key('contact-select-w-1')), findsOneWidget);
      await tapAt(tester, find.byKey(const Key('contact-select-w-1')));
      // 목록 스크롤 위치를 유지한 채 바로 옆 카드(w-2)를 고릅니다.
      await tapAt(tester, find.byKey(const Key('contact-select-w-2')));
      expect(find.text('2명 선택'), findsOneWidget);

      await tapAt(tester, find.byKey(const Key('contact-batch-propose')));
      expect(find.text('여러 명에게 일 보내기 · 2명'), findsOneWidget);
      expect(
        find.byKey(const Key('proposal-sheet-member-w-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('proposal-sheet-member-w-2')),
        findsOneWidget,
      );

      await tapAt(tester, find.byKey(const Key('propose-submit')));

      final applications = container.read(applicationsProvider);
      final newOffers = applications
          .where(
            (a) =>
                a.fromNetwork &&
                (a.workerName == '성실한목수' || a.workerName == '문틀장인') &&
                a.jobId.startsWith('job-private-'),
          )
          .toList();
      expect(newOffers.length, 2);
      expect(newOffers.every((a) => a.status.name == 'offered'), isTrue);
      // 두 사람의 공종이 달라 공종별로 비공개 공고를 하나씩 만들어 보냅니다.
      final privateJobs = container
          .read(jobBoardJobsProvider)
          .where((j) => j.id.startsWith('job-private-'))
          .toList();
      expect(privateJobs.length, 2);
      expect(privateJobs.every((j) => j.isPrivate && j.headcount == 1), isTrue);
      // 선택 모드가 끝나고 체크박스도 사라집니다.
      expect(find.byKey(const Key('contact-select-w-1')), findsNothing);
    });

    testWidgets('기존 1명 `일 보내기` 동작은 그대로다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await pumpPage(
        tester,
        const EmployerContactsPage(),
        container: container,
        size: const Size(900, 1400),
      );
      await tapAt(tester, find.byKey(const Key('contact-propose-w-1')));
      expect(find.text('일 보내기 · 성실한목수'), findsOneWidget);
      await tapAt(tester, find.byKey(const Key('propose-submit')));
      final applications = container.read(applicationsProvider);
      expect(
        applications.where((a) => a.fromNetwork && a.workerName == '성실한목수'),
        hasLength(1),
      );
    });
  });
}
