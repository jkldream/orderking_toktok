import 'package:flutter/material.dart';
import 'package:order_king/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/contacts/application/directory_providers.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/admin/presentation/admin_page.dart';
import 'package:order_king/features/employer/contacts/presentation/employer_contacts_page.dart';
import 'package:order_king/features/employer/job_manage/presentation/applicant_management_page.dart';
import 'package:order_king/features/my/application/nickname_change_provider.dart';
import 'package:order_king/features/my/application/tax_export.dart';
import 'package:order_king/features/my/application/tax_export_provider.dart';
import 'package:order_king/features/my/application/withdrawal_provider.dart';
import 'package:order_king/features/my/presentation/withdraw_page.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/widgets/nickname_bundle.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 업체 인맥(A/B/C) · 닉네임 덩어리 사실 숫자 · My(세무/약관/탈퇴) · 관리자 신고 목록.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  Finder navLabel(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  Future<ProviderContainer> pumpPage(WidgetTester tester, Widget page) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.binding.setSurfaceSize(const Size(900, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: AppTheme.dark, home: Scaffold(body: page)),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  // ── 1. 닉네임 덩어리 — 별점 없이 사실 숫자 (스펙 1.9) ─────────────
  group('1. 닉네임 덩어리는 사실 숫자만', () {
    test('업체·기술자 항목이 스펙 1.9와 같고 별점 필드가 없다', () {
      const employer = NicknameBundleData(
        profileId: 'e1',
        nickname: '한빛소장',
        paidCompletedCount: 12,
        unpaidCount: 1,
        totalRecruitCount: 70,
      );
      // 스펙 v1.12.1 1.9·2.2 (2026-12-19 조민2 검수 1):
      // 품수 표기를 빼고 누적 구인 N명 → 입금 완료 N건 → 미지불 N건으로 통일.
      expect(employer.headline, '누적 구인 70명 · 입금 완료 12건 · 미지불 1건');
      expect(
        employer.factRows.map((r) => r.label).toList(),
        ['누적 구인 수', '입금 완료', '미지불'],
      );
      expect(
        employer.factRows.map((r) => r.value).toList(),
        ['70명', '12건', '1건'],
      );
      expect(employer.headlineFacts.any((f) => f.contains('품')), isFalse);

      const worker = NicknameBundleData(
        profileId: 'w1',
        nickname: '성실한목수',
        role: BundleRole.worker,
        contractCount: 14,
        cancelCount: 1,
        rehireCount: 13,
      );
      expect(worker.headline, '체결 14건 · 취소 1건 · 재고용 13건');
      expect(
        worker.factRows.map((r) => r.label).toList(),
        ['체결', '취소 (최근 1년)', '재고용'],
      );
    });

    testWidgets('카드에는 별점이 없고, 터치하면 상세 팝오버가 열린다', (tester) async {
      final now = DateTime.now();
      await pumpPage(
        tester,
        Center(
          child: NicknameBundle(
            data: NicknameBundleData(
              profileId: 'w-demo',
              nickname: '성실한목수',
              role: BundleRole.worker,
              contractCount: 14,
              cancelCount: 1,
              rehireCount: 13,
              monthAvailability: [
                ScheduleDayMark(date: DateTime(now.year, now.month, 3), isAvailable: false),
                ScheduleDayMark(date: DateTime(now.year, now.month, 4), isAvailable: true),
              ],
            ),
          ),
        ),
      );

      // 사실 숫자는 항목별로 그려집니다 — 좁은 폭에서 중간이 잘리지 않게 (검수 3.1-1).
      for (final fact in ['체결 14건', '취소 1건', '재고용 13건']) {
        expect(find.text(fact), findsOneWidget, reason: fact);
      }
      expect(find.textContaining('★'), findsNothing);
      expect(find.textContaining('평점'), findsNothing);

      await tester.tap(find.byKey(const Key('nickname-bundle-w-demo')));
      await tester.pumpAndSettle();
      expect(find.text('사실 숫자만 보여 줍니다 · 별점 없음'), findsOneWidget);
      // 달력 제목에 **연월**이 함께 찍힙니다 (구름이 추가 검수 11).
      expect(find.textContaining('년 '), findsWidgets);
      expect(find.textContaining('월 일정'), findsOneWidget);
      expect(find.text('일정 내용은 보이지 않고, 일정이 있는 날과 비어 있는 날만 보여 줍니다.'), findsOneWidget);
      expect(find.text('체결'), findsOneWidget);
      expect(find.text('재고용'), findsOneWidget);
    });
  });

  // ── 2. 인맥 A/B/C 분류·메모·활동 이력 (스펙 1.8·2.3) ─────────────
  group('2. 인맥 장부 A/B/C', () {
    test('등급을 바꾸면 worker_directory_events가 쌓이고 기본 정렬은 A→B→C', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(employerDirectoryProvider.notifier);
      final contacts = container.read(employerDirectoryProvider).contacts;
      final target = contacts.firstWhere((c) => c.grade == DirectoryGrade.ace);

      final seededCount = container
          .read(employerDirectoryProvider)
          .eventsFor(target.workerId)
          .length;
      expect(
        seededCount,
        greaterThan(0),
        reason: '초기 목업 인맥에도 기본 활동 이력',
      );
      expect(notifier.setGrade(target.workerId, DirectoryGrade.normal), isTrue);
      final after = container.read(employerDirectoryProvider);
      expect(after.byId(target.workerId)!.grade, DirectoryGrade.normal);
      final events = after.eventsFor(target.workerId);
      expect(events, hasLength(seededCount + 1));
      expect(events.first.type, DirectoryEventType.gradeChanged);
      // 2026-12-18 팀장 직접 검수 32: 장부 표시에 A/B/C를 쓰지 않습니다.
      expect(events.first.summary, contains('최우선 → 제외'));
      expect(events.first.summary.contains('A'), isFalse);
      expect(events.first.summary.contains('C'), isFalse);

      // 같은 등급을 다시 고르면 이력이 늘지 않는다.
      expect(notifier.setGrade(target.workerId, DirectoryGrade.normal), isFalse);
      expect(
        container.read(employerDirectoryProvider).eventsFor(target.workerId),
        hasLength(seededCount + 1),
      );

      // 메모 저장도 이력으로 남는다.
      expect(notifier.setMemo(target.workerId, '중문 단독 가능'), isTrue);
      expect(
        container.read(employerDirectoryProvider).eventsFor(target.workerId).first.type,
        DirectoryEventType.memoChanged,
      );

      final codes = contacts.map((c) => c.grade.code).toSet();
      expect(codes.every((c) => ['A', 'B', 'C'].contains(c)), isTrue);
    });

    testWidgets('인맥 화면 — 분류·공종 필터, 일 보내기로 비공개 공고가 만들어지고 게시판엔 안 보인다', (tester) async {
      final container = await pumpPage(tester, const EmployerContactsPage());

      // 기본 정렬 A→B→C : 첫 카드가 최우선 인맥
      final aceContact = Mocks.directory.firstWhere((c) => c.grade == DirectoryGrade.ace);
      expect(find.byKey(Key('contact-card-${aceContact.workerId}')), findsOneWidget);
      // 2026-12-18 팀장 직접 검수 32: A/B/C 글자는 화면에 쓰지 않습니다.
      expect(find.textContaining('최우선'), findsWidgets);
      expect(find.textContaining('최우선 A'), findsNothing);

      // 분류 필터 C — 제외 인맥만 남는다
      await tester.tap(find.byKey(const Key('contact-filter-C')));
      await tester.pumpAndSettle();
      final normal = Mocks.directory.firstWhere((c) => c.grade == DirectoryGrade.normal);
      expect(find.byKey(Key('contact-card-${normal.workerId}')), findsOneWidget);
      expect(find.byKey(Key('contact-card-${aceContact.workerId}')), findsNothing);

      await tester.tap(find.byKey(const Key('contact-filter-all')));
      await tester.pumpAndSettle();

      // 이 공종의 공고(공개)를 하나 준비합니다 — 인맥 장부의 '공고에서 고르기' 목록에 뜹니다.
      final notifier = container.read(jobBoardJobsProvider.notifier);
      final now = DateTime.now();
      final openJob = JobPostingMock(
        id: 'job-open-test',
        siteName: '인맥 공개 현장',
        tradeName: aceContact.tradeCode,
        region: '경기 화성',
        skillLevel: SkillLevel.senior,
        headcount: 2,
        dailyWage: 250000,
        workStartDate: now.add(const Duration(days: 1)),
        workEndDate: now.add(const Duration(days: 3)),
        description: '게시판에 올라간 공고',
        equipmentNeeded: const [],
        employer: Mocks.employers.first,
      );
      notifier.addJob(openJob);
      await tester.pumpAndSettle();

      // 일 보내기 — 2026-12-18 팀장 지시로 35·36은 **보류**입니다.
      // 비공개 공고 자동 생성(16efe67 동작)이 그대로 살아 있습니다 (스펙 1.2·1.8).
      final beforeJobs = container.read(jobBoardJobsProvider).length;
      await tester.tap(find.byKey(Key('contact-propose-${aceContact.workerId }')));
      await tester.pumpAndSettle();
      expect(find.textContaining('새 비공개 공고로 일 보내기'), findsOneWidget);
      expect(find.textContaining('당일'), findsWidgets); // 지급 방식 기본값
      // 고른 공고 상세와 '비공개' 칩은 두지 않습니다(보류).
      expect(find.byKey(const Key('propose-selected-detail')), findsNothing);
      expect(find.text('비공개'), findsNothing);

      await tester.tap(find.byKey(const Key('propose-submit')));
      await tester.pumpAndSettle();

      final jobs = container.read(jobBoardJobsProvider);
      expect(jobs.length, beforeJobs + 1);
      expect(jobs.first.isPrivate, isTrue);
      expect(
        container.read(applicationsProvider).any((a) => a.fromNetwork && a.workerName == aceContact.nickname),
        isTrue,
      );
      // 비공개 공고는 게시판 목록에 뜨지 않는다.
      expect(
        container.read(filteredJobsProvider).any((j) => j.id == jobs.first.id),
        isFalse,
      );
      // 인맥 활동 이력에 일 제안이 남는다.
      expect(
        container.read(employerDirectoryProvider).eventsFor(aceContact.workerId).first.type,
        DirectoryEventType.proposalSent,
      );
    });
  });

  // ── 3. 제외 C 재지원 경고 (스펙 1.8·2.3) ─────────────────────────
  group('3. 제외 C 재지원 경고', () {
    testWidgets('지원자 목록에서 제외 C 기술자에게 빨간 경고가 붙는다', (tester) async {
      final excluded = Mocks.directory.firstWhere((c) => c.grade == DirectoryGrade.normal);
      final job = Mocks.jobPostings.first;
      final container = ProviderContainer(
        overrides: [
          // 이 공고에 제외 C 기술자가 (인맥 제안이 아닌 일반 지원으로) 들어온 상태
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(
              ref,
              initial: [
                JobApplication(
                  id: 'app-excluded',
                  jobId: job.id,
                  workerName: excluded.nickname,
                  trade: excluded.tradeCode,
                  techTier: excluded.techTier,
                  phone: excluded.phone,
                  appliedAt: DateTime.now(),
                  status: ApplicationStatus.applied,
                ),
              ],
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.binding.setSurfaceSize(const Size(900, 1400));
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

      expect(find.text('제외 등록 워커입니다 · 재지원 경고'), findsWidgets);
      // 스펙 2.3 (검수 32): 화면에는 A/B/C 글자를 쓰지 않고 한글 표기만 씁니다.
      expect(find.textContaining('제외 C'), findsNothing);
    });
  });

  // ── 4. 세무 내보내기 (스펙 2.4.1·3.2·4.5) ─────────────────────────
  group('4. 세무 내보내기', () {
    test('정산 장부는 날짜·현장·품수·금액·확인 상태만 담고 CSV 머리글을 쓴다', () {
      final contracts = <ContractMock>[
        ContractMock(
          id: 'c1',
          jobId: '',
          siteId: 'site-w1',
          workerName: Mocks.myProfile.nickname,
          workerPhone: '010-0000-0000',
          trade: '목공',
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 2),
          dailyWage: 260000,
          employerName: '대성인테리어',
          workDays: {DateTime(2026, 12, 1): 1.0, DateTime(2026, 12, 2): 0.5},
          paidConfirmedAt: {DateTime(2026, 12, 1): DateTime(2026, 12, 1, 19)},
        ),
      ];
      final rows = buildTaxLedger(
        contracts: contracts,
        sites: const <EmployerSiteMock>[],
        workerSide: true,
        today: DateTime(2026, 12, 3),
      );
      expect(rows, hasLength(2));
      expect(rows.first.dateLabel, '2026-12-01');
      expect(rows.first.siteName, '대성인테리어');
      expect(rows.first.status, LedgerStatus.confirmed.label);
      expect(rows.last.amountWon, 130000);
      expect(rows.last.status, LedgerStatus.due.label);
      expect(ledgerTotalPoom(rows), 1.5);
      expect(ledgerTotalWon(rows), 390000);

      final csv = buildTaxLedgerCsv(rows);
      expect(csv.startsWith('\uFEFF날짜,현장,공종,워커,품수,금액(원),입금 확인'), isTrue);
      expect(csv, contains('2026-12-02,대성인테리어,목공,봉담 목수,0.5,130000,입금 대기'));
      // 서류 이미지·계좌 정보 같은 항목은 들어가지 않는다.
      expect(csv, isNot(contains('신분증')));
      expect(csv, isNot(contains('통장')));
    });

    test('동의를 하면 그 시각이 기록되고 다시 동의해도 시각은 그대로다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(taxExportConsentProvider.notifier);
      expect(container.read(taxExportConsentProvider).agreed, isFalse);
      final first = notifier.agree();
      expect(container.read(taxExportConsentProvider).agreed, isTrue);
      final second = notifier.agree();
      expect(second, first);
    });
  });

  // ── 5. 탈퇴·개인정보 파기 (스펙 1.14) ─────────────────────────────
  group('5. 회원 탈퇴', () {
    test('진행 중 계약·미지불 정산이 있으면 탈퇴가 보류된다', () {
      final contracts = <ContractMock>[
        ContractMock(
          id: 'ongoing',
          jobId: '',
          siteId: 'site-w2',
          workerName: Mocks.myProfile.nickname,
          workerPhone: '010-0000-0000',
          trade: '목공',
          startDate: DateTime(2026, 12, 10),
          endDate: DateTime(2026, 12, 20),
          dailyWage: 260000,
        ),
        ContractMock(
          id: 'unpaid',
          jobId: '',
          siteId: 'site-w3',
          workerName: Mocks.myProfile.nickname,
          workerPhone: '010-0000-0000',
          trade: '문틀·중문',
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 2),
          dailyWage: 260000,
        ),
      ];
      final blockers = withdrawalBlockers(
        contracts: contracts,
        sites: const <EmployerSiteMock>[],
        workerSide: true,
        today: DateTime(2026, 12, 5),
      );
      expect(blockers, hasLength(2));
      expect(blockers[0].reason, contains('진행 중'));
      expect(blockers[1].reason, contains('미지불 정산'));

      // 모든 날을 확인하면 보류가 풀린다.
      final cleared = [
        contracts[1].copyWith(
          paidConfirmedAt: {
            DateTime(2026, 12, 1): DateTime(2026, 12, 1, 19),
            DateTime(2026, 12, 2): DateTime(2026, 12, 2, 19),
          },
          paymentSentMethod: '당일',
          paymentSentAt: DateTime(2026, 12, 2, 20),
        ),
      ];
      expect(
        withdrawalBlockers(
          contracts: cleared,
          sites: const <EmployerSiteMock>[],
          workerSide: true,
          today: DateTime(2026, 12, 5),
        ),
        isEmpty,
      );
    });

    test('탈퇴하면 일방향 해시만 남고, 30일 제한·1년 승계·해시 파기가 동작한다', () {
      final withdrawAt = DateTime(2026, 12, 17, 9);
      // 탈퇴 시각을 고정합니다 — 실행 날짜에 따라 '30일' 경계가 흔들리지 않게.
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = WithdrawalNotifier(clock: () => withdrawAt);
      final record = notifier.withdraw(
        phone: '010-1234-5678',
        mistakeCount: 2,
      );

      // 원본 번호 대신 해시만 남는다.
      expect(record.phoneHash, hashPhoneOneWay('010-1234-5678'));
      expect(record.phoneHash, isNot(contains('010-1234-5678')));
      expect(record.phoneHash.length, 64);

      expect(
        notifier.isRejoinBlocked('01012345678', now: withdrawAt.add(const Duration(days: 29))),
        isTrue,
      );
      expect(
        notifier.isRejoinBlocked('01012345678', now: withdrawAt.add(const Duration(days: 31))),
        isFalse,
      );

      // 1년 이내 재가입 → 실수 이력(취소·노쇼) 승계
      expect(
        notifier.inheritedMistakes('010-1234-5678', now: withdrawAt.add(const Duration(days: 300))),
        2,
      );
      // 1년 경과 → 해시 자동 파기
      expect(
        notifier.inheritedMistakes('010-1234-5678', now: withdrawAt.add(const Duration(days: 366))),
        0,
      );
      expect(container.read(withdrawalProvider).records, isEmpty);
    });

    testWidgets('탈퇴 화면 — 진행 중 계약이 있으면 탈퇴 버튼이 잠긴다', (tester) async {
      await pumpPage(tester, const WithdrawPage());
      expect(find.text('회원 탈퇴 전에 확인해 주세요'), findsOneWidget);
      final blocked = find.byKey(const Key('withdraw-blockers'));
      if (blocked.evaluate().isNotEmpty) {
        final button = tester.widget<ElevatedButton>(find.byKey(const Key('withdraw-submit')));
        expect(button.onPressed, isNull);
      } else {
        expect(find.textContaining('탈퇴할 수 있는 상태입니다'), findsOneWidget);
      }
      expect(find.textContaining('30일'), findsWidgets);
      expect(find.textContaining('일방향 해시'), findsOneWidget);
    });
  });

  // ── 6. 닉네임 30일 내 1회 (스펙 0.2) ─────────────────────────────
  group('6. 닉네임 변경 제한', () {
    test('가입 30일 안에 한 번만, 두 번째부터는 막힌다', () {
      final joined = DateTime(2026, 12, 1);
      final notifier = NicknameChangeNotifier(joinedAt: joined);
      expect(NicknameChangeState.warning, '가입 후 30일 내 1회만 변경 가능');
      expect(notifier.state.remainingChanges, 1);
      expect(notifier.requestChange(joined.add(const Duration(days: 5))), isTrue);
      expect(notifier.state.remainingChanges, 0);
      expect(notifier.requestChange(joined.add(const Duration(days: 6))), isFalse);
    });

    test('30일이 지나면 한 번도 안 바꿨더라도 막힌다', () {
      final joined = DateTime(2026, 12, 1);
      final notifier = NicknameChangeNotifier(joinedAt: joined);
      expect(notifier.requestChange(joined.add(const Duration(days: 31))), isFalse);
    });

    testWidgets('기술자 내 프로필에 30일 1회 경고가 보인다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(modeProvider.notifier).setMode(AppMode.worker);
      await tester.binding.setSurfaceSize(const Size(900, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const OrderKingApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(navLabel('My'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('my-profile-card')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('worker-nickname-warning')), findsOneWidget);
      expect(find.text('가입 후 30일 내 1회만 변경 가능'), findsOneWidget);
      expect(find.text('전화번호는 체결 전에 반드시 입력해야 합니다.'), findsOneWidget);
    });
  });

  // ── 7. 관리자 신고 목록 (스펙 2.4.2) ──────────────────────────────
  group('7. 관리자 신고 목록', () {
    test('공고 내리기 → 신고 숨김 + 공고 is_hidden + 작성자 알림', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final reports = container.read(jobReportsProvider);
      final pending = reports.firstWhere((r) => r.isPending);
      final notifier = container.read(jobReportsProvider.notifier);

      expect(notifier.hideJob(pending.id), isTrue);
      final after = notifier.byId(pending.id)!;
      expect(after.status, JobReportStatus.hidden);
      expect(after.handledAt, isNotNull);

      final job = container.read(jobBoardJobsProvider).firstWhere((j) => j.id == pending.jobId);
      expect(job.isHidden, isTrue);
      expect(job.hiddenBy, '운영자');
      expect(
        container.read(notificationCenterProvider).items.any((n) => n.title == '공고가 숨김 처리되었습니다'),
        isTrue,
      );

      // 다시 처리할 수 없다.
      expect(notifier.hideJob(pending.id), isFalse);
      expect(notifier.dismiss(pending.id), isFalse);
    });

    test('문제없음 → 상태만 바뀌고 공고는 그대로', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final pending = container.read(jobReportsProvider).firstWhere((r) => r.isPending);
      final notifier = container.read(jobReportsProvider.notifier);
      expect(notifier.dismiss(pending.id), isTrue);
      expect(notifier.byId(pending.id)!.status, JobReportStatus.noIssue);
      final job = container
          .read(jobBoardJobsProvider)
          .firstWhere((j) => j.id == pending.jobId);
      expect(job.isHidden, isFalse);
    });

    testWidgets('관리자 화면 신고 목록 탭에 2버튼(공고 내리기·문제없음)이 있고 처리된다',
        (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.binding.setSurfaceSize(const Size(900, 1500));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(body: AdminReportsTab()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final pending = container.read(jobReportsProvider).firstWhere((r) => r.isPending);
      expect(find.byKey(Key('report-hide-${pending.id}')), findsOneWidget);
      expect(find.byKey(Key('report-dismiss-${pending.id}')), findsOneWidget);
      expect(find.text('공고 내리기'), findsWidgets);

      await tester.tap(find.byKey(Key('report-hide-${pending.id}')));
      await tester.pumpAndSettle();
      expect(find.textContaining('공고를 내렸습니다'), findsOneWidget);
      expect(
        container.read(jobReportsProvider).firstWhere((r) => r.id == pending.id).status,
        JobReportStatus.hidden,
      );
    });
  });
}
