import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/admin/presentation/admin_page.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/contacts/application/directory_providers.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/common/job_board/presentation/job_board_page.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/employer_calendar_page.dart';
import 'package:order_king/features/employer/calendar/presentation/site_dispatch_page.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_month_calendar.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_site_card.dart';
import 'package:order_king/features/employer/contacts/presentation/employer_contacts_page.dart';
import 'package:order_king/features/employer/job_manage/presentation/applicant_management_page.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/job_registration_page.dart';
import 'package:order_king/features/my/presentation/safety_docs_page.dart';
import 'package:order_king/features/my/presentation/terms_page.dart';
import 'package:order_king/features/settings/presentation/settings_page.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/job_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

/// 구름이(Muse) '업체 모드 1차 검수 완료' 11건(1.1~4)의 회귀 테스트.
///
/// 1.1 현장 추가: 빈 이름 안내·긴 이름 말줄임·중복 현장명 경고
/// 1.2 팔레트: 막대 공종 라벨·다시 탭/드래그 해제
/// 1.3 상세 설정: 입력값 검증·홈 현장 카드 숫자 동기화
/// 1.4 인력배치: 품수 조정 시트 [저장]/[취소]
/// 1.5 달력 막대: 전월/익월로 이어지는 현장 막대
/// 2.1 공고 등록: 필수 입력 검증·누락 안내
/// 2.2 지원자 관리: 전화 버튼 fallback
/// 2.3 인맥 제안: 등급·공종 필터 다시 눌러 해제
/// 2.4 신고: 상세 사유 입력란
/// 3. 인맥: 제외 C 일 보내기 차단
/// 4. My: 메뉴 잘림·개발/내부 문구 제거
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  Future<ProviderContainer> pumpPage(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(420, 1600),
    ProviderContainer? container,
    ThemeData? theme,
  }) async {
    final scope = container ?? ProviderContainer();
    if (container == null) addTearDown(scope.dispose);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(
          theme: theme ?? AppTheme.dark,
          home: Scaffold(body: page),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return scope;
  }

  List<String> allTexts(WidgetTester tester) => tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
      .toList();

  // ── 1.1 현장 추가 ────────────────────────────────────────────────
  group('1.1 현장 추가', () {
    testWidgets('빈 이름은 인라인 오류와 스낵바로 안내하고 팔레트를 열지 않는다', (tester) async {
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) =>
                EmployerSitesNotifier(initialSites: const <EmployerSiteMock>[]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await pumpPage(
        tester,
        const EmployerCalendarPage(),
        container: container,
      );

      await tester.tap(find.text('추가'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('quick-add-error')), findsOneWidget);
      expect(find.text('현장명을 입력해 주세요.'), findsWidgets);
      expect(container.read(employerSitesProvider).processSession, isNull);
    });

    testWidgets('긴 현장명도 360폭에서 넘치지 않고 카드에서 두 줄까지 보인다', (tester) async {
      final longName = '가나다라마바사아자차카타파하고등학교신축공사목공인테리어현장이름이매우매우길어지는경우의현장명';
      final today = DateTime.now();
      final site = EmployerSiteMock(
        id: 's-long',
        siteName: longName,
        startDate: DateTime(today.year, today.month, today.day),
        endDate: DateTime(today.year, today.month, today.day + 6),
        rainbowIndex: 0,
        processes: [
          SiteProcessMock(
            id: 'p-long',
            name: '목공',
            startDate: DateTime(today.year, today.month, today.day),
            endDate: DateTime(today.year, today.month, today.day + 2),
            seniorHeadcount: 1,
          ),
        ],
      );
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
        const EmployerCalendarPage(),
        container: container,
        size: const Size(360, 900),
      );
      expect(tester.takeException(), isNull);

      // 카드를 펼쳐도 넘치지 않는다. (달력 아래 범례에도 같은 이름이 서므로 카드만 집습니다)
      final cardTitle = find.descendant(
        of: find.byType(EmployerSiteCard),
        matching: find.text(longName),
      );
      // 2026-12-19 — 카드 탭은 인력배치로 가므로 펼침은 카드의 화살표 버튼으로 합니다.
      await tester.tap(
        find.descendant(
          of: find.byType(EmployerSiteCard),
          matching: find.byKey(const ValueKey('site-expand-toggle')),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final title = tester.widget<Text>(cardTitle);
      expect(title.maxLines, 2);
      expect(title.overflow, TextOverflow.ellipsis);

      // 팔레트 머리글도 긴 이름으로 넘치지 않는다.
      final notifier = container.read(employerSitesProvider.notifier);
      notifier.beginNewSiteDraft(longName);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('공종 팔레트'), findsOneWidget);
    });

    testWidgets('같은 이름의 현장이 있으면 경고하고, [그래도 추가]를 눌러야 연다', (tester) async {
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(
              initialSites: [
                EmployerSiteMock(
                  id: 's-dup',
                  siteName: '중복 현장',
                  startDate: DateTime.now(),
                  endDate: DateTime.now().add(const Duration(days: 3)),
                  rainbowIndex: 0,
                ),
              ],
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      await pumpPage(
        tester,
        const EmployerCalendarPage(),
        container: container,
      );

      await tester.enterText(find.byType(TextField).first, '중복 현장');
      await tester.tap(find.text('추가'));
      await tester.pumpAndSettle();

      expect(find.text('같은 이름의 현장이 있습니다'), findsOneWidget);
      expect(find.textContaining('이미 등록되어 있습니다'), findsOneWidget);
      expect(container.read(employerSitesProvider).processSession, isNull);

      // 취소하면 팔레트가 열리지 않는다.
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(container.read(employerSitesProvider).processSession, isNull);

      // 다시 입력하고 [그래도 추가]를 누르면 팔레트가 열린다.
      await tester.enterText(find.byType(TextField).first, '중복 현장');
      await tester.tap(find.text('추가'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('duplicate-site-add')));
      await tester.pumpAndSettle();
      expect(container.read(employerSitesProvider).processSession, isNotNull);
      expect(
        container.read(employerSitesProvider).processSession!.siteName,
        '중복 현장',
      );
    });
  });

  // ── 1.2 팔레트 ──────────────────────────────────────────────────
  group('1.2 팔레트', () {
    testWidgets('칠한 날 막대에 공종명이 보이고, 다시 탭하면 해제된다', (tester) async {
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) =>
                EmployerSitesNotifier(initialSites: const <EmployerSiteMock>[]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await pumpPage(
        tester,
        const EmployerCalendarPage(),
        container: container,
        size: const Size(420, 2400),
      );

      await tester.enterText(find.byType(TextField).first, '팔레트 현장');
      await tester.tap(find.text('추가'));
      await tester.pumpAndSettle();

      // 공종 선택 후 날짜 칠하기
      await tester.tap(find.text('목공'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15').first);
      await tester.pumpAndSettle();

      final now = DateTime.now();
      final key15 = now.year * 10000 + now.month * 100 + 15;
      var session = container.read(employerSitesProvider).processSession!;
      expect(session.drafts['목공']!.dayKeys, contains(key15));

      // 달력 막대에 공종명 라벨이 붙는다.
      final paintBar = find.byKey(const ValueKey('paint-bar-목공'));
      expect(paintBar, findsWidgets);
      expect(
        find.descendant(of: paintBar.first, matching: find.text('목공')),
        findsOneWidget,
      );

      // 이미 칠한 날을 다시 탭하면 해제된다.
      await tester.tap(find.text('15').first);
      await tester.pumpAndSettle();
      session = container.read(employerSitesProvider).processSession!;
      expect(session.drafts['목공']!.dayKeys, isNot(contains(key15)));

      // 15·16을 칠한 뒤 15에서 16으로 드래그하면 둘 다 지워진다.
      await tester.tap(find.text('15').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('16').first);
      await tester.pumpAndSettle();
      session = container.read(employerSitesProvider).processSession!;
      expect(session.drafts['목공']!.dayKeys, hasLength(2));

      // 15에서 17 방향으로 끌면 지나가는 15·16이 지워진다.
      final from = tester.getCenter(find.text('15').first);
      final mid = tester.getCenter(find.text('16').first);
      final to = tester.getCenter(find.text('17').first);
      final gesture = await tester.startGesture(from);
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.moveTo(Offset((from.dx + mid.dx) / 2, from.dy));
      await tester.pump();
      await gesture.moveTo(mid);
      await tester.pump();
      await gesture.moveTo(to);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      session = container.read(employerSitesProvider).processSession!;
      expect(session.drafts['목공']!.dayKeys, isEmpty);
    });

    test('paintDayRemove는 칠한 날만 지우고 나머지는 그대로 둔다', () {
      final notifier = EmployerSitesNotifier(initialSites: const []);
      notifier.beginNewSiteDraft('지우기 현장');
      notifier.selectProcessToPaint('목공');
      notifier.paintDay(DateTime(2026, 12, 15));
      notifier.paintDay(DateTime(2026, 12, 16));

      notifier.paintDayRemove(DateTime(2026, 12, 15));
      notifier.paintDayRemove(DateTime(2026, 12, 20)); // 없는 날은 무시
      expect(notifier.state.processSession!.drafts['목공']!.dayKeys, {20261216});
    });
  });

  // ── 1.3 상세 설정 ───────────────────────────────────────────────
  group('1.3 상세 설정', () {
    test('notifier는 잘못된 인원·일당·자재비를 받지 않는다', () {
      final notifier = EmployerSitesNotifier(initialSites: const []);
      notifier.beginNewSiteDraft('검증 현장');
      notifier.selectProcessToPaint('목공');
      notifier.paintDay(DateTime(2026, 12, 15));

      notifier.updateDraftDetail(
        processName: '목공',
        senior: 1,
        seniorWageWon: 250000,
        materialCostWon: 1000000,
      );
      var draft = notifier.state.processSession!.drafts['목공']!;
      expect(draft.seniorWageWon, 250000);
      expect(draft.materialCostWon, 1000000);

      // 0·음수·비정상 숫자는 무시하고 기존 값을 지킨다.
      notifier.updateDraftDetail(
        processName: '목공',
        seniorWageWon: 0,
        midWageWon: -100,
        juniorWageWon: 99000000,
        materialCostWon: -1,
      );
      draft = notifier.state.processSession!.drafts['목공']!;
      expect(draft.seniorWageWon, 250000);
      expect(draft.midWageWon, 200000);
      expect(draft.juniorWageWon, 150000);
      expect(draft.materialCostWon, 1000000);

      // 인원은 0~99 정수로 제한된다.
      notifier.updateDraftDetail(processName: '목공', senior: 150, mid: -3);
      draft = notifier.state.processSession!.drafts['목공']!;
      expect(draft.seniorHeadcount, 99);
      expect(draft.midHeadcount, 0);
    });

    testWidgets('인력배치의 일당 칸도 빈값·범위 밖 입력을 인라인 오류로 막는다', (tester) async {
      // 2026-12-18 팀장 직접 검수 5·6·8: 일당·인원은 **인력배치 페이지**에서 고칩니다.
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(employerSitesProvider.notifier);
      notifier.beginNewSiteDraft('상세 현장');
      notifier.selectProcessToPaint('목공');
      notifier.paintDay(DateTime.now());
      notifier.updateDraftDetail(processName: '목공', senior: 1);
      final site = notifier.finishNewSiteDraft()!;
      final process = site.processes.single;

      await pumpPage(
        tester,
        SiteDispatchPage(siteId: site.id),
        container: container,
        size: const Size(420, 2600),
      );

      final wageField = find.byKey(const ValueKey('dispatch-wage-기공'));
      expect(wageField, findsOneWidget);
      // 처음 값은 공종 일당 25만원
      expect(find.text('25'), findsOneWidget);

      await tester.enterText(wageField, '');
      await tester.pumpAndSettle();
      expect(find.text('일당을 입력해 주세요.'), findsOneWidget);

      await tester.enterText(wageField, '1001');
      await tester.pumpAndSettle();
      expect(find.text('일당은 1만원 ~ 1,000만원까지 입력할 수 있습니다.'), findsOneWidget);

      var saved = container
          .read(employerSitesProvider)
          .siteById(site.id)!
          .processes
          .single;
      expect(saved.id, process.id);
      expect(saved.seniorWageWon, 250000);

      await tester.enterText(wageField, '30');
      await tester.pumpAndSettle();
      saved = container
          .read(employerSitesProvider)
          .siteById(site.id)!
          .processes
          .single;
      expect(saved.seniorWageWon, 300000);

      // +/− 버튼도 같은 값에 반영됩니다 (5만원 단위).
      await tester.tap(find.byKey(const ValueKey('wage-plus-기공')));
      await tester.pumpAndSettle();
      saved = container
          .read(employerSitesProvider)
          .siteById(site.id)!
          .processes
          .single;
      expect(saved.seniorWageWon, 350000);

      // 현장 카드 숫자(예산·품수·공종별 노무비)가 같은 값으로 다시 계산됩니다.
      final updated = container.read(employerSitesProvider).siteById(site.id)!;
      expect(
        updated.processes.fold<int>(0, (sum, p) => sum + p.totalCostWon),
        updated.budgetWon,
      );
      expect(updated.totalManDaysPlanned, 1);
      expect(
        updated.laborCostsByTrade.fold<int>(0, (sum, e) => sum + e.won),
        350000,
      );
      expect(updated.topTradeShares.single.trade, '목공');
      expect(updated.topTradeShares.single.percent, 100);
    });

    test('저장된 현장의 일당·자재비를 고치면 카드 숫자(예산·공종별 노무비)도 같이 맞는다', () {
      final notifier = EmployerSitesNotifier();
      final site = notifier.state.sites.first;
      final process = site.processes.first;

      notifier.updateProcessCosts(
        siteId: site.id,
        processId: process.id,
        seniorWageWon: 300000,
        materialCostWon: 500000,
      );
      var updated = notifier.state.siteById(site.id)!;
      expect(
        updated.budgetWon,
        updated.processes.fold<int>(0, (sum, p) => sum + p.totalCostWon),
      );
      expect(
        updated.laborCostsByTrade.fold<int>(0, (sum, e) => sum + e.won),
        updated.processes.fold<int>(0, (sum, p) => sum + p.laborCostWon),
      );

      // 잘못된 값은 무시한다.
      notifier.updateProcessCosts(
        siteId: site.id,
        processId: process.id,
        seniorWageWon: 0,
        materialCostWon: -5,
      );
      updated = notifier.state.siteById(site.id)!;
      final p = updated.processes.firstWhere((e) => e.id == process.id);
      expect(p.seniorWageWon, 300000);
      expect(p.materialCostWon, 500000);
    });
  });

  // ── 1.4 인력배치 품수 조정 [저장]/[취소] ─────────────────────────
  group('1.4 품수 조정 저장/취소', () {
    testWidgets('칩을 눌러도 장부는 그대로 — [저장]에만 반영, [취소]는 원복', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final site = container
          .read(employerSitesProvider)
          .sites
          .firstWhere((s) => s.processes.isNotEmpty);
      final process = site.processes.first;
      container
          .read(contractsProvider.notifier)
          .add(
            ContractMock(
              id: 'contract-save-cancel',
              jobId: 'job-save-cancel',
              siteId: site.id,
              workerName: '품수저장',
              workerPhone: '010-0000-0000',
              trade: process.name,
              startDate: DateTime(2026, 12, 14),
              endDate: DateTime(2026, 12, 16),
              dailyWage: 250000,
            ),
          );

      await pumpPage(
        tester,
        SiteDispatchPage(siteId: site.id),
        container: container,
        size: const Size(800, 1400),
      );

      await tester.scrollUntilVisible(
        find.text('품수저장'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('품수저장'));
      await tester.pumpAndSettle();
      expect(find.text('품수 조정 · 품수저장'), findsOneWidget);

      final ledger = container.read(poomLedgerProvider.notifier);
      final contract = container
          .read(contractsProvider)
          .firstWhere((c) => c.id == 'contract-save-cancel');

      // 0.5 선택 — 미리보기만 바뀌고 장부는 그대로다.
      await tester.tap(find.widgetWithText(ChoiceChip, '0.5'));
      await tester.pumpAndSettle();
      expect(find.text('12/14 품수: 0.5품'), findsOneWidget);
      expect(find.textContaining('합계 2.5품'), findsOneWidget);
      expect(find.textContaining('저장 전'), findsOneWidget);
      expect(ledger.poomFor(contract, DateTime(2026, 12, 14)), 1.0);
      expect(container.read(poomLedgerProvider).logs, isEmpty);

      await tester.tap(find.widgetWithText(ChoiceChip, '우천'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('poom-sheet-save')));
      await tester.pumpAndSettle();

      // 저장하면 장부·기록에 반영된다.
      expect(ledger.poomFor(contract, DateTime(2026, 12, 14)), 0.5);
      expect(ledger.totalPoom(contract), 2.5);
      final logs = container.read(poomLedgerProvider).logs;
      expect(logs, hasLength(1));
      expect(logs.single.reason, PoomReason.rain);
      expect(find.text('품수 조정 · 품수저장'), findsNothing);

      // 다시 열어 2.0으로 바꾼 뒤 [취소]하면 아무것도 바뀌지 않는다.
      await tester.tap(find.text('품수저장'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, '2'));
      await tester.pumpAndSettle();
      expect(find.textContaining('저장 전'), findsOneWidget);
      await tester.tap(find.byKey(const Key('poom-sheet-cancel')));
      await tester.pumpAndSettle();

      expect(ledger.poomFor(contract, DateTime(2026, 12, 14)), 0.5);
      expect(ledger.totalPoom(contract), 2.5);
      expect(container.read(poomLedgerProvider).logs, hasLength(1));
    });
  });

  // ── 1.5 전월/익월로 이어지는 달력 막대 ───────────────────────────
  group('1.5 달력 막대', () {
    testWidgets('전월에서 이어지는 막대는 이 달 범위(1일)부터 그려진다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // 11/25 ~ 12/5 — 12월 달력에서는 12/1~12/5만 그려야 한다.
      final cross = EmployerSiteMock(
        id: 's-cross',
        siteName: '전월 이어지는 현장',
        startDate: DateTime(2026, 11, 25),
        endDate: DateTime(2026, 12, 5),
        rainbowIndex: 0,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: EmployerMonthCalendar(
              focusedMonth: DateTime(2026, 12),
              selectedDate: DateTime(2026, 12, 1),
              sites: [cross],
              onSelectDate: (_) {},
              onShiftMonth: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bars = tester
          .widgetList<Positioned>(find.byType(Positioned))
          .where((p) => p.height == EmployerMonthCalendar.siteBarHeight)
          .toList();
      expect(bars, hasLength(1));

      // 첫 주(11/29 일 ~ 12/5 토)에서 12/1(화, 셋째 칸)부터 시작한다.
      final weekBox = tester.getRect(
        find.byKey(const ValueKey('week-bars')).first,
      );
      final cellW = weekBox.width / 7;
      final barBox = tester.getRect(
        find
            .byWidgetPredicate(
              (w) =>
                  w is Positioned &&
                  w.height == EmployerMonthCalendar.siteBarHeight,
            )
            .first,
      );
      expect(barBox.left, greaterThan(weekBox.left + cellW * 1.5));
      expect(barBox.left, lessThan(weekBox.left + cellW * 2.5));
      expect(barBox.width, lessThanOrEqualTo(cellW * 5 + 1));
    });

    testWidgets('월을 옮겨도 전월·익월 현장 막대가 사라지지 않는다', (tester) async {
      final now = DateTime.now();
      final cross = EmployerSiteMock(
        id: 's-cross-shift',
        siteName: '월 넘김 확인',
        startDate: DateTime(now.year, now.month - 1, 25),
        endDate: DateTime(now.year, now.month + 1, 5),
        rainbowIndex: 0,
      );
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(initialSites: [cross]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await pumpPage(
        tester,
        const EmployerCalendarPage(),
        container: container,
        size: const Size(420, 1400),
      );

      int barCount() => tester
          .widgetList<Positioned>(find.byType(Positioned))
          .where((p) => p.height == EmployerMonthCalendar.siteBarHeight)
          .length;

      expect(barCount(), greaterThan(0));
      // 다음 달(익월로 이어지는 부분)
      await tester.tap(find.byIcon(Icons.chevron_right).first);
      await tester.pumpAndSettle();
      expect(barCount(), greaterThan(0));
      // 이번 달로 돌아와 이전 달(전월로 이어지는 부분)
      await tester.tap(find.byIcon(Icons.chevron_left).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.chevron_left).first);
      await tester.pumpAndSettle();
      expect(barCount(), greaterThan(0));
    });
  });

  // ── 2.1 공고 등록 검증 ──────────────────────────────────────────
  group('2.1 공고 등록 필수 검증', () {
    JobRegistrationNotifier validNotifier() {
      final n = JobRegistrationNotifier();
      n.setSiteName('검증 현장');
      n.setTrade('목공');
      n.setAddress(region: '서울 강남', addressDetail: '상세주소');
      n.selectPayment('당일');
      return n;
    }

    test('필수 항목이 빠지면 무엇이 빠졌는지 이름으로 알려 준다', () {
      final n = validNotifier();
      expect(n.state.canSubmit, isTrue);

      n.setGradeWageManwon(SkillLevel.senior, 0);
      expect(n.state.missingLabels, contains('기공 일당'));
      expect(n.state.canSubmit, isFalse);
      n.setGradeWageManwon(SkillLevel.senior, 25);

      n.setEmployerName('');
      expect(n.state.missingLabels, contains('구인자 이름'));
      n.setEmployerName('홍길동');

      n.setEmployerPhone('');
      expect(n.state.missingLabels, contains('구인자 연락처'));
      n.setEmployerPhone('010-0000-0000');

      final start = n.state.workStartDate!;
      n.setWorkEndDate(start.subtract(const Duration(days: 1)));
      expect(n.state.missingLabels.any((m) => m.contains('근무 일정')), isTrue);
      n.setWorkEndDate(start);
      expect(n.state.canSubmit, isTrue);

      n.setWorkStartTime('17:00');
      n.setWorkEndTime('08:00');
      expect(n.state.missingLabels.any((m) => m.contains('근무 시간')), isTrue);
      n.setWorkStartTime('08:00');
      n.setWorkEndTime('17:00');
      expect(n.state.canSubmit, isTrue);

      // 지급 방식은 필수
      n.selectPayment('당일');
      final emptyPay = JobRegistrationNotifier();
      emptyPay.setSiteName('x');
      emptyPay.setTrade('목공');
      emptyPay.setAddress(region: '서울', addressDetail: 'a');
      expect(emptyPay.state.missingLabels, contains('지급 방식'));
    });

    testWidgets('누락 항목 안내가 보이고, 다 채우기 전에는 등록 버튼이 잠긴다', (tester) async {
      await pumpPage(
        tester,
        const JobRegistrationPage(),
        size: const Size(800, 1400),
      );

      expect(find.byKey(const Key('register-missing-list')), findsOneWidget);
      final missingText = allTexts(
        tester,
      ).firstWhere((t) => t.contains('필수 항목을 채워 주세요'));
      expect(missingText, contains('현장명'));
      expect(missingText, contains('공종'));
      expect(missingText, contains('현장 위치'));
      expect(missingText, contains('지급 방식'));

      final button = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, '구인 공고 등록하기'),
      );
      expect(button.onPressed, isNull);
    });
  });

  // ── 2.2 지원자 관리 전화 버튼 ────────────────────────────────────
  group('2.2 지원자 관리 전화', () {
    testWidgets('전화 앱을 열 수 없는 환경에서는 번호를 안내하고 복사한다', (tester) async {
      // 웹·테스트처럼 tel: 다이얼을 열 수 없는 환경 — launchUrl이 false를 돌려줍니다.
      final launcher = _UnavailableLauncher()..install();
      addTearDown(launcher.restore);
      final job = Mocks.jobPostings.first;
      final container = ProviderContainer(
        overrides: [
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(
              ref,
              initial: [
                JobApplication(
                  id: 'app-phone',
                  jobId: job.id,
                  workerName: '전화확인',
                  trade: job.tradeName,
                  techTier: '기공',
                  phone: '010-2222-3333',
                  appliedAt: DateTime.now(),
                  status: ApplicationStatus.applied,
                ),
              ],
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.binding.setSurfaceSize(const Size(800, 1400));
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

      final callButton = find.byTooltip('전화').first;
      await tester.ensureVisible(callButton);
      await tester.tap(callButton);
      await tester.pumpAndSettle();

      // 전화 앱을 열 수 없으면 번호가 담긴 안내 다이얼로그가 반드시 뜹니다.
      expect(find.byKey(const Key('tel-fallback-dialog')), findsOneWidget);
      expect(find.text('010-2222-3333'), findsOneWidget);

      // [번호 복사]를 누르면 복사하고 다이얼로그를 닫습니다.
      await tester.tap(find.byKey(const Key('tel-copy-number')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tel-fallback-dialog')), findsNothing);
    });
  });

  // ── 2.3 인맥 제안 필터 해제 ──────────────────────────────────────
  group('2.3 인맥 필터 다시 눌러 해제', () {
    testWidgets('선택한 등급·공종 필터를 다시 누르면 전체 보기로 돌아온다', (tester) async {
      await pumpPage(
        tester,
        const EmployerContactsPage(),
        size: const Size(900, 1500),
      );

      final ace = Mocks.directory.firstWhere(
        (c) => c.grade == DirectoryGrade.ace,
      );
      final normal = Mocks.directory.firstWhere(
        (c) => c.grade == DirectoryGrade.normal,
      );

      // 등급 C → 다시 누르면 해제되어 A 카드가 돌아온다.
      await tester.tap(find.byKey(const Key('contact-filter-C')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(Key('contact-card-${normal.workerId}')),
        findsOneWidget,
      );
      expect(find.byKey(Key('contact-card-${ace.workerId}')), findsNothing);

      await tester.tap(find.byKey(const Key('contact-filter-C')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('contact-card-${ace.workerId}')), findsOneWidget);
      expect(
        find.byKey(Key('contact-card-${normal.workerId}')),
        findsOneWidget,
      );

      // 공종 드롭다운 → 고르면 그 공종만, `전체 공종`을 고르면 다시 전부 보인다.
      final trade = Mocks.directory.first.tradeCode;
      final other = Mocks.directory.firstWhere((c) => c.tradeCode != trade);
      await tester.tap(find.byKey(const Key('contact-trade-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('contact-trade-$trade')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('contact-card-${other.workerId}')), findsNothing);
      await tester.tap(find.byKey(const Key('contact-trade-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('contact-trade-all')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('contact-card-${other.workerId}')), findsOneWidget);
    });
  });

  // ── 2.4 신고 상세 사유 ───────────────────────────────────────────
  group('2.4 신고 상세 사유', () {
    testWidgets('신고 다이얼로그에서 사유 3종과 상세 사유를 받아 접수한다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await pumpPage(
        tester,
        const JobBoardPage(),
        container: container,
        size: const Size(900, 1400),
      );

      final before = container.read(jobReportsProvider).length;
      // 내 공고에는 신고 메뉴가 없습니다 — 다른 업체 공고(`마포 주택 도장`)의 ⋯로 신고합니다.
      final otherSite = find.text('마포 주택 도장');
      await tester.scrollUntilVisible(
        otherSite,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final otherCard = find.ancestor(
        of: otherSite,
        matching: find.byType(JobCard),
      );
      await tester.tap(
        find.descendant(of: otherCard, matching: find.byIcon(Icons.more_horiz)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('허위 공고 신고'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.byKey(const Key('report-reason-허위 공고')), findsOneWidget);
      expect(find.byKey(const Key('report-reason-스팸 공고')), findsOneWidget);
      expect(find.byKey(const Key('report-reason-금전요구')), findsOneWidget);
      expect(find.byKey(const Key('report-detail-field')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('report-detail-field')),
        '현장 주소가 공고와 달라요',
      );
      await tester.pumpAndSettle();

      // 사유를 바꿔 고를 수도 있다.
      await tester.tap(find.byKey(const Key('report-reason-스팸 공고')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '신고 접수'));
      await tester.pumpAndSettle();

      final reports = container.read(jobReportsProvider);
      expect(reports, hasLength(before + 1));
      expect(reports.first.reason, '스팸 공고');
      expect(reports.first.detail, '현장 주소가 공고와 달라요');
      expect(find.textContaining('신고가 접수되었습니다'), findsOneWidget);

      // 관리자 신고 목록에도 상세 사유가 보인다.
      await pumpPage(
        tester,
        const AdminReportsTab(),
        container: container,
        size: const Size(900, 1500),
      );
      expect(find.textContaining('상세 현장 주소가 공고와 달라요'), findsOneWidget);
    });
  });

  // ── 3. 인맥 제외 C 일 보내기 차단 ────────────────────────────────
  group('3. 제외 C 일 보내기 차단', () {
    testWidgets('제외 C 카드·상세의 일 보내기가 꺼지고, 등급을 바꾸면 열린다', (tester) async {
      final container = await pumpPage(
        tester,
        const EmployerContactsPage(),
        size: const Size(900, 1500),
      );
      final normal = Mocks.directory.firstWhere(
        (c) => c.grade == DirectoryGrade.normal,
      );

      // 카드의 일 보내기 버튼이 비활성화되고 이유가 보인다.
      final cardButton = tester.widget<ElevatedButton>(
        find.byKey(Key('contact-propose-${normal.workerId}')),
      );
      expect(cardButton.onPressed, isNull);
      expect(
        find.byKey(Key('contact-excluded-note-${normal.workerId}')),
        findsOneWidget,
      );

      // 상세 시트에서도 꺼져 있다.
      await tester.tap(find.byKey(Key('contact-card-${normal.workerId}')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('contact-detail-excluded-note')),
        findsOneWidget,
      );
      final detailButton = tester.widget<ElevatedButton>(
        find.byKey(const Key('contact-detail-propose')),
      );
      expect(detailButton.onPressed, isNull);

      // 최우선 A로 바꾸면 일 보내기가 열리고 제안 시트가 뜬다.
      await tester.tap(find.byKey(const Key('grade-option-A')));
      await tester.pumpAndSettle();
      final enabled = tester.widget<ElevatedButton>(
        find.byKey(const Key('contact-detail-propose')),
      );
      expect(enabled.onPressed, isNotNull);

      await tester.tap(find.byKey(const Key('contact-detail-propose')));
      await tester.pumpAndSettle();
      // 2026-12-18 팀장 지시로 검수 35·36은 **보류** — 16efe67 동작 그대로
      // 새 비공개 공고로 보내는 시트가 뜨고, 고른 공고 상세·'비공개' 칩은 없습니다.
      expect(find.textContaining('새 비공개 공고로 일 보내기'), findsOneWidget);
      expect(find.byKey(const Key('propose-selected-detail')), findsNothing);
      expect(find.text('비공개'), findsNothing);
      expect(
        container.read(employerDirectoryProvider).byId(normal.workerId)!.grade,
        DirectoryGrade.ace,
      );
    });
  });

  // ── 4. My 메뉴 잘림·내부 문구 제거 ────────────────────────────────
  group('4. My 화면', () {
    testWidgets('360폭 My에서 메뉴가 잘리지 않고 데모·v1 문구가 없다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('My'),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final text in allTexts(tester)) {
        expect(text.contains('데모'), isFalse, reason: text);
        expect(text.contains('v1'), isFalse, reason: text);
      }

      final myScroll = find
          .descendant(
            of: find.byKey(const Key('my-scroll')),
            matching: find.byType(Scrollable),
          )
          .first;

      // 메뉴 이름과 설명이 위아래 두 줄 — 설명이 말줄임으로 잘리지 않는다.
      await tester.scrollUntilVisible(
        find.text('약관 · 개인정보'),
        200,
        scrollable: myScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('약관 · 개인정보'), findsOneWidget);
      expect(find.text('이용약관 · 처리방침 · 동의 내역'), findsOneWidget);
      final detail = tester.widget<Text>(find.text('이용약관 · 처리방침 · 동의 내역'));
      expect(detail.maxLines, 2);

      // 아래로 끝까지 내려도 데모·v1 문구가 없다.
      await tester.scrollUntilVisible(
        find.text('오더킹 0.1'),
        300,
        scrollable: myScroll,
      );
      await tester.pumpAndSettle();
      for (final text in allTexts(tester)) {
        expect(text.contains('데모'), isFalse, reason: text);
        expect(text.contains('v1'), isFalse, reason: text);
      }

      // 고객센터 안내에도 내부 문구가 없다.
      await tester.scrollUntilVisible(
        find.text('고객센터'),
        -200,
        scrollable: myScroll,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('고객센터'));
      await tester.pumpAndSettle();
      expect(
        find.text('오더킹 사용 중 궁금한 점이나 불편한 점을 아래 문의 이메일로 보내 주세요.'),
        findsOneWidget,
      );
      for (final text in allTexts(tester)) {
        expect(text.contains('v1'), isFalse, reason: text);
      }
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
    });

    testWidgets('설정·약관·안심서류 화면에 데모·DB 연결·v1 문구가 없다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await pumpPage(
        tester,
        const SettingsPage(),
        container: container,
        size: const Size(420, 1400),
      );
      for (final text in allTexts(tester)) {
        expect(text.contains('데모'), isFalse, reason: text);
        expect(text.contains('DB 연결'), isFalse, reason: text);
      }
      expect(find.text('0.1'), findsOneWidget);

      await pumpPage(
        tester,
        const TermsPage(),
        container: container,
        size: const Size(420, 2000),
      );
      for (final text in allTexts(tester)) {
        expect(text.contains('v1'), isFalse, reason: text);
        expect(text.contains('user_terms_agreements'), isFalse, reason: text);
      }

      await pumpPage(
        tester,
        const SafetyDocsPage(),
        container: container,
        size: const Size(420, 1400),
      );
      for (final text in allTexts(tester)) {
        expect(text.contains('v1'), isFalse, reason: text);
      }
    });
  });
}

/// tel: 다이얼을 열 수 없는 환경을 흉내 내는 가짜 런처 — launchUrl이 false.
class _UnavailableLauncher extends UrlLauncherPlatform {
  UrlLauncherPlatform? _previous;

  void install() {
    _previous = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = this;
  }

  void restore() {
    final previous = _previous;
    if (previous != null) UrlLauncherPlatform.instance = previous;
  }

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => false;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async => false;
}
