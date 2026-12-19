import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/employer/company/application/company_profile_provider.dart';
import 'package:order_king/features/employer/job_manage/presentation/applicant_management_page.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/job_registration_page.dart';
import 'package:order_king/features/employer/job_register/presentation/widgets/register_select_chip.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-19 — 최종 검수 잔여 5건 회귀 테스트.
///
/// 조민2(@jomin29) 님 피클 3건 + 정다현(@jungdahyeon39) 님 피클 2건:
/// 1. 구인공고 수정/복사 시 상세 주소·지급 방식 누락으로 저장 버튼이 막히지 않는다.
/// 2. 구인공고 수정/복사 시 기존 준비물(요청 장비 외 텍스트 포함)이 채워지고 편집된다.
/// 3. 마감된 공고의 지원자 관리 — 마감 표시, 대기 지원자 만료(모집 마감), 액션 차단.
/// 4. 콜드 스타트 직후 구인공고 추가 — 업체 프로필 비동기 로드가 끝나면 구인자 기본값 반영.
/// 5. 지원자 관리·지원 확인 시트의 `희망 구성` → `모집 등급` 문구 통일.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  JobPostingMock bareJob({
    String id = 'job-bare',
    String region = '경기 성남',
    String addressDetail = '',
    List<String> paymentMethods = const [],
    List<String> equipmentNeeded = const ['실리콘건', '도배칼', '솔'],
  }) {
    final now = DateTime.now();
    return JobPostingMock(
      id: id,
      siteName: '분당 아파트 도배',
      tradeName: '도배',
      region: region,
      addressDetail: addressDetail,
      skillLevel: SkillLevel.junior,
      headcount: 1,
      dailyWage: 180000,
      gradeRequirements: const [
        GradeRequirement(
          skillLevel: SkillLevel.junior,
          headcount: 0,
          dailyWageWon: 180000,
        ),
      ],
      recruitGrades: const [SkillLevel.junior],
      workStartDate: now.add(const Duration(days: 2)),
      workEndDate: now.add(const Duration(days: 4)),
      description: '실크벽지 교체. 초공 가능, 팀장 동행.',
      equipmentNeeded: equipmentNeeded,
      paymentMethods: paymentMethods,
      employer: Mocks.myEmployerBundle,
      employerName: '홍길동',
      employerPhone: '010-1234-5678',
    );
  }

  // ─────────────────────────────────────────────────────────────────
  // 1. 상세 주소·지급 방식 누락 → 수정/복사 진입 직후 저장 가능
  // ─────────────────────────────────────────────────────────────────
  group('조민2 #1. 상세 주소·지급 방식 누락 수정', () {
    test('시드 공고는 상세 주소·지급 방식을 모두 갖고 있다', () {
      for (final job in Mocks.jobPostings) {
        expect(
          job.addressDetail.trim(),
          isNotEmpty,
          reason: '${job.id} 상세 주소',
        );
        expect(job.paymentMethods, isNotEmpty, reason: '${job.id} 지급 방식');
      }
    });

    test('fromJob — 비어 있는 상세 주소는 지역 주소 목업으로, 지급 방식은 마감 후로 폴백한다', () {
      final job = bareJob();
      final prefill = JobPrefillData.fromJob(job, editingJobId: job.id);
      expect(prefill.addressDetail, '경기도 성남시 분당구 정자동 55-1');
      expect(prefill.latitude, 37.3670);
      expect(prefill.longitude, 127.1080);
      expect(prefill.paymentMethods, [Mocks.defaultJobPayMethod]);
      expect(Mocks.defaultJobPayMethod, '마감 후');
    });

    test('fromJob — 주소 목업에 없는 지역도 빈칸 없이 폴백한다', () {
      final job = bareJob(region: '제주 제주');
      final prefill = JobPrefillData.fromJob(job);
      expect(prefill.addressDetail.trim(), isNotEmpty);
      expect(prefill.addressDetail, '제주 제주 현장');
    });

    test('fromJob — 이미 있는 상세 주소·지급 방식은 그대로 둔다', () {
      final job = bareJob(
        addressDetail: '경기도 성남시 분당구 정자동 12-3',
        paymentMethods: const ['당일'],
      );
      final prefill = JobPrefillData.fromJob(job);
      expect(prefill.addressDetail, '경기도 성남시 분당구 정자동 12-3');
      expect(prefill.paymentMethods, ['당일']);
    });

    test('수정 진입 직후 prefill만으로 저장 가능 상태가 된다', () {
      final job = bareJob();
      final notifier = JobRegistrationNotifier(
        employerName: '홍길동',
        employerPhone: '010-1234-5678',
      );
      addTearDown(notifier.dispose);
      notifier.applyPrefill(JobPrefillData.fromJob(job, editingJobId: job.id));
      expect(notifier.state.missingLabels, isEmpty);
      expect(notifier.state.canSubmit, isTrue);
      expect(notifier.state.isEditing, isTrue);
    });

    testWidgets('수정 화면에서 상세 주소·지급 방식이 채워진 채 저장 버튼이 활성화된다', (
      tester,
    ) async {
      final job = bareJob(id: 'job-edit-bare');
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [job], persist: false),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(
              ref,
              initial: const [],
              persist: false,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container
          .read(jobRegistrationPrefillProvider.notifier)
          .state = JobPrefillData.fromJob(job, editingJobId: job.id);

      await tester.binding.setSurfaceSize(const Size(800, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: JobRegistrationPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('구인공고 수정'), findsOneWidget);
      expect(find.byKey(const Key('register-missing-list')), findsNothing);
      final save = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, '수정 저장'),
      );
      expect(save.onPressed, isNotNull, reason: '진입 직후 바로 저장할 수 있어야 한다');

      await tester.tap(find.text('수정 저장'));
      await tester.pumpAndSettle();
      final saved = container.read(jobBoardJobsProvider).single;
      expect(saved.id, 'job-edit-bare');
      expect(saved.addressDetail, '경기도 성남시 분당구 정자동 55-1');
      expect(saved.paymentMethods, [Mocks.defaultJobPayMethod]);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 2. 기존 준비물 반영 및 편집
  // ─────────────────────────────────────────────────────────────────
  group('조민2 #2. 기존 준비물 반영·편집', () {
    test('fromJob과 applyPrefill이 기존 준비물을 그대로 싣는다', () {
      final job = bareJob(equipmentNeeded: const ['실리콘건', '도배칼', '솔']);
      final prefill = JobPrefillData.fromJob(job);
      expect(prefill.equipment, ['실리콘건', '도배칼', '솔']);

      final notifier = JobRegistrationNotifier();
      addTearDown(notifier.dispose);
      notifier.applyPrefill(prefill);
      expect(
        notifier.state.equipmentSelected,
        {'실리콘건', '도배칼', '솔'},
      );
    });

    test('준비물 직접 입력 추가·삭제', () {
      final notifier = JobRegistrationNotifier();
      addTearDown(notifier.dispose);
      notifier.addEquipment('실리콘건');
      notifier.addEquipment('  실리콘건  ');
      notifier.addEquipment('   ');
      expect(notifier.state.equipmentSelected, {'실리콘건'});
      notifier.addEquipment('도배칼');
      expect(notifier.state.equipmentSelected, {'실리콘건', '도배칼'});
      notifier.removeEquipment('실리콘건');
      expect(notifier.state.equipmentSelected, {'도배칼'});
    });

    testWidgets('수정 화면 03 준비물 — 기존 준비물이 채워지고 빼거나 더해 저장한다', (
      tester,
    ) async {
      final job = bareJob(
        id: 'job-edit-equipment',
        equipmentNeeded: const ['실리콘건', '도배칼', '솔'],
      );
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [job], persist: false),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(
              ref,
              initial: const [],
              persist: false,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container
          .read(jobRegistrationPrefillProvider.notifier)
          .state = JobPrefillData.fromJob(job, editingJobId: job.id);

      await tester.binding.setSurfaceSize(const Size(800, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: JobRegistrationPage()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('준비물 및 상세내용'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('job-equipment-custom-실리콘건')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      for (final item in ['실리콘건', '솔']) {
        expect(
          find.byKey(Key('job-equipment-custom-$item')),
          findsOneWidget,
          reason: '$item 준비물이 기존 준비물로 보여야 한다',
        );
      }
      // 도배 공종의 추천 칩(도배칼)으로 보이고, 선택된 상태로 기본 채워져 있다.
      expect(
        find.byKey(const Key('job-equipment-custom-도배칼')),
        findsNothing,
      );
      final tradeChip = tester.widget<RegisterSelectChip>(
        find.byKey(const Key('job-equipment-trade-도배칼')),
      );
      expect(tradeChip.selected, isTrue, reason: '기존 준비물 도배칼이 선택 상태로 보인다');

      // 하나 빼기 — 칩을 누르면 빠진다.
      await tester.tap(find.byKey(const Key('job-equipment-custom-솔')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('job-equipment-custom-솔')), findsNothing);

      // 직접 입력으로 더하기 — 쉼표로 여러 개.
      await tester.enterText(
        find.byKey(const Key('job-equipment-custom-input')),
        '사다리, 마스킹테이프',
      );
      await tester.tap(find.byKey(const Key('job-equipment-custom-add')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('job-equipment-custom-사다리')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('job-equipment-custom-마스킹테이프')),
        findsOneWidget,
      );

      await tester.tap(find.text('수정 저장'));
      await tester.pumpAndSettle();
      final saved = container.read(jobBoardJobsProvider).single;
      expect(
        saved.equipmentNeeded,
        ['도배칼', '마스킹테이프', '사다리', '실리콘건'],
        reason: '뺀 솔은 빠지고 더한 준비물이 저장된다',
      );
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 3. 마감된 공고 — 지원자 정리·마감 표시·액션 차단
  // ─────────────────────────────────────────────────────────────────
  group('조민2 #3. 마감된 공고 지원자 관리', () {
    test('closeJob — 분당 아파트 도배의 대기 지원(제안·지원)이 모두 만료 · 모집 마감이 된다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final apps = container.read(applicationsProvider.notifier);

      expect(apps.byId('app-2')!.status, ApplicationStatus.offered); // 오세영
      expect(apps.byId('app-3')!.status, ApplicationStatus.applied); // 이현우

      expect(container.read(jobBoardJobsProvider.notifier).closeJob('job-3'), isTrue);

      for (final id in ['app-2', 'app-3']) {
        final a = apps.byId(id)!;
        expect(a.status, ApplicationStatus.expired, reason: id);
        expect(a.expireReason, ApplicationExpireReason.headcountFilled, reason: id);
        expect(a.expireReason!.label, '모집 마감');
      }
    });

    test('closeJob — 확정·거절·이미 만료된 지원은 건드리지 않고, 알림도 보내지 않는다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final apps = container.read(applicationsProvider.notifier);
      final notesBefore = container.read(notificationCenterProvider).items.length;

      // job-1: 확정 2(app-1·app-8) + 이미 체결된 건 만료(app-9) + 정원 충족 모집 마감(app-10).
      // 시드부터 정원 충족 자동 마감(filled)이라 closeJob은 다시 닫히지 않습니다.
      final jobs = container.read(jobBoardJobsProvider.notifier);
      expect(jobs.byId('job-1')!.status, JobPostStatus.filled);
      expect(jobs.closeJob('job-1'), isFalse);

      expect(apps.byId('app-1')!.status, ApplicationStatus.hired);
      expect(apps.byId('app-8')!.status, ApplicationStatus.hired);
      expect(apps.byId('app-9')!.status, ApplicationStatus.expired);
      expect(apps.byId('app-9')!.expireReason, ApplicationExpireReason.alreadyFilled);
      expect(apps.byId('app-10')!.status, ApplicationStatus.expired);
      expect(apps.byId('app-10')!.expireReason, ApplicationExpireReason.headcountFilled);
      expect(apps.byId('app-10')!.expireReason!.label, '모집 마감');

      // 공고 마감(job-4) — 거절된 지원은 그대로 두고 대기 지원만 정리하며 알림은 보내지 않는다.
      expect(jobs.closeJob('job-4'), isTrue);
      expect(apps.byId('app-4')!.status, ApplicationStatus.rejected);
      expect(apps.byId('app-6')!.status, ApplicationStatus.expired);
      expect(apps.byId('app-6')!.expireReason, ApplicationExpireReason.headcountFilled);
      expect(apps.byId('app-7')!.status, ApplicationStatus.expired);
      expect(
        container.read(notificationCenterProvider).items.length,
        notesBefore,
        reason: '마감은 조용히 정리한다',
      );
    });

    test('이미 마감한 공고는 다시 마감되지 않는다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final jobs = container.read(jobBoardJobsProvider.notifier);
      expect(jobs.closeJob('job-3'), isTrue);
      expect(jobs.closeJob('job-3'), isFalse);
    });

    test('마감된 공고에는 제안·채용을 할 수 없다 (노티파이어 가드)', () {
      final now = DateTime.now();
      final closed = JobPostingMock(
        id: 'job-closed-guard',
        siteName: '마감된 현장',
        tradeName: '도배',
        region: '경기 성남',
        skillLevel: SkillLevel.junior,
        headcount: 1,
        dailyWage: 180000,
        workStartDate: now.add(const Duration(days: 2)),
        workEndDate: now.add(const Duration(days: 4)),
        description: '',
        equipmentNeeded: const [],
        employer: Mocks.myEmployerBundle,
        status: JobPostStatus.closed,
      );
      final open = JobApplication(
        id: 'app-closed-open',
        jobId: closed.id,
        workerName: '이현우',
        trade: '도배',
        techTier: '준공',
        phone: '010-5590-1144',
        appliedAt: now,
        status: ApplicationStatus.applied,
      );
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(
              initialJobs: [closed],
              persist: false,
              onJobClosed: (jobId) => ref
                  .read(applicationsProvider.notifier)
                  .expireOpenForJob(jobId),
            ),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(
              ref,
              initial: [open],
              persist: false,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      final apps = container.read(applicationsProvider.notifier);

      expect(apps.sendOffers(closed.id, ['app-closed-open']), isEmpty);
      expect(apps.hire('app-closed-open'), HireOutcome.jobClosed);
      expect(apps.offerToNetwork(
        job: closed,
        workerName: '김성호',
        trade: '도배',
        techTier: '기공',
        phone: '010-0000-0000',
        gradeCode: 'A',
      ), isNull);
    });

    testWidgets('지원자 관리 상단에 모집 마감이 보이고 대기 지원자 액션 버튼이 사라진다', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(jobBoardJobsProvider.notifier).closeJob('job-3');
      container.read(modeProvider.notifier).setMode(AppMode.order);

      await tester.binding.setSurfaceSize(const Size(900, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const ApplicantManagementPage(jobId: 'job-3'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 상단 마감 표시
      expect(find.byKey(const Key('applicant-job-closed-badge')), findsOneWidget);
      expect(find.textContaining('마감된 공고는 제안·채용·거절을 할 수 없습니다'),
          findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('applicant-job-status-label')))
            .data,
        '모집 마감',
      );

      // 대기 지원자(오세영·이현우) 모두 만료 · 모집 마감
      expect(find.text('만료 · 모집 마감'), findsNWidgets(2));

      // 제안·채용·거절 버튼 없음
      expect(find.text('제안'), findsNothing);
      expect(find.text('채용'), findsNothing);
      expect(find.text('거절'), findsNothing);

      // 인맥에게 제안도 비활성
      final networkOffer = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, '인맥에게 제안'),
      );
      expect(networkOffer.onPressed, isNull);
    });

    testWidgets('마감된 공고에 대기 지원이 남아 있어도 카드 액션 버튼을 내지 않는다', (
      tester,
    ) async {
      final now = DateTime.now();
      final closed = JobPostingMock(
        id: 'job-closed-ui',
        siteName: '마감된 현장',
        tradeName: '도배',
        region: '경기 성남',
        addressDetail: '경기도 성남시 분당구 정자동 55-1',
        skillLevel: SkillLevel.junior,
        headcount: 1,
        dailyWage: 180000,
        workStartDate: now.add(const Duration(days: 2)),
        workEndDate: now.add(const Duration(days: 4)),
        description: '',
        equipmentNeeded: const [],
        paymentMethods: const ['당일'],
        employer: Mocks.myEmployerBundle,
        status: JobPostStatus.closed,
      );
      final waiting = JobApplication(
        id: 'app-closed-ui',
        jobId: closed.id,
        workerName: '이현우',
        trade: '도배',
        techTier: '준공',
        phone: '010-5590-1144',
        appliedAt: now,
        status: ApplicationStatus.applied,
      );
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [closed], persist: false),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(
              ref,
              initial: [waiting],
              persist: false,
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
            home: const ApplicantManagementPage(jobId: 'job-closed-ui'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('이현우'), findsOneWidget);
      expect(find.text('제안'), findsNothing);
      expect(find.text('채용'), findsNothing);
      expect(find.text('거절'), findsNothing);
      expect(find.byKey(const Key('applicant-job-closed-badge')), findsOneWidget);
    });

    testWidgets('근무일이 지나 자동 마감된 지난 공고도 모집 마감으로 보이고 액션 버튼이 없다', (
      tester,
    ) async {
      final now = DateTime.now();
      final past = JobPostingMock(
        id: 'job-past-ui',
        siteName: '지난 현장',
        tradeName: '도배',
        region: '경기 성남',
        addressDetail: '경기도 성남시 분당구 정자동 55-1',
        skillLevel: SkillLevel.junior,
        headcount: 1,
        dailyWage: 180000,
        workStartDate: now.subtract(const Duration(days: 2)),
        workEndDate: now.subtract(const Duration(days: 1)),
        description: '',
        equipmentNeeded: const [],
        paymentMethods: const ['당일'],
        employer: Mocks.myEmployerBundle,
      );
      final waiting = JobApplication(
        id: 'app-past-ui',
        jobId: past.id,
        workerName: '이현우',
        trade: '도배',
        techTier: '준공',
        phone: '010-5590-1144',
        appliedAt: now,
        status: ApplicationStatus.applied,
      );
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [past], persist: false),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(
              ref,
              initial: [waiting],
              persist: false,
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
            home: const ApplicantManagementPage(jobId: 'job-past-ui'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('applicant-job-closed-badge')), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('applicant-job-status-label')))
            .data,
        '모집 마감',
      );
      expect(find.text('제안'), findsNothing);
      expect(find.text('채용'), findsNothing);
      expect(find.text('거절'), findsNothing);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 4. 콜드 스타트 — 업체 프로필 비동기 로드 → 구인자 기본값
  // ─────────────────────────────────────────────────────────────────
  group('다현 #1. 콜드 스타트 구인자 기본값 비동기 연동', () {
    test('직접 고친 이름은 유지하고, 안 고친 연락처는 프로필 값으로 채운다', () {
      final notifier = JobRegistrationNotifier(
        employerName: '홍길동',
        employerPhone: '010-1234-5678',
      );
      addTearDown(notifier.dispose);
      notifier.setEmployerName('내가 고친 이름');
      notifier.applyCompanyProfile(
        managerName: '박대표',
        phone: '010-5555-6666',
      );
      expect(notifier.state.employerName, '내가 고친 이름');
      expect(notifier.state.employerPhone, '010-5555-6666');
    });

    test('prefill로 채운 폼은 프로필 로드로 덮지 않는다', () {
      final now = DateTime.now();
      final notifier = JobRegistrationNotifier(
        employerName: '홍길동',
        employerPhone: '010-1234-5678',
      );
      addTearDown(notifier.dispose);
      notifier.applyPrefill(
        JobPrefillData(
          siteName: '기존 현장',
          trade: '목공',
          startDate: now,
          endDate: now.add(const Duration(days: 1)),
          employerName: '기존 구인자',
          employerPhone: '010-9999-8888',
        ),
      );
      notifier.applyCompanyProfile(
        managerName: '박대표',
        phone: '010-5555-6666',
      );
      expect(notifier.state.employerName, '기존 구인자');
      expect(notifier.state.employerPhone, '010-9999-8888');
    });

    testWidgets('콜드 스타트 직후 구인공고 추가 — 저장된 대표자명·대표 전화가 폼에 반영된다', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'ok_start_passed': true,
        'ok_first_run_guide_seen': true,
        'ok_company_profile': jsonEncode({
          'company_name': '봉담 인테리어',
          'biz_number': '',
          'regions': [
            {'sido': '경기', 'sigungu': '화성시'},
          ],
          'sido': '경기',
          'sigungu': '화성시',
          'manager_name': '박대표',
          'phone': '010-5555-6666',
        }),
      });

      await tester.binding.setSurfaceSize(const Size(800, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: JobRegistrationPage())),
      );
      await tester.pumpAndSettle();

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
    });

    testWidgets('로드가 끝나기 전에 이름을 직접 고치면 그 이름은 유지된다', (tester) async {
      final deferred = _DeferredCompanyProfile();

      await tester.binding.setSurfaceSize(const Size(800, 2600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [companyProfileProvider.overrideWith((ref) => deferred)],
          child: const MaterialApp(home: JobRegistrationPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('job-employer-name')))
            .controller!
            .text,
        '홍길동',
      );

      // 로드가 끝나기 전에 사용자가 이름을 직접 고친다.
      await tester.enterText(
        find.byKey(const Key('job-employer-name')),
        '내가 고친 이름',
      );
      await tester.pumpAndSettle();

      // 이제 업체 프로필 비동기 로드가 끝난다.
      deferred.completeLoad(
        CompanyProfile(
          companyName: '봉담 인테리어',
          managerName: '박대표',
          phone: '010-5555-6666',
          regions: const [(sido: '경기', sigungu: '화성시')],
        ),
      );
      await tester.pumpAndSettle();

      final name = tester.widget<TextField>(
        find.byKey(const Key('job-employer-name')),
      );
      final phone = tester.widget<TextField>(
        find.byKey(const Key('job-employer-phone')),
      );
      expect(name.controller!.text, '내가 고친 이름');
      expect(phone.controller!.text, '010-5555-6666');
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 5. `희망 구성` → `모집 등급` 문구 통일
  // ─────────────────────────────────────────────────────────────────
  group('다현 #2. 희망 구성 → 모집 등급 통일', () {
    test('지원자 관리·지원 확인 시트에 희망 구성 문구가 남아 있지 않다', () {
      final applicant = File(
        'lib/features/employer/job_manage/presentation/applicant_management_page.dart',
      ).readAsStringSync();
      final applySheet = File(
        'lib/features/worker/jobs/presentation/widgets/worker_apply_info_sheet.dart',
      ).readAsStringSync();
      expect(applicant.contains('희망 구성'), isFalse);
      expect(applySheet.contains("'희망 구성"), isFalse);
      expect(applicant.contains("'모집 등급'"), isTrue);
      expect(applySheet.contains("'모집 등급'"), isTrue);
    });

    testWidgets('지원자 관리 헤더 라벨이 모집 등급이다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.binding.setSurfaceSize(const Size(900, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const ApplicantManagementPage(jobId: 'job-3'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final label = tester.widget<Text>(
        find.byKey(const Key('applicant-desired-mix-label')),
      );
      expect(label.data, '모집 등급');
      expect(find.text('희망 구성'), findsNothing);
    });
  });
}

/// 업체 프로필 비동기 로드를 테스트가 원하는 시점에 끝내는 가짜 노티파이어.
class _DeferredCompanyProfile extends CompanyProfileNotifier {
  _DeferredCompanyProfile() {
    state = CompanyProfile(
      companyName: '봉담 인테리어',
      managerName: '홍길동',
      phone: '010-1234-5678',
      regions: const [(sido: '경기', sigungu: '화성시')],
    );
  }

  void completeLoad(CompanyProfile loaded) => state = loaded;
}
