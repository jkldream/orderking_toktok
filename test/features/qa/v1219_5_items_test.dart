import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/persistence/ok_local_codec.dart';
import 'package:order_king/core/router/app_router.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/applications/presentation/contract_document_page.dart';
import 'package:order_king/features/common/job_board/presentation/job_board_page.dart';
import 'package:order_king/features/employer/calendar/presentation/site_dispatch_page.dart';
import 'package:order_king/features/employer/contacts/presentation/employer_contacts_page.dart';
import 'package:order_king/features/employer/job_manage/presentation/applicant_management_page.dart';
import 'package:order_king/features/employer/job_manage/presentation/employer_job_status_page.dart';
import 'package:order_king/features/worker/contacts/presentation/worker_contacts_page.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/worker_day_detail_card.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/worker_month_calendar.dart';
import 'package:order_king/features/worker/jobs/presentation/widgets/worker_job_status_panel.dart';
import 'package:order_king/features/worker/jobs/presentation/job_seeking_history_page.dart';
import 'package:order_king/features/worker/team/presentation/widgets/team_month_calendar_section.dart';
import 'package:order_king/features/worker/dashboard/application/worker_shift_builder.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-19 확정 5건(4개 기능) 회귀 테스트:
/// 1. 달력 바로 아래 선택한 날짜 상세 (개인·팀)
/// 2. 현황 별도 페이지 + 정렬 줄 오른쪽 통일 진입 버튼 (일감·구인·팀)
/// 3. 인맥 상단 압축 + 파일 책갈피(인덱스) 탭
/// 4. 잠긴 계약(is_locked) 추가 계약(2차·3차…) 흐름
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

  // ─────────────────────────────────────────────────────────────────
  // 1. 달력 바로 아래 선택한 날짜 상세 (개인·팀)
  // ─────────────────────────────────────────────────────────────────
  group('1. 달력 바로 아래 날짜 상세', () {
    testWidgets('개인 — 달력 바로 아래 날짜 상세, 날짜를 누르면 위쪽에서 바로 바뀐다', (tester) async {
      await pumpApp(tester, mode: AppMode.worker);
      await tester.tap(navLabel('개인'));
      await tester.pumpAndSettle();

      expect(find.byType(WorkerMonthCalendar), findsOneWidget);
      expect(find.byType(WorkerJobStatusPanel), findsNothing);
      expect(find.byType(WorkerDayDetailCard), findsOneWidget);

      // 달력 바로 아래에 날짜 상세, 월 수입 요약은 그 아래.
      final calendar = tester.getRect(find.byType(WorkerMonthCalendar));
      final detail = tester.getRect(find.byType(WorkerDayDetailCard));
      expect(calendar.bottom, lessThan(detail.top));
      expect(
        detail.top,
        lessThan(tester.getRect(find.text('이번 달 수입')).top),
        reason: '월 수입 요약은 날짜 상세 아래로 내려갔다',
      );

      // 8일 — 반나절 두 곳 (한빛건설 · 영통종합인테리어)
      final day8 = find
          .descendant(
            of: find.byType(WorkerMonthCalendar),
            matching: find.text('8'),
          )
          .first;
      await tester.tap(day8);
      await tester.pumpAndSettle();
      final card = find.byType(WorkerDayDetailCard);
      expect(
        find.descendant(of: card, matching: find.text('한빛건설')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('영통종합인테리어')),
        findsOneWidget,
      );

      // 1일 — 대성인테리어로 바로 바뀐다 (스크롤하지 않아도 보이는 자리)
      final day1 = find
          .descendant(
            of: find.byType(WorkerMonthCalendar),
            matching: find.text('1'),
          )
          .first;
      await tester.tap(day1);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: card, matching: find.text('대성인테리어')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('한빛건설')),
        findsNothing,
      );
    });

    testWidgets('팀 — 달력 아래 바로 하위 탭, 현황 박스는 별도 페이지 버튼으로', (tester) async {
      await pumpApp(tester, mode: AppMode.worker);
      await tester.tap(navLabel('팀'));
      await tester.pumpAndSettle();

      expect(find.byType(TeamMonthCalendarSection), findsOneWidget);
      expect(find.byType(WorkerJobStatusPanel), findsNothing);
      expect(
        tester.getRect(find.byType(TeamMonthCalendarSection)).bottom,
        lessThan(tester.getRect(find.byKey(const Key('team-sub-tabs'))).top),
      );

      final button = find.byKey(const Key('team-status-button'));
      expect(button, findsOneWidget);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(JobSeekingHistoryPage), findsOneWidget);
      expect(find.byType(WorkerJobStatusPanel), findsOneWidget);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 2. 현황 별도 페이지 + 통일된 진입 버튼
  // ─────────────────────────────────────────────────────────────────
  group('2. 현황 별도 페이지 · 통일된 진입 버튼', () {
    testWidgets('워커 일감 게시판 — 현황 버튼 없음, 개인 탭 제목 줄의 구인구직 버튼 → 개인 구인구직 화면', (
      tester,
    ) async {
      await pumpApp(tester, mode: AppMode.worker);
      expect(find.byType(JobBoardPage), findsWidgets);

      // 2026-12-19 확정: 일감 게시판의 `내 일감 현황` 버튼은 뺐습니다.
      expect(find.byKey(const Key('job-board-my-status')), findsNothing);
      expect(find.text('내 일감 현황'), findsNothing);

      // 개인 탭 제목 줄 오른쪽 끝 — `구인구직` 버튼.
      await tester.tap(navLabel('개인'));
      await tester.pumpAndSettle();
      final button = find.byKey(const Key('personal-jobseeking-button'));
      expect(button, findsOneWidget);
      expect(
        find.descendant(of: button, matching: find.text('구인·구직 현황')),
        findsOneWidget,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(JobSeekingHistoryPage), findsOneWidget);
      expect(find.byType(WorkerJobStatusPanel), findsOneWidget);
      expect(find.text('구인·구직 현황'), findsWidgets);
    });

    testWidgets('업체 구인 게시판 — 내 구인글만 보기 체크박스 제거, 내 구인 현황 → 단계별 페이지', (
      tester,
    ) async {
      final container = await pumpApp(tester);

      expect(find.byType(JobBoardPage), findsWidgets);
      expect(find.byKey(const Key('my-jobs-only-toggle')), findsNothing);
      expect(find.text('구인글만 보기'), findsNothing);

      final button = find.byKey(const Key('job-board-employer-status'));
      expect(button, findsOneWidget);
      expect(find.text('내 구인 현황'), findsOneWidget);
      expect(
        tester.getRect(button).left,
        greaterThan(tester.getRect(find.text('시작일순')).right),
      );

      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(EmployerJobStatusPage), findsOneWidget);
      for (final stage in EmployerJobStage.values) {
        expect(
          find.byKey(ValueKey<String>('employer-stage-${stage.name}')),
          findsOneWidget,
          reason: stage.label,
        );
      }

      // 모집중·지원 — 공고 줄과 [지원자 관리] → 지원자 관리 화면.
      expect(
        find.byKey(const Key('employer-status-job-job-1')),
        findsOneWidget,
      );
      final applicants = find.byKey(
        const Key('employer-status-applicants-job-1'),
      );
      await tester.ensureVisible(applicants);
      await tester.pumpAndSettle();
      await tester.tap(applicants);
      await tester.pumpAndSettle();
      expect(find.byType(ApplicantManagementPage), findsOneWidget);
      await tester.tap(find.byTooltip('뒤로'));
      await tester.pumpAndSettle();

      // 체결확정 — 계약 줄의 [계약 문서] → 계약 확정 문서.
      final today = DateTime.now();
      final contracts = container.read(contractsProvider);
      final hired = contracts
          .where((c) => c.settlementOn(today) == ContractSettlement.scheduled)
          .toList();
      expect(hired, isNotEmpty, reason: '데모에 체결확정 계약이 있다');
      await tester.tap(
        find.byKey(const ValueKey<String>('employer-stage-hired')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(Key('employer-status-contract-${hired.first.id}')),
        findsOneWidget,
      );
      final docButton = find.byKey(
        Key('employer-status-doc-${hired.first.id}'),
      );
      await tester.ensureVisible(docButton);
      await tester.pumpAndSettle();
      await tester.tap(docButton);
      await tester.pumpAndSettle();
      expect(find.byType(ContractDocumentPage), findsOneWidget);
      await tester.tap(find.byKey(const Key('contract-doc-back')));
      await tester.pumpAndSettle();

      // 입금대기 — [현장] → 인력배치 화면.
      final due = contracts
          .where((c) => c.settlementOn(today) == ContractSettlement.paymentDue)
          .toList();
      expect(due, isNotEmpty);
      await tester.tap(
        find.byKey(const ValueKey<String>('employer-stage-paymentDue')),
      );
      await tester.pumpAndSettle();
      final siteButton = find.byKey(
        Key('employer-status-site-${due.first.id}'),
      );
      expect(siteButton, findsOneWidget);
      await tester.ensureVisible(siteButton);
      await tester.pumpAndSettle();
      await tester.tap(siteButton);
      await tester.pumpAndSettle();
      expect(find.byType(SiteDispatchPage), findsOneWidget);
    });

    testWidgets('구인 현황 페이지 — 360dp에서 4단계 탭이 넘치지 않는다', (tester) async {
      await pumpApp(tester, size: const Size(360, 740));
      await tester.tap(find.byKey(const Key('job-board-employer-status')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final stage in EmployerJobStage.values) {
        await tester.tap(
          find.byKey(ValueKey<String>('employer-stage-${stage.name}')),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: stage.label);
      }
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 3. 인맥 상단 압축 + 파일 책갈피 탭
  // ─────────────────────────────────────────────────────────────────
  group('3. 인맥 상단 압축 · 파일 책갈피 탭', () {
    testWidgets('업체 인맥 — 공종 드롭다운 + 전체/개인/팀 한 줄, 책갈피 탭(건수 포함)', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: Scaffold(body: EmployerContactsPage())),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final dropdown = find.byKey(const Key('contact-trade-dropdown'));
      expect(dropdown, findsOneWidget);
      for (final key in [
        const Key('contact-kind-all'),
        const Key('contact-kind-personal'),
        const Key('contact-kind-team'),
      ]) {
        expect(find.byKey(key), findsOneWidget);
        final rect = tester.getRect(find.byKey(key));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(360));
      }
      // 드롭다운과 전체/개인/팀 세그먼트가 같은 줄.
      final dropRect = tester.getRect(dropdown);
      final kindRect = tester.getRect(
        find.byKey(const Key('contact-kind-all')),
      );
      expect((dropRect.center.dy - kindRect.center.dy).abs(), lessThan(14));

      // 파일 책갈피 탭 — 전체 · 최우선 · 예비 · 제외 (건수 포함), 한 줄에 오른쪽으로 붙는다.
      final total = Mocks.directory.length;
      final ace = Mocks.directory
          .where((c) => c.grade == DirectoryGrade.ace)
          .length;
      final reserve = Mocks.directory
          .where((c) => c.grade == DirectoryGrade.reserve)
          .length;
      final normal = Mocks.directory
          .where((c) => c.grade == DirectoryGrade.normal)
          .length;
      expect(find.text('전체 $total'), findsOneWidget);
      expect(find.text('최우선 $ace'), findsOneWidget);
      expect(find.text('예비 $reserve'), findsOneWidget);
      expect(find.text('제외 $normal'), findsOneWidget);
      final tops = <double>[];
      for (final key in [
        const Key('contact-filter-all'),
        const Key('contact-filter-A'),
        const Key('contact-filter-B'),
        const Key('contact-filter-C'),
      ]) {
        final rect = tester.getRect(find.byKey(key));
        expect(rect.left, greaterThanOrEqualTo(0), reason: '$key');
        expect(rect.right, lessThanOrEqualTo(360), reason: '$key');
        tops.add(rect.top);
      }
      expect(tops.toSet().length, 1, reason: '네 탭이 한 줄');
      // 책갈피 탭은 필터 줄 아래, 목록 위.
      expect(tops.first, greaterThan(kindRect.bottom - 1));

      // 책갈피 탭 C — 제외 인맥만 남는다.
      await tester.tap(find.byKey(const Key('contact-filter-C')));
      await tester.pumpAndSettle();
      final normalContact = Mocks.directory.firstWhere(
        (c) => c.grade == DirectoryGrade.normal,
      );
      final aceContact = Mocks.directory.firstWhere(
        (c) => c.grade == DirectoryGrade.ace,
      );
      expect(
        find.byKey(Key('contact-card-${normalContact.workerId}')),
        findsOneWidget,
      );
      expect(
        find.byKey(Key('contact-card-${aceContact.workerId}')),
        findsNothing,
      );

      // 드롭다운을 열면 실제 저장된 공종만 나온다.
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('contact-trade-all')), findsOneWidget);
      for (final trade in Mocks.directory.map((c) => c.tradeCode).toSet()) {
        expect(find.byKey(Key('contact-trade-$trade')), findsOneWidget);
      }
      await tester.tap(find.byKey(const Key('contact-trade-all')));
      await tester.pumpAndSettle();

      // 전체/개인/팀 세그먼트 — 팀만 남긴다.
      await tester.tap(find.byKey(const Key('contact-filter-all')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('contact-kind-team')));
      await tester.pumpAndSettle();
      final team = Mocks.directory.firstWhere((c) => c.isTeam);
      final personal = Mocks.directory.firstWhere((c) => !c.isTeam);
      expect(find.byKey(Key('contact-card-${team.workerId}')), findsOneWidget);
      expect(
        find.byKey(Key('contact-card-${personal.workerId}')),
        findsNothing,
      );
    });

    testWidgets('워커 인맥 — 같은 압축 구조로 통일', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: Scaffold(body: WorkerContactsPage())),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(
        find.byKey(const Key('worker-contact-trade-dropdown')),
        findsOneWidget,
      );
      for (final key in [
        const Key('worker-contact-filter-all'),
        const Key('worker-contact-filter-A'),
        const Key('worker-contact-filter-B'),
        const Key('worker-contact-filter-C'),
        const Key('worker-contact-filter-hidden'),
      ]) {
        expect(find.byKey(key), findsOneWidget, reason: '$key');
        final rect = tester.getRect(find.byKey(key));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(360));
      }
      expect(find.text('숨긴 0'), findsOneWidget);
      expect(
        find.text(
          '최우선 ${Mocks.workerContacts.where((c) => c.grade == DirectoryGrade.ace).length}',
        ),
        findsOneWidget,
      );
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 4. 잠긴 계약 추가 계약(2차·3차…)
  // ─────────────────────────────────────────────────────────────────
  group('4. 잠긴 계약 추가 계약 (2차·3차…)', () {
    test('ContractMock — parentContractId·contractRound 기본값과 codec 왕복', () {
      final base = Mocks.contracts.first;
      expect(base.parentContractId, isNull);
      expect(base.contractRound, 1);
      expect(base.isAdditionalContract, isFalse);
      expect(base.roundBadge, '');

      final next = base.copyWith(parentContractId: base.id, contractRound: 2);
      expect(next.isAdditionalContract, isTrue);
      expect(next.roundBadge, '2차');

      final restored = OkLocalCodec.contractFromJson(
        OkLocalCodec.contractToJson(next),
      );
      expect(restored, isNotNull);
      expect(restored!.parentContractId, base.id);
      expect(restored.contractRound, 2);

      // 옛 저장값(필드 없음)은 1차로 버틴다.
      final json = OkLocalCodec.contractToJson(base)
        ..remove('parentContractId')
        ..remove('contractRound');
      final legacy = OkLocalCodec.contractFromJson(json);
      expect(legacy!.contractRound, 1);
      expect(legacy.parentContractId, isNull);
    });

    test('ContractsNotifier — 잠긴 계약은 그대로 두고 2차·3차… 계약을 이어 붙인다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(contractsProvider.notifier);

      // 원 계약을 양쪽 확인으로 잠근다.
      expect(
        notifier.confirmContractDocument('contract-w1', byEmployer: true),
        ContractDocumentOutcome.saved,
      );
      expect(
        notifier.confirmContractDocument('contract-w1', byEmployer: false),
        ContractDocumentOutcome.saved,
      );
      final root = notifier.byId('contract-w1')!;
      expect(root.isDocumentLocked, isTrue);
      expect(notifier.nextRoundFor('contract-w1'), 2);

      final created = notifier.addAdditionalContract(
        'contract-w1',
        method: ContractMethod.daily,
        startDate: DateTime(2026, 12, 20),
        endDate: DateTime(2026, 12, 22),
        dailyWage: 280000,
        poom: 1.0,
        memo: '2차 추가 계약',
      );
      expect(created, isNotNull);
      expect(created!.contractRound, 2);
      expect(created.parentContractId, 'contract-w1');
      expect(created.isAdditionalContract, isTrue);
      expect(created.isDocumentLocked, isFalse);
      expect(created.siteId, root.siteId);
      expect(created.workerName, root.workerName);
      expect(created.employerName, root.employerName);
      expect(created.trade, root.trade);
      expect(created.contractMethod, ContractMethod.daily);
      expect(created.contractMemo, '2차 추가 계약');
      expect(created.totalPoom, 3.0);
      expect(created.totalAmount, 840000);
      // 원 계약의 잠금은 그대로다.
      expect(notifier.byId('contract-w1')!.isDocumentLocked, isTrue);

      // 이미 2차가 있으면 다음은 3차, 4차… 무한 반복.
      expect(notifier.nextRoundFor('contract-w1'), 3);
      final third = notifier.addAdditionalContract(
        'contract-w1',
        method: ContractMethod.lumpAmount,
        startDate: DateTime(2026, 12, 23),
        endDate: DateTime(2026, 12, 25),
        dailyWage: 260000,
        contractAmount: 1500000,
        memo: '3차 추가',
      );
      expect(third!.contractRound, 3);
      expect(third.contractMethod, ContractMethod.lumpAmount);
      expect(third.documentAmount, 1500000);
      expect(notifier.nextRoundFor('contract-w1'), 4);

      final family = notifier.familyOf(created.id);
      expect(family.map((c) => c.contractRound).toList(), [1, 2, 3]);
      // 추가 계약 문서에서도 같은 한 줄기로 찾는다.
      expect(notifier.familyOf(third.id).length, 3);
      expect(notifier.rootOf(third.id)!.id, 'contract-w1');

      // 잘못된 조건은 만들지 않는다.
      expect(
        notifier.addAdditionalContract(
          'contract-w1',
          method: ContractMethod.daily,
          startDate: DateTime(2026, 12, 25),
          endDate: DateTime(2026, 12, 20),
          dailyWage: 260000,
        ),
        isNull,
      );
      expect(
        notifier.addAdditionalContract(
          'contract-w1',
          method: ContractMethod.daily,
          startDate: DateTime(2026, 12, 20),
          endDate: DateTime(2026, 12, 22),
          dailyWage: 0,
        ),
        isNull,
      );

      // 달력·정산 흐름에 함께 올라간다 — 새 계약 날짜의 출역이 생긴다.
      final shifts = buildWorkerShifts(
        contracts: container.read(contractsProvider),
        sites: Mocks.sites,
        jobs: Mocks.jobPostings,
      );
      final addedShifts = shifts
          .where((s) => s.contractId == created.id)
          .toList();
      expect(addedShifts, hasLength(3));
      expect(addedShifts.map((s) => s.date.day).toList(), [20, 21, 22]);
      expect(addedShifts.first.siteName, root.snapshot!.siteName);
    });

    testWidgets('잠긴 계약 문서에서 + 추가 계약 (2차) → 조건 입력 → 2차 생성, 다시 잠그면 3차 버튼', (
      tester,
    ) async {
      final container = await pumpApp(tester);
      final notifier = container.read(contractsProvider.notifier);
      notifier.confirmContractDocument('contract-w1', byEmployer: true);
      notifier.confirmContractDocument('contract-w1', byEmployer: false);
      await tester.pumpAndSettle();

      final router = container.read(routerProvider);
      router.push('/contract/contract-w1');
      await tester.pumpAndSettle();

      // 잠긴 계약 — 추가 계약 버튼이 보인다. (잠금 전에는 없었을 자리)
      final addButton = find.byKey(const Key('contract-doc-add-round'));
      await tester.ensureVisible(addButton);
      await tester.pumpAndSettle();
      expect(addButton, findsOneWidget);
      expect(find.text('+ 추가 계약 (2차)'), findsOneWidget);

      await tester.tap(addButton);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('add-round-title')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('add-round-title'))).data,
        '추가 계약 (2차)',
      );

      // 조건 입력 — 일당 그대로, 하루 품수 1.5품, 메모 한 줄.
      await tester.tap(find.byKey(const Key('add-round-poom-1.5')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('add-round-memo-field')),
        '추가 작업분 2차 계약',
      );
      await tester.pumpAndSettle();
      final submit = find.byKey(const Key('add-round-submit'));
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();

      // 2차 계약이 생기고 새 문서로 넘어간다.
      final second = container
          .read(contractsProvider)
          .where((c) => c.parentContractId == 'contract-w1')
          .firstOrNull;
      expect(second, isNotNull);
      expect(second!.contractRound, 2);
      expect(second.poom, 1.5);
      expect(second.contractMemo, '추가 작업분 2차 계약');
      expect(second.employerConfirmedAt, isNull);
      expect(second.workerConfirmedAt, isNull);
      expect(find.byType(ContractDocumentPage), findsOneWidget);
      expect(find.byKey(const Key('contract-doc-round')), findsOneWidget);
      expect(find.text('2차 추가 계약'), findsOneWidget);
      expect(find.text('2차 계약 확정 문서'), findsOneWidget);
      // 같은 현장 계약 한 줄기 — 1차·2차 차수 배지로 구분
      expect(find.byKey(const Key('contract-doc-family')), findsOneWidget);
      expect(
        find.byKey(const Key('contract-doc-family-contract-w1')),
        findsOneWidget,
      );

      // 새 계약도 양쪽 확인 → 잠긴다. 그리고 다음 버튼은 3차.
      final employer = find.byKey(const Key('contract-doc-employer-confirm'));
      await tester.ensureVisible(employer);
      await tester.pumpAndSettle();
      await tester.tap(employer);
      await tester.pumpAndSettle();
      final worker = find.byKey(const Key('contract-doc-worker-confirm'));
      await tester.ensureVisible(worker);
      await tester.pumpAndSettle();
      await tester.tap(worker);
      await tester.pumpAndSettle();
      expect(
        container
            .read(contractsProvider)
            .firstWhere((c) => c.id == second.id)
            .isDocumentLocked,
        isTrue,
      );
      final nextButton = find.byKey(const Key('contract-doc-add-round'));
      await tester.ensureVisible(nextButton);
      await tester.pumpAndSettle();
      expect(nextButton, findsOneWidget);
      expect(find.text('+ 추가 계약 (3차)'), findsOneWidget);
    });

    testWidgets('잠기지 않은 계약 문서에는 추가 계약 버튼이 없다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const ContractDocumentPage(contractId: 'contract-w2'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('contract-doc-add-round')), findsNothing);
    });
  });
}
