import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/persistence/ok_local_codec.dart';
import 'package:order_king/core/persistence/ok_local_store.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/employer/job_manage/presentation/applicant_management_page.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/job_registration_page.dart';
import 'package:order_king/features/employer/job_register/presentation/widgets/register_select_chip.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-19 팀장 확정 3건 회귀 테스트.
///
/// 1. 18개 공종별 동적 준비물 칩 3개(1줄 컷) + 전 공종 공통 `장비일체(장비대 별도)` 단독 1줄
/// 2. 정원 충족 자동 마감 통일 — `filled` + 남은 미확정 지원·제안 `만료 · 모집 마감` 자동 정리
///    (별도 알림 없음) + 지원자 관리 `모집 마감` 배지·액션 버튼 숨김
/// 3. 시드 데이터 마감 공고 지원자 상태 정리 + 기기 저장값 복원 정규화
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 1. 18개 공종별 동적 준비물
  // ─────────────────────────────────────────────────────────────────
  group('18개 공종별 1줄 컷 준비물', () {
    const expected = <String, List<String>>{
      '철거': ['오함마·빠루', '방진마스크', '보안경'],
      '샷시': ['실리콘건', '레벨기', '임팩트드릴'],
      '설비': ['파이프커터', '파이프렌치', '레벨기'],
      '금속': ['그라인더', '용접장갑', '차광마스크'],
      '유리': ['실리콘건', '유리흡착기', '레벨기'],
      '목공': ['우마(발판)', '타카 세트', '레벨기'],
      '전기': ['테스터기', '절연드라이버', '전동드릴'],
      '에어컨': ['플레어툴', '동관커터', '해머드릴'],
      '소방': ['줄자', '파이프커터', '전동드릴'],
      '타일': ['타일절단기', '레벨기', '톱니헤라'],
      '필름': ['시공칼', '헤라', '히팅건'],
      '도장': ['롤러', '평붓', '퍼티·헤라'],
      '도배': ['도배칼', '정배솔', '우마(발판)'],
      '바닥재': ['톱니헤라', '고무망치', '레벨기'],
      '싱크대': ['임팩트드릴', '홀커터', '실리콘건'],
      '간판': ['해머드릴', '실리콘건', '레벨기'],
      '준공청소': ['유리스크래퍼', '고무장갑', '사다리'],
      '기타': ['우마(발판)', '타카 세트', '레벨기'],
    };

    test('18개 공종 모두 추천 준비물이 정확히 3개씩이고 공통 칩은 별도다', () {
      expect(Mocks.registerTradeOptions.length, 18);
      expect(Mocks.registerEquipmentByTrade.keys.toSet(),
          Mocks.registerTradeOptions.toSet());
      for (final trade in Mocks.registerTradeOptions) {
        expect(
          Mocks.registerEquipmentForTrade(trade),
          expected[trade],
          reason: '$trade 추천 준비물 3개',
        );
        expect(expected[trade]!.length, 3, reason: '$trade 1줄 컷 3개');
        expect(expected[trade]!, isNot(contains(Mocks.commonEquipmentChip)));
      }
      expect(Mocks.commonEquipmentChip, '장비일체(장비대 별도)');
      expect(Mocks.registerEquipmentForTrade(null), isEmpty);
    });

    test('setTrade — 공종을 바꾸면 앞 공종 추천 칩만 걷어내고 공통·직접 입력은 남긴다', () {
      final notifier = JobRegistrationNotifier();
      addTearDown(notifier.dispose);

      notifier.setTrade('목공');
      notifier.toggleEquipment('타카 세트');
      notifier.toggleEquipment('레벨기');
      notifier.toggleEquipment(Mocks.commonEquipmentChip);
      notifier.addEquipment('내 연장');

      // 목공 → 타일: 레벨기는 두 공종 공통 추천이라 유지, 타카 세트만 걷어냄.
      notifier.setTrade('타일');
      expect(
        notifier.state.equipmentSelected,
        {'레벨기', Mocks.commonEquipmentChip, '내 연장'},
      );

      // 타일 → 전기: 레벨기도 걷어냄. 공통 칩과 직접 입력은 유지.
      notifier.setTrade('전기');
      expect(
        notifier.state.equipmentSelected,
        {Mocks.commonEquipmentChip, '내 연장'},
      );
      expect(notifier.state.tradeName, '전기');
    });

    testWidgets('360dp — 18개 공종 모두 추천 칩 3개가 1줄이고 장비일체는 단독 1줄이다', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.binding.setSurfaceSize(const Size(360, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const JobRegistrationPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 03 준비물 섹션까지 내려 탐색한다.
      await tester.scrollUntilVisible(
        find.text('준비물 및 상세내용'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('job-equipment-trade-hint')),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      final notifier = container.read(jobRegistrationProvider.notifier);
      // 공종을 아직 고르지 않으면 안내 문구만 보인다.
      expect(find.byKey(const Key('job-equipment-trade-hint')), findsOneWidget);

      notifier.setTrade('목공');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('job-equipment-trade-row')),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      final commonChip = find.byKey(const Key('job-equipment-common-chip'));

      for (final trade in Mocks.registerTradeOptions) {
        notifier.setTrade(trade);
        await tester.pumpAndSettle();

        final chips = Mocks.registerEquipmentForTrade(trade);
        final row = find.byKey(const Key('job-equipment-trade-row'));
        expect(row, findsOneWidget, reason: '$trade 추천 줄');

        // 이 공종의 3개 칩만 추천 줄 안에 있다.
        final rowChips = find.descendant(
          of: row,
          matching: find.byType(RegisterSelectChip),
        );
        expect(rowChips, findsNWidgets(3), reason: '$trade 칩 3개');
        for (final chip in chips) {
          expect(
            find.descendant(of: row, matching: find.byKey(Key('job-equipment-trade-$chip'))),
            findsOneWidget,
            reason: '$trade · $chip',
          );
        }
        // 공통 칩은 추천 줄 안이 아니라 아래 단독 1줄이다.
        expect(
          find.descendant(of: row, matching: find.text(Mocks.commonEquipmentChip)),
          findsNothing,
        );
        expect(commonChip, findsOneWidget);
        expect(
          find.descendant(of: commonChip, matching: find.text(Mocks.commonEquipmentChip)),
          findsOneWidget,
        );

        final rects = [
          for (final chip in chips)
            tester.getRect(find.byKey(Key('job-equipment-trade-$chip'))),
        ];
        for (final rect in rects) {
          expect(
            rect.top,
            closeTo(rects.first.top, 0.5),
            reason: '$trade 칩 3개가 1줄에 들어가야 한다',
          );
          expect(rect.bottom, closeTo(rects.first.bottom, 0.5));
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(360));
        }
        expect(rects[1].left, greaterThan(rects[0].right - 0.5));
        expect(rects[2].left, greaterThan(rects[1].right - 0.5));

        final rowRect = tester.getRect(row);
        final commonRect = tester.getRect(commonChip);
        expect(
          commonRect.top,
          greaterThanOrEqualTo(rowRect.bottom - 0.5),
          reason: '$trade — 장비일체 칩은 추천 줄 아래 별도 1줄',
        );
        expect(tester.takeException(), isNull, reason: '$trade 360dp 넘침 없음');
      }

      // 칩을 누르면 선택되고 공통 칩도 따로 토글된다.
      notifier.setTrade('목공');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('job-equipment-trade-레벨기')));
      await tester.pumpAndSettle();
      expect(container.read(jobRegistrationProvider).equipmentSelected,
          contains('레벨기'));
      await tester.tap(commonChip);
      await tester.pumpAndSettle();
      expect(container.read(jobRegistrationProvider).equipmentSelected,
          contains(Mocks.commonEquipmentChip));
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 2. 정원 충족 자동 마감 통일
  // ─────────────────────────────────────────────────────────────────
  group('정원 충족 자동 마감 통일', () {
    test('hire()로 정원이 차면 filled + 남은 제안이 만료 · 모집 마감, 추가 알림 없음', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final apps = container.read(applicationsProvider.notifier);
      final jobs = container.read(jobBoardJobsProvider.notifier);
      final notesBefore = container.read(notificationCenterProvider).items.length;

      expect(apps.byId('app-2')!.status, ApplicationStatus.offered);
      expect(apps.hire('app-3', allowGradeMismatch: true), HireOutcome.hired);

      expect(jobs.byId('job-3')!.status, JobPostStatus.filled);
      final left = apps.byId('app-2')!;
      expect(left.status, ApplicationStatus.expired);
      expect(left.expireReason, ApplicationExpireReason.headcountFilled);
      expect(left.expireReason!.label, '모집 마감');

      // 채용 확정 알림 한 줄만 — 만료 정리는 조용히(알림 없음).
      final added = container.read(notificationCenterProvider).items.length -
          notesBefore;
      expect(added, 1);
      expect(
        container.read(notificationCenterProvider).items.first.kind,
        AlertKind.applicationHired,
      );
      expect(
        container
            .read(notificationCenterProvider)
            .items
            .where((n) => n.kind == AlertKind.offerClosed),
        isEmpty,
      );
    });

    test('acceptOffer()로 정원이 차도 남은 제안이 만료 · 모집 마감이 된다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final apps = container.read(applicationsProvider.notifier);

      // 오세영(제안 보냄)에게 간 support 그대로 + 이현우에게도 제안 → 둘 다 제안 보냄.
      expect(apps.sendOffers('job-3', ['app-3']), hasLength(1));
      expect(apps.acceptOffer('app-3'), OfferAcceptOutcome.confirmed);

      expect(
        container.read(jobBoardJobsProvider).firstWhere((j) => j.id == 'job-3').status,
        JobPostStatus.filled,
      );
      expect(apps.byId('app-3')!.status, ApplicationStatus.hired);
      final left = apps.byId('app-2')!;
      expect(left.status, ApplicationStatus.expired);
      expect(left.expireReason, ApplicationExpireReason.headcountFilled);
      expect(left.expireReason!.label, '모집 마감');
    });

    testWidgets('지원자 관리 — 정원 충족 자동 마감 후 모집 마감 배지, 액션 버튼 숨김', (
      tester,
    ) async {
      final now = DateTime.now();
      final job = JobPostingMock(
        id: 'job-autoclose',
        siteName: '정원 충족 자동 마감 현장',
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
      );
      JobApplication pending(
        String id,
        String name,
        ApplicationStatus status,
      ) => JobApplication(
        id: id,
        jobId: job.id,
        workerName: name,
        trade: '도배',
        techTier: '초공',
        phone: '010-0000-0000',
        appliedAt: now,
        status: status,
        offerSentAt: status == ApplicationStatus.offered ? now : null,
      );

      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(
              initialJobs: [job],
              persist: false,
              onJobClosed: (jobId) => ref
                  .read(applicationsProvider.notifier)
                  .expireOpenForJob(jobId),
            ),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(
              ref,
              initial: [
                pending('a-applied', '이현우', ApplicationStatus.applied),
                pending('a-offered', '오세영', ApplicationStatus.offered),
              ],
              persist: false,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(modeProvider.notifier).setMode(AppMode.order);

      await tester.binding.setSurfaceSize(const Size(900, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const ApplicantManagementPage(jobId: 'job-autoclose'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 채용 전 — 액션 버튼이 있다.
      expect(find.widgetWithText(ElevatedButton, '채용'), findsNWidgets(2));
      expect(find.widgetWithText(OutlinedButton, '제안'), findsWidgets);
      expect(find.widgetWithText(OutlinedButton, '거절'), findsWidgets);

      // 이현우(지원) 채용 → 정원 1명 충족 → 자동 마감.
      await tester.tap(find.widgetWithText(ElevatedButton, '채용').first);
      await tester.pumpAndSettle();

      final apps = container.read(applicationsProvider.notifier);
      expect(
        container.read(jobBoardJobsProvider).first.status,
        JobPostStatus.filled,
      );
      expect(apps.byId('a-offered')!.status, ApplicationStatus.expired);
      expect(
        apps.byId('a-offered')!.expireReason,
        ApplicationExpireReason.headcountFilled,
      );

      // 상단 모집 마감 배지·문구.
      expect(find.byKey(const Key('applicant-job-closed-badge')), findsOneWidget);
      expect(find.text('모집 마감'), findsOneWidget);
      // 남은 대기 지원은 `만료 · 모집 마감`.
      expect(find.text('만료 · 모집 마감'), findsOneWidget);
      // 제안·채용·거절 버튼은 사라진다.
      expect(find.widgetWithText(ElevatedButton, '채용'), findsNothing);
      expect(find.widgetWithText(OutlinedButton, '제안'), findsNothing);
      expect(find.widgetWithText(OutlinedButton, '거절'), findsNothing);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 3. 시드 상태 일치 + 저장값 복원 정규화
  // ─────────────────────────────────────────────────────────────────
  group('시드 마감 공고 지원자 상태 정리', () {
    test('시드 — 마감·정원 충족·지난 공고에는 미확정 지원·제안이 없다', () {
      final now = DateTime.now();
      final jobs = Mocks.jobPostings;
      final apps = Mocks.applications;

      final job1 = jobs.firstWhere((j) => j.id == 'job-1');
      expect(job1.status, JobPostStatus.filled, reason: '정원 충족(2/2) 시드');
      final app10 = apps.firstWhere((a) => a.id == 'app-10');
      expect(app10.status, ApplicationStatus.expired);
      expect(app10.expireReason, ApplicationExpireReason.headcountFilled);
      expect(app10.expireReason!.label, '모집 마감');

      for (final job in jobs) {
        final jobApps = apps.where((a) => a.jobId == job.id).toList();
        final hired = jobApps.where((a) => a.status.isHired).length;
        final full = hired >= job.headcount;
        final inactive = job.status != JobPostStatus.open || job.isPastOn(now);
        if (!inactive && !full) continue;
        expect(
          jobApps.where((a) => a.status.isOpen),
          isEmpty,
          reason: '${job.id}(${job.siteName}) 마감·정원충족·지난 공고에 대기 지원이 남으면 안 된다',
        );
      }

      // 분당 아파트 도배는 공고 중 — 진행 중 제안·지원 흐름 목업 유지 (C).
      final job3 = jobs.firstWhere((j) => j.id == 'job-3');
      expect(job3.status, JobPostStatus.open);
      expect(job3.isRecruitActiveOn(now), isTrue);
      expect(apps.firstWhere((a) => a.id == 'app-2').status, ApplicationStatus.offered);
      expect(apps.firstWhere((a) => a.id == 'app-3').status, ApplicationStatus.applied);
    });

    test('기기 저장값 복원 시 마감·지난·정원 충족 공고의 대기 지원을 만료 · 모집 마감으로 정리한다', () async {
      final now = DateTime.now();
      // 옛 저장값 재현:
      // · job-1 은 정원 2/2 를 채웠는데 status 가 아직 open + 늦은 지원(app-10)이 살아 있음
      // · job-3 은 예전에 공고 마감(closed)했는데 오세영·이현우가 대기로 남아 있음
      // · job-4 는 근무일이 지나 자동 마감된 지난 공고인데 정대현·문태수 지원이 살아 있음
      final storedJobs = [
        for (final j in Mocks.jobPostings)
          (switch (j.id) {
            'job-1' => j.copyWith(status: JobPostStatus.open),
            'job-3' => j.copyWith(status: JobPostStatus.closed),
            'job-4' => j.copyWith(
              workStartDate: now.subtract(const Duration(days: 2)),
              workEndDate: now.subtract(const Duration(days: 1)),
            ),
            _ => j,
          }).toJson(),
      ];
      // app-10 은 옛 저장값처럼 `지원` 상태로 되돌립니다.
      final storedApps = [
        for (final a in Mocks.applications)
          if (a.id == 'app-10')
            JobApplication(
              id: a.id,
              jobId: a.jobId,
              workerName: a.workerName,
              trade: a.trade,
              techTier: a.techTier,
              phone: a.phone,
              intro: a.intro,
              appliedAt: a.appliedAt,
              status: ApplicationStatus.applied,
            ).toJson()
          else
            a.toJson(),
      ];

      SharedPreferences.setMockInitialValues({
        'ok_start_passed': true,
        'ok_first_run_guide_seen': true,
        OkLocalStore.jobsKey: jsonEncode(storedJobs),
        OkLocalStore.applicationsKey: jsonEncode(storedApps),
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(jobBoardJobsProvider);
      container.read(applicationsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      final apps = container.read(applicationsProvider.notifier);
      final jobs = container.read(jobBoardJobsProvider.notifier);

      // job-1 — 정원 충족으로 filled, 남은 지원 app-10 은 만료 · 모집 마감.
      expect(jobs.byId('job-1')!.status, JobPostStatus.filled);
      expect(apps.byId('app-10')!.status, ApplicationStatus.expired);
      expect(apps.byId('app-10')!.expireReason,
          ApplicationExpireReason.headcountFilled);
      // 확정·거절·이미 만료된 건은 건드리지 않는다.
      expect(apps.byId('app-1')!.status, ApplicationStatus.hired);
      expect(apps.byId('app-8')!.status, ApplicationStatus.hired);
      expect(apps.byId('app-9')!.expireReason,
          ApplicationExpireReason.alreadyFilled);

      // job-3(마감) — 오세영(제안)·이현우(지원) 모두 만료 · 모집 마감.
      for (final id in ['app-2', 'app-3']) {
        expect(apps.byId(id)!.status, ApplicationStatus.expired, reason: id);
        expect(apps.byId(id)!.expireReason,
            ApplicationExpireReason.headcountFilled, reason: id);
        expect(apps.byId(id)!.expireReason!.label, '모집 마감');
      }

      // job-4(지난 공고) — 정대현·문태수 지원도 만료 · 모집 마감.
      for (final id in ['app-6', 'app-7']) {
        expect(apps.byId(id)!.status, ApplicationStatus.expired, reason: id);
        expect(apps.byId(id)!.expireReason,
            ApplicationExpireReason.headcountFilled, reason: id);
      }
      // 거절된 지원은 그대로.
      expect(apps.byId('app-4')!.status, ApplicationStatus.rejected);
    });
  });
}

extension on JobPostingMock {
  Map<String, dynamic> toJson() => OkLocalCodec.jobToJson(this);
}

extension on JobApplication {
  Map<String, dynamic> toJson() => OkLocalCodec.applicationToJson(this);
}
