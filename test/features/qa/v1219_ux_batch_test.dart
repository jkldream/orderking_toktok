import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/applications/presentation/contract_document_page.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/site_dispatch_page.dart';
import 'package:order_king/features/employer/contacts/presentation/employer_contacts_page.dart';
import 'package:order_king/features/employer/job_manage/presentation/applicant_management_page.dart';
import 'package:order_king/features/employer/job_manage/presentation/employer_job_status_page.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/job_registration_page.dart';
import 'package:order_king/features/settings/presentation/settings_page.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/widgets/job_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-19 UX 일괄 개편 회귀 테스트 —
/// 찬우 님 확정 3건(01 현장 선택 개편·`체결 마감` 워터마크·첫 화면)과
/// 피클 3인 합의 UX 정비(내 구인 현황·지원자 관리·체결 리스트·지원 전 확인 시트·
/// 둘러보기 설정·인맥 최우선 상단 노출·공고 복제/최근 공고 재등록)를 고정합니다.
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

  Future<void> scrollBoardTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      300,
      scrollable: find.byType(Scrollable).last,
    );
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
  // 1. 01 현장 선택 전면 개편 — [새 현장 입력] | [기존 현장 불러오기]
  // ────────────────────────────────────────────────────────────────
  group('1. 01 현장 선택', () {
    testWidgets('두 버튼으로 나뉘고, 기존 현장을 고르면 현장명·기본 주소가 채워진다', (tester) async {
      final site = makeSite();
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(initialSites: [site]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await pumpPage(tester, const JobRegistrationPage(), container: container);

      // 01 제목이 `현장 선택`으로 바뀌었고, 두 버튼이 있습니다.
      expect(find.text('현장 선택'), findsOneWidget);
      expect(find.byKey(const Key('job-site-mode-new')), findsOneWidget);
      expect(find.byKey(const Key('job-site-mode-saved')), findsOneWidget);
      // 처음은 `새 현장 입력` — 저장된 현장 목록은 아직 없습니다.
      expect(
        find.byKey(const ValueKey('job-saved-site-picker--1')),
        findsNothing,
      );
      expect(find.text('우편번호 찾기'), findsOneWidget);

      // `기존 현장 불러오기` → 저장된 현장 목록에서 고릅니다.
      await tester.tap(find.byKey(const Key('job-site-mode-saved')));
      await tester.pumpAndSettle();
      final picker = find.byKey(const ValueKey('job-saved-site-picker--1'));
      expect(picker, findsOneWidget);
      await tester.tap(picker);
      await tester.pumpAndSettle();
      await tester.tap(find.text(site.siteName).last);
      await tester.pumpAndSettle();

      final form = container.read(jobRegistrationProvider);
      expect(form.savedSiteMode, isTrue);
      expect(form.siteId, site.id);
      expect(form.siteName, site.siteName);
      expect(form.addressDetail, site.address);
      // 지역은 주소에 맞는 구·동 표기(`서울 강남`)로 들어갑니다.
      expect(form.region, '서울 강남');

      // 화면의 현장명·기본 주소 칸에도 그대로 보입니다.
      final nameField = tester.widget<TextField>(
        find.byKey(const Key('job-site-name')),
      );
      expect(nameField.controller!.text, site.siteName);
      expect(find.text(site.address), findsWidgets);
    });

    testWidgets('공고 수정 화면 — 연결된 현장과 주소가 그대로 보인다', (tester) async {
      final site = makeSite(id: 'site-edit', name: '분당 정자 오피스');
      final original = Mocks.jobPostings.firstWhere((j) => j.id == 'job-2');
      final job = original.copyWith(
        siteId: site.id,
        siteName: site.siteName,
        region: '경기 성남',
        addressDetail: site.address,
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
          JobPrefillData.fromJob(job, editingJobId: job.id);

      await pumpPage(tester, const JobRegistrationPage(), container: container);

      expect(find.text('구인공고 수정'), findsOneWidget);
      final form = container.read(jobRegistrationProvider);
      expect(form.isEditing, isTrue);
      expect(form.savedSiteMode, isTrue);
      expect(form.siteId, site.id);
      expect(
        find.byKey(const ValueKey('job-saved-site-picker-site-edit-1')),
        findsOneWidget,
      );
      expect(find.text(site.siteName), findsWidgets);
      expect(find.text(site.address), findsWidgets);
    });

    testWidgets('인력배치 → 구인공고 올리기 — 현장 이름·기본 주소가 함께 전달된다', (tester) async {
      final site = makeSite();
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(initialSites: [site]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await pumpPage(
        tester,
        SiteDispatchPage(siteId: site.id),
        container: container,
      );

      await tester.scrollUntilVisible(
        find.byKey(const Key('dispatch-job-post')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dispatch-job-post')));
      await tester.pumpAndSettle();

      final prefill = container.read(jobRegistrationPrefillProvider);
      expect(prefill, isNotNull);
      expect(prefill!.siteId, site.id);
      expect(prefill.siteName, site.siteName);
      expect(prefill.addressDetail, site.address);
      expect(prefill.region, '서울 강남');
      expect(prefill.latitude, isNotNull);
    });

    test('필수 안내의 주소 이름은 입력칸 라벨(`기본 주소`)과 같다', () {
      final n = JobRegistrationNotifier();
      addTearDown(n.dispose);
      n.setSiteName('현장');
      n.setTrade('목공');
      n.setAddress(region: '서울 강남', addressDetail: '');
      expect(n.state.missingLabels, contains('기본 주소'));
      expect(n.state.missingLabels, isNot(contains('상세 주소')));
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 2. `체결 마감` 워터마크 도장 + 체결자 공개 닉네임
  // ────────────────────────────────────────────────────────────────
  group('2. 체결 마감 워터마크', () {
    test('체결자 닉네임은 3명까지, 4명 이상이면 `외 N명`으로 줄인다', () {
      expect(
        filledNamesLabel(['번개목수', '한강기공', '돌쇠', '넷째', '다섯째']),
        '체결: 번개목수 · 한강기공 · 돌쇠 외 2명',
      );
      expect(filledNamesLabel(['김성호', '박정수']), '체결: 김성호 · 박정수');
      expect(filledNamesLabel(const []), '');
    });

    test('정원 충족 공고는 체결 마감 목록에만 들어가고 마감·지난 목록에는 없다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(filledJobsFilteredProvider).map((j) => j.id), [
        'job-1',
      ]);
      expect(
        container.read(archivedJobsProvider).map((j) => j.id),
        isNot(contains('job-1')),
      );
    });

    testWidgets('업체 구인 게시판 — 체결 마감 카드에 도장과 체결자 닉네임이 찍힌다', (tester) async {
      await pumpApp(tester, mode: AppMode.order);
      await tester.tap(navLabel('구인'));
      await tester.pumpAndSettle();

      await scrollBoardTo(
        tester,
        find.byKey(const Key('job-filled-stamp-job-1')),
      );
      expect(find.byKey(const Key('job-filled-stamp-job-1')), findsOneWidget);
      final names = tester.widget<Text>(
        find.byKey(const Key('job-filled-names-text-job-1')),
      );
      expect(names.data, '체결: 김성호 · 박정수');
    });

    testWidgets('워커 일감 게시판 — 체결 마감 공고는 펼쳐도 지원하기가 `체결 마감` 비활성 버튼', (
      tester,
    ) async {
      await pumpApp(tester, mode: AppMode.worker);
      await scrollBoardTo(
        tester,
        find.byKey(const Key('job-filled-stamp-job-1')),
      );
      expect(find.byKey(const Key('job-filled-stamp-job-1')), findsOneWidget);

      // 카드를 펼치면 지원하기가 아니라 `체결 마감` 비활성 버튼입니다.
      await tester.tap(find.text('망원동 오피스텔 인테리어').first);
      await tester.pumpAndSettle();
      expect(find.text('지원하기'), findsNothing);
      expect(find.text('체결 마감'), findsWidgets);
    });

    testWidgets('구인 탭 체결 마감 카드의 지원자 수가 내 구인 현황과 같다', (tester) async {
      final container = await pumpApp(tester, mode: AppMode.order);
      await tester.tap(navLabel('구인'));
      await tester.pumpAndSettle();
      await scrollBoardTo(
        tester,
        find.byKey(const Key('job-filled-stamp-job-1')),
      );

      final counts = JobApplicantCounts.of(
        'job-1',
        container.read(applicationsProvider),
      );
      expect(counts.total, 4);
      expect(find.text('지원자 ${counts.total}명'), findsWidgets);

      // 내 구인 현황 카드의 숫자와도 같습니다.
      await tester.tap(find.byKey(const Key('job-board-employer-status')));
      await tester.pumpAndSettle();
      final rowCounts = tester.widget<Text>(
        find.byKey(const Key('employer-status-job-counts-job-1')),
      );
      expect(rowCounts.data, contains('지원 ${counts.total}명'));
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 3. 내 구인 현황 · 계약 문서 · 지원자 관리
  // ────────────────────────────────────────────────────────────────
  group('3. 내 구인 현황 · 계약 문서 · 지원자 관리', () {
    testWidgets('입금 확인은 `N일차 / M일`로 쓰고, 탭마다 상태 기준 한 줄이 보인다', (tester) async {
      await pumpPage(tester, const EmployerJobStatusPage());
      expect(find.byKey(const Key('employer-stage-hint')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('employer-stage-paymentDue')));
      await tester.pumpAndSettle();
      final hint = tester.widget<Text>(
        find.byKey(const Key('employer-stage-hint')),
      );
      expect(hint.data, contains('입금 대기'));

      // `3/4일`처럼 날짜로 읽히는 표기는 남아 있지 않습니다.
      expect(find.textContaining('일차 / '), findsWidgets);
      expect(find.textContaining(RegExp(r'입금 확인 \d+/\d+일')), findsNothing);
    });

    testWidgets('완료 계약 문서 — 정산을 마쳤으면 `확정 대기`가 아니라 정산 완료로 보인다', (tester) async {
      await pumpPage(
        tester,
        const ContractDocumentPage(contractId: 'contract-w1'),
      );

      expect(find.text('확정 대기'), findsNothing);
      expect(find.textContaining('정산 완료'), findsWidgets);
      // 업체 모드에서는 내 회사가 계약의 업체 당사자입니다 — 타 업체명이 뜨지 않습니다.
      final party = tester.widget<Text>(
        find.byKey(const Key('contract-doc-party')),
      );
      expect(party.data, contains('봉담 인테리어'));
      expect(party.data, isNot(contains('대성인테리어')));
    });

    testWidgets('지원자 관리 — 마감 공고는 모집 등급 잔존 칩 대신 모집 마감 칩, `거절·만료` 용어', (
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

      expect(
        find.byKey(const Key('applicant-job-closed-badge')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('applicant-closed-grade-chip')),
        findsOneWidget,
      );
      expect(find.textContaining('기공 2/2'), findsNothing);
      expect(find.textContaining('기공 0/2'), findsNothing);
      expect(find.textContaining('정리 '), findsNothing);
      expect(find.textContaining('거절·만료 2명'), findsOneWidget);
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 4. 인력배치 · 체결 리스트 정비
  // ────────────────────────────────────────────────────────────────
  group('4. 인력배치 · 체결 리스트', () {
    testWidgets('금액 중복을 줄이고 — 한 공종이면 공종 카드에 금액을 두 번 찍지 않는다', (tester) async {
      final site = makeSite();
      await pumpPage(
        tester,
        SiteDispatchPage(siteId: site.id),
        container: ProviderContainer(
          overrides: [
            employerSitesProvider.overrideWith(
              (ref) => EmployerSitesNotifier(initialSites: [site]),
            ),
          ],
        ),
        size: const Size(420, 2400),
      );

      expect(find.text('예상 공사 금액 (계획)'), findsOneWidget);
      expect(find.text('시뮬레이션'), findsNothing);
      // 공종이 하나뿐이면 공종 카드의 금액 줄은 숨고, 위 카드에만 보입니다.
      expect(find.byKey(const Key('process-cost-line')), findsNothing);
      // 자재비만 고치는 시트 버튼 — 일당 편집은 인원 옆 칸 한 곳뿐입니다.
      expect(find.byKey(const Key('process-material-button')), findsOneWidget);
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 5. 공고 ⋯ 메뉴 · 공고 복제 · 최근 공고 재등록
  // ────────────────────────────────────────────────────────────────
  group('5. 구인 카드 ⋯ 메뉴 · 공고 복제', () {
    testWidgets('내 공고 메뉴에는 신고가 없고(수정·마감·복제), 남의 공고에는 신고만 있다', (tester) async {
      await pumpApp(tester, mode: AppMode.order, size: const Size(420, 1600));

      // 내 공고 — 잠실 상가 리모델링(job-2)
      final mySite = find.text('잠실 상가 리모델링').first;
      await scrollBoardTo(tester, mySite);
      final myCard = find.ancestor(of: mySite, matching: find.byType(JobCard));
      await tester.tap(
        find.descendant(of: myCard, matching: find.byIcon(Icons.more_horiz)),
      );
      await tester.pumpAndSettle();
      expect(find.text('공고 수정'), findsOneWidget);
      expect(find.text('공고 마감'), findsOneWidget);
      expect(find.text('공고 복제'), findsOneWidget);
      expect(find.text('허위 공고 신고'), findsNothing);
      // 메뉴 닫기
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      // 타 업체 공고 — 마포 주택 도장(job-6)
      final otherSite = find.text('마포 주택 도장').first;
      await scrollBoardTo(tester, otherSite);
      final otherCard = find.ancestor(
        of: otherSite,
        matching: find.byType(JobCard),
      );
      await tester.tap(
        find.descendant(of: otherCard, matching: find.byIcon(Icons.more_horiz)),
      );
      await tester.pumpAndSettle();
      expect(find.text('허위 공고 신고'), findsOneWidget);
      expect(find.text('공고 마감'), findsNothing);
      expect(find.text('공고 수정'), findsNothing);
    });

    testWidgets('내 공고 ⋯ > 공고 복제 → 조건을 그대로 채운 새 공고 등록 화면', (tester) async {
      await pumpApp(tester, mode: AppMode.order, size: const Size(420, 1600));

      final mySite = find.text('잠실 상가 리모델링').first;
      await scrollBoardTo(tester, mySite);
      final myCard = find.ancestor(of: mySite, matching: find.byType(JobCard));
      await tester.tap(
        find.descendant(of: myCard, matching: find.byIcon(Icons.more_horiz)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('공고 복제'));
      await tester.pumpAndSettle();

      expect(find.byType(JobRegistrationPage), findsOneWidget);
      expect(find.text('구인공고 등록'), findsOneWidget);
      expect(find.text('구인 공고 등록하기'), findsOneWidget);
      final nameField = tester.widget<TextField>(
        find.byKey(const Key('job-site-name')),
      );
      expect(nameField.controller!.text, '잠실 상가 리모델링');
    });

    testWidgets('공고 등록 화면 — `최근 공고 불러오기`로 기존 공고를 불러온다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await pumpPage(
        tester,
        const JobRegistrationPage(),
        container: container,
        size: const Size(420, 1600),
      );

      expect(find.byKey(const Key('job-recent-load')), findsOneWidget);
      await tester.tap(find.byKey(const Key('job-recent-load')));
      await tester.pumpAndSettle();
      expect(find.text('최근 공고 불러오기'), findsWidgets);
      await tester.tap(find.byKey(const Key('job-recent-job-2')));
      await tester.pumpAndSettle();

      final form = container.read(jobRegistrationProvider);
      expect(form.siteName, '잠실 상가 리모델링');
      expect(form.tradeName, '타일');
      expect(form.isEditing, isFalse);
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 6. 인맥 최우선 상단 노출 · 둘러보기 설정 정리
  // ────────────────────────────────────────────────────────────────
  group('6. 인맥 최우선 · 둘러보기 설정', () {
    testWidgets('인맥 목록 맨 위에 최우선(즐겨찾기) 줄이 붙는다', (tester) async {
      await pumpPage(tester, const EmployerContactsPage());
      expect(find.byKey(const Key('contact-ace-header')), findsOneWidget);
      expect(find.textContaining('최우선 인맥'), findsOneWidget);
    });

    testWidgets('설정 기본 화면에는 Supabase·운영자 안내가 보이지 않는다', (tester) async {
      await pumpPage(tester, const SettingsPage());
      expect(find.textContaining('Supabase'), findsNothing);
      expect(find.textContaining('운영자에게는'), findsNothing);
    });
  });
}
