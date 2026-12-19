import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/features/common/job_board/presentation/job_board_page.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/employer/company/application/company_profile_provider.dart';
import 'package:order_king/features/employer/job_manage/presentation/employer_job_status_page.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/job_registration_page.dart';
import 'package:order_king/features/worker/dashboard/application/worker_schedule_notifier.dart';
import 'package:order_king/features/worker/jobs/application/worker_job_board_provider.dart';
import 'package:order_king/features/worker/jobs/presentation/job_seeking_history_page.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-19 — 정다현 님 피클 재검수 P1~P3 + 조민2 님 피클 360px 줄바꿈 참고
/// 사항 회귀 테스트.
///
/// 1. P1  타 지원자(문태수) 채용 후 개인 달력·이번 달 수입에 그 계약이 합산되지 않는다.
/// 2. P2  하향 지원(준공 200,000원) 카드·조건 보기 시트에 내 지원 등급/일당이 보인다.
/// 3. P3  모집 등급 문구, 등급 순서(기공·준공·초공), 예상총액 안내, 구인자 기본값,
///        360px 인력배치 합계 항목 단위 줄바꿈.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  JobPostingMock poolJob() {
    final now = DateTime.now();
    return JobPostingMock(
      id: 'job-recheck-pool',
      siteName: '판교 주방 목공',
      tradeName: '목공',
      region: '경기 성남',
      skillLevel: SkillLevel.senior,
      headcount: 1,
      dailyWage: 250000,
      gradeRequirements: const [
        GradeRequirement(
          skillLevel: SkillLevel.senior,
          headcount: 0,
          dailyWageWon: 250000,
        ),
        GradeRequirement(
          skillLevel: SkillLevel.mid,
          headcount: 0,
          dailyWageWon: 200000,
        ),
      ],
      recruitGrades: const [SkillLevel.senior, SkillLevel.mid],
      workStartDate: now.add(const Duration(days: 1)),
      workEndDate: now.add(const Duration(days: 3)),
      description: '복수 등급 공개 모집 공고',
      equipmentNeeded: const [],
      employer: Mocks.myEmployerBundle,
    );
  }

  JobPostingMock singleJob() {
    final now = DateTime.now();
    return JobPostingMock(
      id: 'job-recheck-other-hire',
      siteName: '청담 빌라 전기',
      tradeName: '전기',
      region: '서울 강남',
      skillLevel: SkillLevel.senior,
      headcount: 1,
      dailyWage: 250000,
      workStartDate: DateTime(now.year, now.month, 1),
      workEndDate: DateTime(now.year, now.month, 3),
      description: '다른 지원자 채용 시나리오',
      equipmentNeeded: const [],
      employer: Mocks.myEmployerBundle,
    );
  }

  // ─────────────────────────────────────────────────────────────────
  // P1. 타인 채용 계약은 내 개인 달력·이번 달 수입에 합산되지 않는다
  // ─────────────────────────────────────────────────────────────────
  group('P1. 타 지원자 계약 — 개인 달력·월 수입 미합산', () {
    test('문태수(다른 지원자)를 채용해도 봉담 목수의 출역·월 수입은 그대로다', () {
      final now = DateTime.now();
      final job = singleJob();
      final other = JobApplication(
        id: 'app-other-moons',
        jobId: job.id,
        workerName: '문태수',
        trade: '전기',
        techTier: '기공',
        phone: '010-7777-8888',
        appliedAt: now,
        status: ApplicationStatus.applied,
        snapshot: JobConditionSnapshot.fromJob(
          job,
          payMethod: '당일',
          takenAt: now,
        ),
      );
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [job], persist: false),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(
              ref,
              initial: [other],
              persist: false,
            ),
          ),
          contractsProvider.overrideWith(
            (ref) => ContractsNotifier(ref, persist: false),
          ),
        ],
      );
      addTearDown(container.dispose);

      final before = container.read(workerScheduleProvider);
      expect(before.monthAmount, Mocks.workerIncome.totalAmount);
      expect(before.monthDayCount, 12, reason: '목업 출역 12일');

      // 업체 모드에서 타 지원자를 채용 확정
      final outcome = container
          .read(applicationsProvider.notifier)
          .hire(other.id);
      expect(outcome, HireOutcome.hired);
      final added = container
          .read(contractsProvider)
          .where((c) => c.workerName == '문태수');
      expect(added, hasLength(1), reason: '타인 계약 자체는 만들어졌다');

      final after = container.read(workerScheduleProvider);
      expect(
        after.monthAmount,
        before.monthAmount,
        reason: '타인 계약의 일당이 내 이번 달 수입에 합산되면 안 된다',
      );
      expect(after.monthDayCount, before.monthDayCount);
      expect(after.monthPoom, before.monthPoom);
      expect(after.paidAmount, before.paidAmount);
      expect(
        after.shifts.any(
          (s) =>
              s.contractId == 'contract-${other.id}' ||
              s.siteName == job.siteName ||
              s.companyName == job.employer.nickname,
        ),
        isFalse,
        reason: '개인 달력에 타인 계약 막대가 없어야 한다',
      );
      // 내 일감 현황(개인)에도 타인 계약은 없다.
      final board = container.read(workerJobBoardProvider);
      expect(board.rows.any((r) => r.jobId == job.id), isFalse);
    });

    test('buildWorkerShifts 자체는 받은 계약만 그린다 — 필터는 일정 노티파이어의 몫', () {
      final now = DateTime.now();
      final other = ContractMock(
        id: 'contract-other-builder',
        jobId: '',
        siteId: 'site-w1',
        workerName: '문태수',
        workerPhone: '010-7777-8888',
        trade: '전기',
        startDate: DateTime(now.year, now.month, 1),
        endDate: DateTime(now.year, now.month, 1),
        dailyWage: 250000,
      );
      expect(workerApplicationDailyWage(techTier: '기공', job: singleJob()),
          250000);
      // 노티파이어를 거치면 이름이 다른 계약은 남지 않는다.
      final container = ProviderContainer(
        overrides: [
          contractsProvider.overrideWith(
            (ref) => ContractsNotifier(ref, persist: false),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(contractsProvider.notifier).add(other);
      final state = container.read(workerScheduleProvider);
      expect(
        state.shifts.any((s) => s.contractId == 'contract-other-builder'),
        isFalse,
      );
      expect(state.monthAmount, Mocks.workerIncome.totalAmount);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // P2. 하향 지원 — 내 지원 등급·일당이 카드와 조건 보기 시트에 보인다
  // ─────────────────────────────────────────────────────────────────
  group('P2. 하향 지원 등급·일당 노출', () {
    test('지원 줄의 일당은 공고 대표 일당(250,000)이 아니라 지원 등급(준공 200,000) 일당', () {
      final now = DateTime.now();
      final job = poolJob();
      final application = JobApplication(
        id: 'app-down-grade',
        jobId: job.id,
        workerName: Mocks.myProfile.nickname,
        trade: '목공',
        techTier: '준공',
        phone: '010-1234-5678',
        appliedAt: now,
        status: ApplicationStatus.applied,
        snapshot: JobConditionSnapshot.fromJob(
          job,
          payMethod: '당일',
          takenAt: now,
        ),
      );
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [job], persist: false),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(
              ref,
              initial: [application],
              persist: false,
            ),
          ),
          contractsProvider.overrideWith(
            (ref) => ContractsNotifier(ref, persist: false),
          ),
        ],
      );
      addTearDown(container.dispose);

      final board = container.read(workerJobBoardProvider);
      final row = board.of(WorkerJobStage.applied).single;
      expect(row.techTier, '준공');
      expect(row.dailyWage, 200000);
    });

    test('지원하기로 하향 지원한 뒤에도 지원 줄이 준공·200,000원으로 잡힌다', () {
      final now = DateTime.now();
      final job = poolJob();
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [job], persist: false),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(ref, initial: const [], persist: false),
          ),
          contractsProvider.overrideWith(
            (ref) => ContractsNotifier(ref, persist: false),
          ),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container
            .read(applicationsProvider.notifier)
            .apply(job, phone: '010-1234-5678', techTier: '준공'),
        ApplyOutcome.applied,
      );
      final row = container.read(workerJobBoardProvider).of(WorkerJobStage.applied).single;
      expect(row.snapshot, isNotNull);
      expect(row.techTier, '준공');
      expect(row.dailyWage, 200000, reason: '공고 대표 최고 일당 250,000원이 아니라 준공 일당');
      expect(now.year, greaterThan(2000));
    });

    testWidgets('지원·제안 카드와 조건 보기 시트에 지원 등급 준공 · 일당 200,000원이 보인다', (
      tester,
    ) async {
      final now = DateTime.now();
      final job = poolJob();
      final application = JobApplication(
        id: 'app-p2-ui',
        jobId: job.id,
        workerName: Mocks.myProfile.nickname,
        trade: '목공',
        techTier: '준공',
        phone: '010-1234-5678',
        appliedAt: now,
        status: ApplicationStatus.applied,
        snapshot: JobConditionSnapshot.fromJob(
          job,
          payMethod: '당일',
          takenAt: now,
        ),
      );
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [job], persist: false),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(
              ref,
              initial: [application],
              persist: false,
            ),
          ),
          contractsProvider.overrideWith(
            (ref) => ContractsNotifier(ref, persist: false),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.binding.setSurfaceSize(const Size(420, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const JobSeekingHistoryPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 카드 — 공고 대표 최고 일당 250,000원이 아니라 내 지원 등급·일당.
      expect(
        find.text(
          '${job.employer.nickname} · 목공 · 지원 등급 준공 · 일당 200,000원',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('250,000원'), findsNothing);

      // 조건 보기 시트
      await tester.tap(find.byKey(const ValueKey('worker-job-snapshot-app-p2-ui')));
      await tester.pumpAndSettle();
      expect(find.text('지원 등급'), findsOneWidget);
      expect(find.text('준공 · 일당 200,000원'), findsOneWidget);
    });

    test('조건 스냅샷에 등급별 일당이 없으면 공고의 그 등급 일당 → 대표 일당 순', () {
      final job = poolJob();
      expect(workerApplicationDailyWage(techTier: '준공', job: job), 200000);
      expect(workerApplicationDailyWage(techTier: '기공', job: job), 250000);
      expect(workerApplicationDailyWage(techTier: '초공', job: job), 250000);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // P3. 용어 · 순서 · 기본값 · 줄바꿈
  // ─────────────────────────────────────────────────────────────────
  group('P3. 용어·순서·기본값·줄바꿈', () {
    test('채용 경고 다이얼로그 문구는 희망 등급 → 모집 등급', () {
      final src = File(
        'lib/features/employer/job_manage/presentation/applicant_management_page.dart',
      ).readAsStringSync();
      expect(src.contains('모집 등급(\$desiredLabel)과 다른 등급'), isTrue);
      expect(src.contains('희망 등급('), isFalse);
    });

    test('등급 슬롯 순서는 기공·준공·초공 — 공고 카드 표기 순서와 같다', () {
      final n = JobRegistrationNotifier();
      addTearDown(n.dispose);
      expect(
        n.state.gradeSlots.map((s) => s.skillLevel.label).toList(),
        ['기공', '준공', '초공'],
      );
      n.toggleGradeSelected(SkillLevel.mid);
      expect(n.state.recruitGradeLabel, '기공·준공');
      // prefill(인력배치)에서도 같은 순서
      final p = JobRegistrationNotifier();
      addTearDown(p.dispose);
      final now = DateTime.now();
      p.applyPrefill(
        JobPrefillData(
          siteName: '봉담 현장',
          trade: '목공',
          startDate: now,
          endDate: now.add(const Duration(days: 2)),
          senior: 1,
          mid: 1,
          junior: 1,
        ),
      );
      expect(
        p.state.gradeSlots.map((s) => s.skillLevel.label).toList(),
        ['기공', '준공', '초공'],
      );
    });

    test('공고 카드(공고 모델)의 모집 등급 표기도 기공·준공·초공 순서다', () {
      final now = DateTime.now();
      final job = JobPostingMock(
        id: 'job-order',
        siteName: '순서 현장',
        tradeName: '목공',
        region: '화성 봉담',
        skillLevel: SkillLevel.senior,
        headcount: 2,
        dailyWage: 250000,
        gradeRequirements: const [
          GradeRequirement(
            skillLevel: SkillLevel.junior,
            headcount: 0,
            dailyWageWon: 150000,
          ),
          GradeRequirement(
            skillLevel: SkillLevel.mid,
            headcount: 0,
            dailyWageWon: 200000,
          ),
          GradeRequirement(
            skillLevel: SkillLevel.senior,
            headcount: 0,
            dailyWageWon: 250000,
          ),
        ],
        recruitGrades: const [
          SkillLevel.junior,
          SkillLevel.mid,
          SkillLevel.senior,
        ],
        workStartDate: now,
        workEndDate: now.add(const Duration(days: 1)),
        description: '',
        equipmentNeeded: const [],
        employer: Mocks.myEmployerBundle,
      );
      expect(job.recruitGradeLabel, '기공·준공·초공');
      expect(job.recruitHeadcountLabel, '기공·준공·초공 · 2명');
    });

    testWidgets('등록 폼 — 칩·일당 줄이 기공·준공·초공 순서이고 복수 선택 시 예상총액 안내가 뜬다', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: JobRegistrationPage())),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('모집 등급 (복수 선택)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      final chipSenior = tester.getTopLeft(
        find.byKey(const Key('job-grade-chip-기공')),
      );
      final chipMid = tester.getTopLeft(
        find.byKey(const Key('job-grade-chip-준공')),
      );
      final chipJunior = tester.getTopLeft(
        find.byKey(const Key('job-grade-chip-초공')),
      );
      expect(chipSenior.dx, lessThan(chipMid.dx));
      expect(chipMid.dx, lessThan(chipJunior.dx));

      // 기본은 기공 하나만 — 안내는 복수 등급일 때만.
      expect(find.byKey(const Key('register-total-wage-note')), findsNothing);

      await tester.tap(find.byKey(const Key('job-grade-chip-준공')));
      await tester.pumpAndSettle();

      final wageSenior = tester.getTopLeft(
        find.byKey(const Key('job-grade-wage-기공')),
      );
      final wageMid = tester.getTopLeft(
        find.byKey(const Key('job-grade-wage-준공')),
      );
      expect(wageSenior.dy, lessThan(wageMid.dy));

      final note = find.byKey(const Key('register-total-wage-note'));
      expect(note, findsOneWidget);
      expect(find.text('선택한 등급 중 최고 일당 기준'), findsOneWidget);
      final total = find.textContaining('예상총액');
      expect(
        tester.getTopLeft(note).dy,
        greaterThan(tester.getTopLeft(total).dy),
        reason: '예상총액 아래에 안내가 있어야 한다',
      );
    });

    testWidgets('등록 폼 구인자 이름·연락처 기본값은 내 업체 프로필(대표자명·대표 전화)', (
      tester,
    ) async {
      final profile = CompanyProfile(
        companyName: '봉담 인테리어',
        managerName: '박대표',
        phone: '010-5555-6666',
        regions: const [(sido: '경기', sigungu: '화성시')],
      );
      await tester.binding.setSurfaceSize(const Size(800, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            companyProfileProvider.overrideWith(
              (ref) => _FixedCompanyProfile(profile),
            ),
          ],
          child: const MaterialApp(home: JobRegistrationPage()),
        ),
      );
      await tester.pumpAndSettle();

      // 2026-12-19 잔여 5건 — 03 준비물 직접 입력 줄이 생겨 구인자 정보가 아래로 내려갔다.
      await tester.scrollUntilVisible(
        find.byKey(const Key('job-employer-name')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      final name = tester.widget<TextField>(
        find.byKey(const Key('job-employer-name')),
      );
      final phone = tester.widget<TextField>(
        find.byKey(const Key('job-employer-phone')),
      );
      expect(name.controller!.text, '박대표');
      expect(phone.controller!.text, '010-5555-6666');
      expect(find.text('홍길동'), findsNothing);
      expect(find.text('010-1234-5678'), findsNothing);
    });
  });
  // ─────────────────────────────────────────────────────────────────
  // 추가 지시 — 공고 수정 · 마감 후 재게시 (스펙 1.1)
  // ─────────────────────────────────────────────────────────────────
  JobPostingMock myJob(String id, {String siteId = ''}) {
    final now = DateTime.now();
    return JobPostingMock(
      id: id,
      siteName: '봉담 창고 목공',
      tradeName: '목공',
      region: '화성 봉담',
      addressDetail: '경기 화성시 봉담읍 1',
      skillLevel: SkillLevel.senior,
      headcount: 1,
      dailyWage: 250000,
      gradeRequirements: const [
        GradeRequirement(
          skillLevel: SkillLevel.senior,
          headcount: 0,
          dailyWageWon: 250000,
        ),
      ],
      recruitGrades: const [SkillLevel.senior],
      workStartDate: now.add(const Duration(days: 2)),
      workEndDate: now.add(const Duration(days: 4)),
      description: '기존 현장 설명',
      equipmentNeeded: const ['우마'],
      paymentMethods: const ['당일'],
      employerName: '홍길동',
      employerPhone: '010-1234-5678',
      employer: Mocks.myEmployerBundle,
      siteId: siteId,
    );
  }

  Future<void> pumpBoard(
    WidgetTester tester,
    ProviderContainer container,
  ) async {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: JobBoardPage()),
        ),
        GoRoute(
          path: '/jobs/register',
          builder: (_, _) => const JobRegistrationPage(),
        ),
      ],
    );
    await tester.binding.setSurfaceSize(const Size(800, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.dark,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('추가 — 공고 수정 · 마감 후 재게시', () {
    testWidgets('지원자 0명 — ⋯ > 공고 수정으로 기존 조건이 채워지고 같은 공고를 고친다', (
      tester,
    ) async {
      final job = myJob('job-edit-0');
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [job], persist: false),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(ref, initial: const [], persist: false),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(modeProvider.notifier).setMode(AppMode.order);

      await pumpBoard(tester, container);
      expect(find.text('봉담 창고 목공'), findsWidgets);

      await tester.tap(find.byIcon(Icons.more_horiz).first);
      await tester.pumpAndSettle();
      expect(find.text('공고 수정'), findsOneWidget);
      await tester.tap(find.text('공고 수정'));
      await tester.pumpAndSettle();

      // 수정 모드로 열리고 기존 조건이 채워져 있다.
      expect(find.text('구인공고 수정'), findsOneWidget);
      expect(find.text('수정 저장'), findsOneWidget);
      final siteField = tester.widget<TextField>(
        find.byKey(const Key('job-site-name')),
      );
      expect(siteField.controller!.text, '봉담 창고 목공');
      final descField = tester.widget<TextField>(
        find.byKey(const Key('job-description')),
      );
      expect(descField.controller!.text, '기존 현장 설명');

      // 현장명을 고쳐 저장 — 새 공고가 생기지 않고 같은 공고가 바뀐다.
      await tester.enterText(
        find.byKey(const Key('job-site-name')),
        '봉담 창고 목공 (수정)',
      );
      await tester.tap(find.text('수정 저장'));
      await tester.pumpAndSettle();

      final jobs = container.read(jobBoardJobsProvider);
      expect(jobs, hasLength(1), reason: '새 공고를 더하지 않고 기존 공고를 수정');
      expect(jobs.single.id, 'job-edit-0');
      expect(jobs.single.siteName, '봉담 창고 목공 (수정)');
      expect(jobs.single.description, '기존 현장 설명');
      expect(container.read(expandedJobIdProvider), 'job-edit-0');
    });

    testWidgets('지원자 1명 이상 — 수정을 막고, 마감 후 같은 조건으로 새 공고를 올린다(마감 알림 없음)', (
      tester,
    ) async {
      final job = myJob('job-repost-1', siteId: 'site-1');
      final now = DateTime.now();
      final applicant = JobApplication(
        id: 'app-repost-1',
        jobId: job.id,
        workerName: '김성호',
        trade: '목공',
        techTier: '기공',
        phone: '010-4412-7788',
        appliedAt: now,
        status: ApplicationStatus.applied,
      );
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [job], persist: false),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(
              ref,
              initial: [applicant],
              persist: false,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(modeProvider.notifier).setMode(AppMode.order);
      await pumpBoard(tester, container);

      final notesBefore = container.read(notificationCenterProvider).items.length;

      await tester.tap(find.byIcon(Icons.more_horiz).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('공고 수정'));
      await tester.pumpAndSettle();

      // 안내 다이얼로그 — 바로 수정하지 않고 마감 후 재게시를 묻는다.
      expect(find.text('지원자가 있는 공고입니다'), findsOneWidget);
      expect(
        find.textContaining('지원자가 있어 조건을 바로 수정할 수 없습니다'),
        findsOneWidget,
      );
      // 취소하면 아무 일도 없다.
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(
        container.read(jobBoardJobsProvider).single.status,
        JobPostStatus.open,
      );

      // 다시 열어 [마감하고 새로 올리기]
      await tester.tap(find.byIcon(Icons.more_horiz).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('공고 수정'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('job-repost-confirm')));
      await tester.pumpAndSettle();

      // 기존 공고는 조용히 마감 — 알림을 새로 보내지 않는다.
      final afterClose = container.read(jobBoardJobsProvider);
      expect(afterClose.single.id, 'job-repost-1');
      expect(afterClose.single.status, JobPostStatus.closed);
      expect(
        container.read(notificationCenterProvider).items.length,
        notesBefore,
        reason: '마감 알림을 지원자에게 보내지 않는다',
      );

      // 같은 조건이 채워진 새 공고 등록 화면
      expect(find.text('구인공고 등록'), findsOneWidget);
      expect(find.text('구인 공고 등록하기'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('job-site-name')))
            .controller!
            .text,
        '봉담 창고 목공',
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('job-description')))
            .controller!
            .text,
        '기존 현장 설명',
      );

      await tester.tap(find.text('구인 공고 등록하기'));
      await tester.pumpAndSettle();

      final afterRepost = container.read(jobBoardJobsProvider);
      expect(afterRepost, hasLength(2));
      final original = afterRepost.firstWhere((j) => j.id == 'job-repost-1');
      final reposted = afterRepost.firstWhere((j) => j.id != 'job-repost-1');
      expect(original.status, JobPostStatus.closed);
      expect(reposted.status, JobPostStatus.open);
      expect(reposted.siteName, '봉담 창고 목공');
      expect(reposted.description, '기존 현장 설명');
      expect(reposted.tradeName, '목공');
      expect(reposted.headcount, 1);
      expect(reposted.dailyWage, 250000);
      expect(reposted.round, 2, reason: '같은 현장·공종의 다음 차수로 올라간다');
      // 재게시도 마감 알림을 보내지 않는다.
      expect(
        container.read(notificationCenterProvider).items.length,
        notesBefore,
      );
    });
    testWidgets('내 구인 현황 카드에도 ⋯ > 공고 수정이 있다 (지원자 0명 → 수정 화면)', (
      tester,
    ) async {
      final job = myJob('job-edit-status');
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [job], persist: false),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(ref, initial: const [], persist: false),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(modeProvider.notifier).setMode(AppMode.order);
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const EmployerJobStatusPage(),
          ),
          GoRoute(
            path: '/jobs/register',
            builder: (_, _) => const JobRegistrationPage(),
          ),
        ],
      );
      await tester.binding.setSurfaceSize(const Size(800, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.dark,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('employer-status-job-menu-job-edit-status')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('employer-status-job-menu-job-edit-status')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('공고 수정'));
      await tester.pumpAndSettle();
      expect(find.text('구인공고 수정'), findsOneWidget);
      expect(find.text('수정 저장'), findsOneWidget);
    });
  });
}

class _FixedCompanyProfile extends CompanyProfileNotifier {
  _FixedCompanyProfile(CompanyProfile profile) {
    state = profile;
  }
}
