import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/applications/presentation/contract_document_page.dart';
import 'package:order_king/features/common/contacts/application/directory_providers.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/common/job_board/presentation/job_board_page.dart';
import 'package:order_king/features/employer/calendar/presentation/employer_calendar_page.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_site_card.dart';
import 'package:order_king/features/employer/contacts/presentation/employer_contacts_page.dart';
import 'package:order_king/features/employer/job_manage/presentation/applicant_management_page.dart';
import 'package:order_king/features/my/application/tax_export.dart';
import 'package:order_king/features/my/application/tax_export_provider.dart';
import 'package:order_king/features/my/presentation/tax_export_page.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/widgets/job_card.dart';
import 'package:order_king/shared/widgets/month_calendar_parts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-19 조민2(@jomin29) 피클 업체 모드 1차 검수 10건 회귀 테스트.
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
    AppMode mode = AppMode.order,
  }) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(modeProvider.notifier).setMode(mode);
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

  // ── 1. 업체 사실 숫자 — 품수 제거, 누적 구인 명 · 입금 완료 건 · 미지불 건 ──
  group('1. 업체 사실 숫자 v1.12.1 표기', () {
    test('헤드라인·항목·상세가 누적 구인 명 → 입금 완료 건 → 미지불 건이고 품수가 없다', () {
      const employer = NicknameBundleData(
        profileId: 'e1',
        nickname: '한빛소장',
        paidCompletedCount: 12,
        unpaidCount: 1,
        totalRecruitCount: 70,
      );
      expect(employer.headline, '누적 구인 70명 · 입금 완료 12건 · 미지불 1건');
      expect(employer.headlineFacts, ['누적 구인 70명', '입금 완료 12건', '미지불 1건']);
      expect(employer.factRows.map((r) => r.label).toList(), [
        '누적 구인 수',
        '입금 완료',
        '미지불',
      ]);
      expect(employer.factRows.map((r) => r.value).toList(), [
        '70명',
        '12건',
        '1건',
      ]);
      expect(employer.headline.contains('품'), isFalse);
      expect(Mocks.myEmployerBundle.headline, '누적 구인 92명 · 입금 완료 86건 · 미지불 0건');
    });

    testWidgets('구인 카드의 업체 사실 숫자에 옛 품수 표기가 없다', (tester) async {
      final job = Mocks.jobPostings.firstWhere((j) => j.id == 'job-1');
      await tester.binding.setSurfaceSize(const Size(420, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(
              body: SingleChildScrollView(
                child: JobCard(job: job, expanded: false, onToggle: () {}),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('누적 구인 92명'), findsOneWidget);
      expect(find.textContaining('입금 완료 86건'), findsOneWidget);
      expect(find.textContaining('총 구인'), findsNothing);
      expect(find.textContaining('총 체결'), findsNothing);
    });

    testWidgets('My 업체 평판 카드도 누적 구인·입금 완료·미지불로 보인다', (tester) async {
      await pumpApp(tester, size: const Size(420, 1400));
      await tester.tap(navLabel('My'));
      await tester.pumpAndSettle();
      final facts = find.byKey(const ValueKey('nickname-facts-emp-me'));
      expect(facts, findsOneWidget);
      expect(
        find.descendant(of: facts, matching: find.text('누적 구인 92명')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: facts, matching: find.text('입금 완료 86건')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: facts, matching: find.text('미지불 0건')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: facts, matching: find.textContaining('품')),
        findsNothing,
      );
    });
  });

  // ── 2. 계약 확정 문서 당사자 업체명 ──────────────────────────────
  group('2. 계약 확정 문서 당사자 업체명', () {
    testWidgets('site-2 배치 계약의 당사자 업체가 현장명이 아니라 회사명으로 나온다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.binding.setSurfaceSize(const Size(900, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const ContractDocumentPage(contractId: 'contract-place-2a'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final party = tester.widget<Text>(
        find.byKey(const Key('contract-doc-party')),
      );
      expect(party.data, '업체 봉담 인테리어 / 워커 욕실왕');
      expect(party.data, isNot(contains('분당 정자 오피스')));

      // 목업 데이터 자체도 회사명·대표 전화로 고쳐져 있다.
      final contract = container
          .read(contractsProvider)
          .firstWhere((c) => c.id == 'contract-place-2a');
      expect(contract.employerName, '봉담 인테리어');
      expect(contract.employerPhone, Mocks.myProfile.phone);
    });
  });

  // ── 3. 인맥 상세 시트 활동 이력 기본 기록 ──────────────────────────
  group('3. 인맥 활동 이력 빈 상태 보완', () {
    testWidgets('체결 9건 인맥(김성호 팀)의 시트에 기본 활동 이력이 보인다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(body: EmployerContactsPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final card = find.byKey(const Key('contact-card-team-w-1'));
      await tester.ensureVisible(card);
      await tester.tap(card);
      await tester.pumpAndSettle();

      expect(find.textContaining('체결 9건'), findsOneWidget);
      expect(find.text('아직 기록이 없습니다.'), findsNothing);
      expect(find.textContaining('일 제안 · 목공 팀'), findsOneWidget);
      expect(find.textContaining('인맥 등록 · 목공 기공'), findsOneWidget);
      expect(find.textContaining('분류 변경 · 예비 → 최우선'), findsOneWidget);
    });

    test('초기 목업 인맥 전원에게 기본 활동 이력이 연결된다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final state = container.read(employerDirectoryProvider);
      for (final c in state.contacts) {
        expect(
          state.eventsFor(c.workerId),
          isNotEmpty,
          reason: '${c.nickname} 기본 이력',
        );
      }
    });
  });

  // ── 4. CSV 미리보기 ☒(\\r) 깨짐 ────────────────────────────────────
  group('4. 세무 내보내기 CSV 미리보기', () {
    test('미리보기는 \\r 없이 LF만 쓰고 실제 CSV(복사·저장용)는 CRLF를 유지한다', () {
      final rows = [
        TaxLedgerRow(
          date: DateTime(2026, 12, 18),
          siteName: '봉담 다가구주택 목공',
          trade: '목공',
          workerName: '김성호',
          poom: 1,
          amountWon: 260000,
          status: '입금 확인',
        ),
      ];
      final csv = buildTaxLedgerCsv(rows);
      final preview = buildTaxLedgerCsvPreview(rows);
      expect(csv, contains('\r\n'));
      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(preview.contains('\r'), isFalse);
      expect(preview.contains('\uFEFF'), isFalse);
      expect(preview, contains('\n'));
      expect('\uFEFF${preview.replaceAll('\n', '\r\n')}', csv);
      final lines = preview.split('\n');
      expect(lines.first, '날짜,현장,공종,워커,품수,금액(원),입금 확인');
      expect(lines[1], endsWith(',입금 확인'));
    });

    testWidgets('CSV 미리보기 위젯 데이터에 \\r이 없다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(taxExportConsentProvider.notifier).agree();
      await tester.binding.setSurfaceSize(const Size(900, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(theme: AppTheme.dark, home: const TaxExportPage()),
        ),
      );
      await tester.pumpAndSettle();

      final toggle = find.byKey(const Key('tax-export-toggle-csv'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      final previewLines = tester
          .widgetList<SelectableText>(
            find.descendant(
              of: find.byKey(const Key('tax-export-csv-preview')),
              matching: find.byType(SelectableText),
            ),
          )
          .map((w) => w.data ?? '')
          .toList();
      expect(previewLines.length, greaterThan(1));
      final text = previewLines.join('\n');
      expect(text.contains('\r'), isFalse);
      expect(text.contains('\uFEFF'), isFalse);
      expect(previewLines.first, '날짜,현장,공종,워커,품수,금액(원),입금 확인');
      expect(previewLines[1], endsWith('입금 대기'));
    });
  });

  // ── 5·9. 현장 카드 배치 줄 1명 표기 · 인력배치 합계 줄바꿈 ─────────
  group('5·9. 현장 카드 — 1명 표기와 인력배치 합계 줄바꿈', () {
    testWidgets('360px 봉담 카드 — 팀원 배치 1명 표기, 인력배치 합계는 말줄임 없이 전체', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(360, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(body: EmployerCalendarPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final title = find.descendant(
        of: find.byType(EmployerSiteCard),
        matching: find.text('봉담 다가구주택 목공'),
      );
      expect(title, findsWidgets);
      await tester.ensureVisible(title.first);
      await tester.pumpAndSettle();
      final card = find.ancestor(
        of: title.first,
        matching: find.byType(EmployerSiteCard),
      );

      final placed = find.descendant(
        of: card,
        matching: find.textContaining('배치 ·'),
      );
      expect(placed, findsOneWidget);
      final placedText = tester.widget<Text>(placed).data!;
      expect(placedText, contains('기공 팀원 2명'));
      expect(placedText, contains('준공 팀원 1명'));
      expect(placedText, contains('초공 팀원 1명'));

      final summary = find.descendant(
        of: card,
        matching: find.byKey(const ValueKey('site-dispatch-summary')),
      );
      expect(summary, findsOneWidget);
      // 등급 항목마다 하나의 Text(Wrap 자식) — 단어 중간이 아니라 항목 사이에서 줄이 바뀝니다.
      final summaryWrap = tester.widget<Wrap>(summary);
      final itemTexts = summaryWrap.children.whereType<Text>().toList();
      expect(itemTexts.length, greaterThanOrEqualTo(4), reason: '제목 + 등급 항목 3개');
      for (final item in itemTexts) {
        expect(item.maxLines, isNull);
        expect(item.overflow, isNot(TextOverflow.ellipsis));
      }
      final plain = itemTexts.map((t) => t.data ?? '').join(' ');
      expect(plain, contains('기공 2명 26만'));
      expect(plain, contains('준공 1명 24만'));
      expect(plain, contains('초공 1명 20만'));
      // '초공 1명 20만' 한 항목이 통째로 들어 있는 Text가 따로 있다 — `초` / `공 1명 20만`처럼 쪼개지지 않음
      expect(
        itemTexts.where((t) => (t.data ?? '').contains('초공 1명 20만')),
        isNotEmpty,
      );
      expect(tester.takeException(), isNull);
    });
  });

  // ── 6. 등급 불일치 채용 확인 경고 팝업 ────────────────────────────
  group('6. 등급 불일치 채용 확인 경고', () {
    JobPostingMock singleGradeJob() {
      final now = DateTime.now();
      return JobPostingMock(
        id: 'job-mismatch',
        siteName: '등급 확인 현장',
        tradeName: '목공',
        region: '화성 봉담',
        skillLevel: SkillLevel.senior,
        headcount: 1,
        dailyWage: 250000,
        workStartDate: now.add(const Duration(days: 1)),
        workEndDate: now.add(const Duration(days: 2)),
        description: '',
        equipmentNeeded: const [],
        employer: Mocks.myEmployerBundle,
      );
    }

    JobApplication mismatchApplication() => JobApplication(
      id: 'app-mismatch',
      jobId: 'job-mismatch',
      workerName: '준공지원자',
      trade: '목공',
      techTier: '준공',
      phone: '010-1111-2222',
      appliedAt: DateTime.now(),
      status: ApplicationStatus.applied,
    );

    test('확인 없이는 채용되지 않고, allowGradeMismatch로만 채용된다', () {
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(
              initialJobs: [singleGradeJob()],
              persist: false,
            ),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(
              ref,
              initial: [mismatchApplication()],
              persist: false,
            ),
          ),
          contractsProvider.overrideWith(
            (ref) => ContractsNotifier(ref, persist: false),
          ),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(applicationsProvider.notifier);
      final job = container.read(jobBoardJobsProvider).first;
      final contractsBefore = container.read(contractsProvider).length;
      expect(notifier.isHireGradeMismatch(job, '준공'), isTrue);
      expect(notifier.hire('app-mismatch'), HireOutcome.gradeNotRecruited);
      expect(container.read(contractsProvider).length, contractsBefore);

      expect(
        notifier.hire('app-mismatch', allowGradeMismatch: true),
        HireOutcome.hired,
      );
      final contracts = container.read(contractsProvider);
      expect(contracts.length, contractsBefore + 1);
      final contract = contracts.firstWhere(
        (c) => c.id == 'contract-app-mismatch',
      );
      expect(contract.techTier, '준공');
      expect(contract.gradeComposition, {'준공': 1});
    });

    testWidgets('채용을 누르면 경고 다이얼로그가 뜨고, 확인해야 채용된다', (tester) async {
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(
              initialJobs: [singleGradeJob()],
              persist: false,
            ),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(
              ref,
              initial: [mismatchApplication()],
              persist: false,
            ),
          ),
          contractsProvider.overrideWith(
            (ref) => ContractsNotifier(ref, persist: false),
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
            home: const ApplicantManagementPage(jobId: 'job-mismatch'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final contractsBefore = container.read(contractsProvider).length;
      await tester.tap(find.widgetWithText(ElevatedButton, '채용'));
      await tester.pumpAndSettle();
      expect(
        find.text('모집 등급(기공)과 다른 등급(준공) 지원자입니다. 그래도 채용할까요?'),
        findsOneWidget,
      );
      // 취소하면 그대로 지원 상태입니다.
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(
        container.read(applicationsProvider).single.status,
        ApplicationStatus.applied,
      );
      expect(container.read(contractsProvider).length, contractsBefore);

      // 다시 채용 → 확인 → 채용 확정 + 계약 배치
      await tester.tap(find.widgetWithText(ElevatedButton, '채용'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('grade-mismatch-hire-confirm')));
      await tester.pumpAndSettle();
      expect(
        container.read(applicationsProvider).single.status,
        ApplicationStatus.hired,
      );
      expect(container.read(contractsProvider).length, contractsBefore + 1);
    });
  });

  // ── 7. 360px 구인 탭 필터바 오른쪽 잘림 ────────────────────────────
  group('7. 360px 구인 탭 필터바', () {
    testWidgets('모든 필터 칩이 360px 안에 온전히 보이고 누를 수 있다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.binding.setSurfaceSize(const Size(360, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(body: JobBoardPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 가로 스크롤 대신 줄바꿈(Wrap)입니다.
      expect(
        find.descendant(
          of: find.byKey(const Key('job-filter-bar')),
          matching: find.byType(SingleChildScrollView),
        ),
        findsNothing,
      );
      final keys = [
        'grade-check-초공',
        'grade-check-준공',
        'grade-check-기공',
        'team-only-check',
      ];
      for (final k in keys) {
        final finder = find.byKey(Key(k));
        expect(finder, findsOneWidget, reason: k);
        final rect = tester.getRect(finder);
        expect(rect.left, greaterThanOrEqualTo(0), reason: '$k 왼쪽');
        expect(rect.right, lessThanOrEqualTo(360), reason: '$k 오른쪽 잘림 없음');
        expect(finder.hitTestable(), findsOneWidget, reason: '$k 누를 수 있음');
      }
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('team-only-check')));
      await tester.pumpAndSettle();
      expect(container.read(jobBoardFilterProvider).teamOnly, isTrue);
    });
  });

  // ── 8. 360px 달력 좁은 막대 글자 말줄임 ───────────────────────────
  group('8. 좁은 막대 글자 말줄임', () {
    testWidgets('분당 정자 오피스 막대는 Text ellipsis로 줄이고 막대 밖으로 넘치지 않는다', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 44,
                child: MonthBar(
                  color: SiteColorPalette.at(0),
                  label: '분당 정자 오피스',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final label = find.text('분당 정자 오피스');
      expect(label, findsOneWidget);
      final text = tester.widget<Text>(label);
      expect(text.maxLines, 1);
      expect(text.softWrap, isFalse);
      expect(text.overflow, TextOverflow.ellipsis);
      expect(tester.getRect(label).width, lessThanOrEqualTo(44));
      expect(tester.takeException(), isNull);
    });
  });

  // ── 10. 360px 구인 탭 FAB가 하단 카드 가림 ─────────────────────────
  group('10. 구인 탭 FAB 하단 여백', () {
    testWidgets('360px 구인 탭 목록 하단 패딩이 92dp 이상이다', (tester) async {
      await pumpApp(tester, size: const Size(360, 800));
      await tester.tap(navLabel('구인'));
      await tester.pumpAndSettle();

      expect(find.text('구인공고 추가'), findsOneWidget);
      final list = tester.widget<ListView>(
        find.byKey(const ValueKey('job-board-list')),
      );
      final padding = list.padding as EdgeInsets;
      expect(
        padding.bottom,
        greaterThanOrEqualTo(92),
        reason: 'FAB가 하단 카드 텍스트를 덮지 않게 여유를 둔다',
      );
      // 목록 뷰포트 자체가 FAB 위에서 끝나 어떤 스크롤 위치에서도 가리지 않는다.
      final listRect = tester.getRect(
        find.byKey(const ValueKey('job-board-list')),
      );
      final fabRect = tester.getRect(find.byType(FloatingActionButton));
      expect(
        listRect.bottom,
        lessThanOrEqualTo(fabRect.top),
        reason:
            '목록 아래 FAB 자리 띠 (list ${listRect.bottom} <= fab ${fabRect.top})',
      );
    });
  });
}
