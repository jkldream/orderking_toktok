import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/job_registration_page.dart';
import 'package:order_king/features/worker/jobs/application/worker_job_board_provider.dart';
import 'package:order_king/features/worker/profile/application/worker_profile_provider.dart';
import 'package:order_king/features/worker/team/application/team_role_provider.dart';
import 'package:order_king/features/worker/dashboard/presentation/worker_dashboard_page.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/widgets/job_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-19 — 정다현 님 피클 워커·문구 검수(P1~P3) + 팀장 지시(복수 등급 구인 ·
/// 워커 지원 등급 선택) 회귀 테스트.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  JobPostingMock poolJob({
    String id = 'job-pool-1',
    String siteName = '판교 주방 목공',
    List<SkillLevel> grades = const [SkillLevel.senior, SkillLevel.mid],
    int headcount = 1,
    int seniorWage = 250000,
    int midWage = 230000,
  }) {
    final now = DateTime.now();
    return JobPostingMock(
      id: id,
      siteName: siteName,
      tradeName: '목공',
      region: '경기 성남',
      skillLevel: grades.isEmpty ? SkillLevel.senior : grades.first,
      headcount: headcount,
      dailyWage: seniorWage > midWage ? seniorWage : midWage,
      gradeRequirements: [
        for (final g in grades)
          GradeRequirement(
            skillLevel: g,
            headcount: 0,
            dailyWageWon: g == SkillLevel.senior ? seniorWage : midWage,
          ),
      ],
      recruitGrades: grades,
      workStartDate: now.add(const Duration(days: 1)),
      workEndDate: now.add(const Duration(days: 3)),
      description: '복수 등급 공개 모집 공고',
      equipmentNeeded: const [],
      employer: Mocks.myEmployerBundle,
    );
  }

  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder navLabel(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  // ─────────────────────────────────────────────────────────────────
  // 1. 복수 등급 구인 & 워커 지원 등급 선택 (팀장 지시)
  // ─────────────────────────────────────────────────────────────────
  group('1. 복수 등급 구인 — 기공·준공 · 1명', () {
    test('공고 작성 — 모집 등급을 복수로 열고 총 인원 하나로 뽑는다', () {
      final n = JobRegistrationNotifier();
      addTearDown(n.dispose);
      n.setSiteName('판교 물류창고 목공');
      n.setTrade('목공');
      n.setAddress(region: '경기 성남', addressDetail: '성남시 분당구');
      n.selectPayment('당일');
      // 기본 선택 기공 + 준공 추가 → 기공·준공 중 1명
      n.toggleGradeSelected(SkillLevel.mid);
      n.setTotalHeadcount(1);
      n.setGradeWageManwon(SkillLevel.mid, 23);

      final job = n.buildJobPosting()!;
      expect(job.recruitGrades, [SkillLevel.senior, SkillLevel.mid]);
      expect(job.headcount, 1);
      expect(job.recruitGradeLabel, '기공·준공');
      expect(job.recruitHeadcountLabel, '기공·준공 · 1명');
      expect(job.dailyWageForGrade('기공'), 250000);
      expect(job.dailyWageForGrade('준공'), 230000);
      // 옛 등급별 정원(headcount>0)은 두지 않습니다.
      expect(job.gradeRequirements.every((r) => r.headcount == 0), isTrue);
    });

    testWidgets('공고 카드·상세에 `기공·준공 · 1명` 이 보인다', (tester) async {
      final job = poolJob();
      await tester.binding.setSurfaceSize(const Size(800, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: JobCard(job: job, expanded: true, onToggle: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 접힌 카드(등급 칩 + 지역·등급·인원 줄)와 펼친 상세 모두에 같은 표현.
      expect(find.textContaining('기공·준공 · 1명'), findsWidgets);
      expect(
        find.byKey(const Key('job-recruit-grade-headcount')),
        findsOneWidget,
      );
      expect(find.text('모집 등급'), findsOneWidget);
      expect(find.text('기공 일당 250,000원 · 준공 일당 230,000원'), findsOneWidget);
    });

    testWidgets('등록 화면 — 모집 등급 칩(복수 선택)과 총 모집 인원 조절이 있다', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 1600));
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

      for (final label in const ['기공', '준공', '초공']) {
        expect(find.byKey(Key('job-grade-chip-$label')), findsOneWidget);
      }
      expect(find.byKey(const Key('job-total-headcount-value')), findsOneWidget);

      // 준공을 추가로 켜면 일당 줄이 하나 더 생깁니다.
      await tester.tap(find.byKey(const Key('job-grade-chip-준공')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('job-grade-wage-기공')), findsOneWidget);
      expect(find.byKey(const Key('job-grade-wage-준공')), findsOneWidget);

      // 총 모집 인원을 2명으로
      await tester.tap(find.byKey(const Key('job-total-headcount-plus')));
      await tester.pumpAndSettle();
      expect(find.textContaining('모집 기공·준공 · 2명'), findsOneWidget);
    });

    test('워커 하향 지원 — 기공이 기공·준공 공고에 준공 자리로 지원한다', () {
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

      final n = container.read(applicationsProvider.notifier);
      // 내 등급(기공)에서 준공으로 낮춰 지원
      expect(
        applicableApplyGrades(job, '기공'),
        ['기공', '준공'],
      );
      expect(n.apply(job, phone: '010-1234-5678', techTier: '준공'),
          ApplyOutcome.applied);

      final app = container.read(applicationsProvider).single;
      expect(app.techTier, '준공');

      // 모집 등급(기공·준공) 안의 지원 등급이라 채용 경고 없음.
      expect(n.isHireGradeMismatch(job, app.techTier), isFalse);
      expect(n.hire(app.id), HireOutcome.hired);

      final contract = container
          .read(contractsProvider)
          .firstWhere((c) => c.id == 'contract-${app.id}');
      expect(contract.techTier, '준공');
      expect(contract.dailyWage, 230000); // 준공 일당
      expect(contract.gradeComposition, {'준공': 1});
    });

    test('채용 경고는 공고가 열어 둔 모집 등급 목록 밖의 지원 등급일 때만', () {
      final job = poolJob();
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [job], persist: false),
          ),
        ],
      );
      addTearDown(container.dispose);
      final n = container.read(applicationsProvider.notifier);

      expect(n.isHireGradeMismatch(job, '기공'), isFalse);
      expect(n.isHireGradeMismatch(job, '준공'), isFalse);
      expect(n.isHireGradeMismatch(job, '초공'), isTrue);
      // 등급별 자리도 총 정원 하나를 함께 씁니다.
      expect(n.seatsLeftForGrade(job, '준공'), 1);
      expect(n.seatsLeftForGrade(job, '초공'), 0);
    });

    test('상향 지원은 막는다 — 초공은 기공·준공 공고에 지원할 수 없다', () {
      final job = poolJob();
      expect(applicableApplyGrades(job, '초공'), isEmpty);
      expect(defaultApplyGrade(job, '초공'), '기공');

      final container = ProviderContainer(
        overrides: [
          workerProfileProvider.overrideWith((ref) => _JuniorProfile()),
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: [job], persist: false),
          ),
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(ref, initial: const [], persist: false),
          ),
        ],
      );
      addTearDown(container.dispose);
      final n = container.read(applicationsProvider.notifier);
      expect(
        n.apply(job, phone: '010-1234-5678', techTier: '기공'),
        ApplyOutcome.gradeAboveProfile,
      );
    });

    testWidgets('지원 전 확인 시트에서 지원 등급을 골라 지원한다 (기공 → 준공 자리)', (
      tester,
    ) async {
      final job = poolJob();
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(
              initialJobs: [job, ...Mocks.jobPostings],
              persist: false,
            ),
          ),
        ],
      );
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

      // 일감 게시판에서 새 공고를 엽니다 (최신순 맨 위).
      final card = find.text(job.siteName);
      await tester.scrollUntilVisible(
        card,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tapAt(tester, card);
      await tapAt(tester, find.text('지원하기'));

      expect(find.byKey(const Key('worker-apply-confirm-title')), findsOneWidget);
      expect(find.byKey(const Key('worker-apply-grade-기공')), findsOneWidget);
      expect(find.byKey(const Key('worker-apply-grade-준공')), findsOneWidget);
      // 초공은 내 등급(기공)보다 낮지만 공고가 열지 않았으므로 선택지에 없습니다.
      expect(find.byKey(const Key('worker-apply-grade-초공')), findsNothing);

      await tapAt(tester, find.byKey(const Key('worker-apply-grade-준공')));
      await tapAt(
        tester,
        find.byKey(const Key('worker-apply-confirm-submit')),
      );

      final app = container
          .read(applicationsProvider)
          .firstWhere((a) => a.jobId == job.id);
      expect(app.workerName, Mocks.myProfile.nickname);
      expect(app.techTier, '준공');
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 2. 팀 카드 등급별 인원수 — 같은 팀원은 한 번만 (부풀림 버그)
  // ─────────────────────────────────────────────────────────────────
  group('2. 팀 카드 인원수 중복 카운트 방지', () {
    testWidgets('업체에 보이는 팀 카드 — 날마다 센 인원이 아니라 사람 수로 센다', (
      tester,
    ) async {
      final container = ProviderContainer();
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
      await tapAt(tester, find.byKey(const Key('team-tab-jobs')));

      final card = find.byKey(const Key('team-employer-card'));
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();

      // 봉담 다가구주택 목공 · 4명 → 기공 2명 · 준공 1명 · 초공 1명 (전에는 12·5·5)
      expect(
        find.byKey(const Key('team-preview-grade-team-contract-1-기공')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('기공 2명')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('준공 1명')),
        findsWidgets,
      );
      expect(
        find.descendant(of: card, matching: find.text('초공 1명')),
        findsWidgets,
      );
      expect(find.textContaining('기공 12명'), findsNothing);

      // 동탄 빌라 목공 — 실제 배치된 2명(준공 1 · 초공 1), 전에는 4·4 (합 8명)
      expect(
        find.text('동탄 빌라 목공 · 팀장 봉담 목수 · 2명'),
        findsOneWidget,
      );
      expect(find.textContaining('준공 4명'), findsNothing);
      expect(find.textContaining('초공 4명'), findsNothing);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 3. 개인 구인·구직 현황 — 내 데이터만
  // ─────────────────────────────────────────────────────────────────
  group('3. 개인 구인구직 내 데이터만', () {
    test('목업의 다른 작업자 지원·계약은 개인 구인구직에 섞이지 않는다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final board = container.read(workerJobBoardProvider);
      // 목업 지원(app-1 김성호 등)은 내 것이 아닙니다.
      expect(board.rows.any((r) => r.siteName == '망원동 오피스텔 인테리어'),
          isFalse);
      expect(board.of(WorkerJobStage.applied), isEmpty);
      // 내 데모 계약(대성인테리어·한빛건설·영통종합인테리어)은 그대로.
      expect(board.rows.map((r) => r.employerName), contains('한빛건설'));

      // 내가 지원하면 그때 내 구인구직에 올라온다.
      final n = container.read(applicationsProvider.notifier);
      final job5 = container
          .read(jobBoardJobsProvider)
          .firstWhere((j) => j.id == 'job-5');
      expect(n.hasApplied('job-5'), isFalse);
      expect(n.apply(job5, phone: '010-1234-5678'), ApplyOutcome.applied);
      expect(n.hasApplied('job-5'), isTrue);
      final after = container.read(workerJobBoardProvider);
      expect(
        after.of(WorkerJobStage.applied).map((r) => r.siteName),
        ['송도 카페 샷시'],
      );
      // 여전히 다른 작업자 지원은 없다.
      expect(after.rows.any((r) => r.siteName == '망원동 오피스텔 인테리어'),
          isFalse);
    });

    test('다른 작업자 지원만 있는 공고는 내가 지원한 것으로 보지 않는다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final n = container.read(applicationsProvider.notifier);
      // job-3 은 목업의 오세영·이현우 지원만 있습니다.
      expect(n.hasApplied('job-3'), isFalse);
      expect(n.statusForJob('job-3'), isNull);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 4. 팀 구인구직 입금대기 — 분모가 계약 인원과 같다
  // ─────────────────────────────────────────────────────────────────
  group('4. 팀 정산 분모 일치', () {
    test('동탄 빌라 목공(팀 3명)의 정산 확인 분모가 팀 전체 4명이 아니라 3명', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final board = container.read(workerTeamJobBoardProvider);
      final ended = board.rows.firstWhere(
        (r) => r.id.contains('team-contract-2'),
      );
      expect(ended.stage, WorkerJobStage.paymentDue);
      expect(ended.teamNote, contains('팀 정산 확인 0/3명'));
      expect(ended.teamNote, isNot(contains('/4명')));
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 5. 옛 탭명 · 내부 용어 · 개발 문구 미노출
  // ─────────────────────────────────────────────────────────────────
  group('5. 옛 용어·개발 문구', () {
    test('사용자에게 보이는 문자열에 옛 탭명·내부 설계 용어·개발 문구가 없다', () {
      const banned = [
        '내 스케줄',
        '닉네임 덩어리',
        '다음 단계에서 붙입니다',
        '하십시오',
        '* 품수 변경',
      ];
      final hits = <String>[];
      for (final file in Directory('lib').listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if (line.trimLeft().startsWith('//')) continue;
          final code = line.contains('//')
              ? line.substring(0, line.indexOf('//'))
              : line;
          for (final word in banned) {
            if (code.contains(word)) hits.add('${file.path}:${i + 1}: $line');
          }
        }
      }
      expect(hits, isEmpty, reason: hits.join('\n'));
    });

    testWidgets('개인 탭 — 안심 서류 안내가 스펙 1.10 문구로 바뀌었다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(modeProvider.notifier).setMode(AppMode.worker);
      await tester.binding.setSurfaceSize(const Size(420, 1700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const OrderKingApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tapAt(tester, navLabel('개인'));

      final scroll = find
          .descendant(
            of: find.byType(WorkerDashboardPage),
            matching: find.byType(Scrollable),
          )
          .first;
      final notice = find.textContaining('안심 서류(신분증·통장·안전교육)는 앱에 저장하지 않고');
      await tester.scrollUntilVisible(notice, 300, scrollable: scroll);
      await tester.pumpAndSettle();
      expect(notice, findsOneWidget);
      expect(find.textContaining('다음 단계에서 붙입니다'), findsNothing);
    });

    testWidgets('My — 이력 안내가 `내 평판 카드` 표현을 쓰고 `내 스케줄`·`닉네임 덩어리`를 쓰지 않는다', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(modeProvider.notifier).setMode(AppMode.worker);
      await tester.binding.setSurfaceSize(const Size(420, 1700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const OrderKingApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tapAt(tester, navLabel('My'));

      expect(
        find.text('내 평판 카드 상세에 활동 시각을 보여 줍니다'),
        findsOneWidget,
      );
      expect(find.textContaining('닉네임 덩어리'), findsNothing);
      expect(find.textContaining('내 스케줄'), findsNothing);
    });

    testWidgets('팀원 화면 문구 — 배너와 공고·초대 카드가 같은 기준을 말한다', (tester) async {
      final container = ProviderContainer();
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
      // 팀원 화면으로 (검수용 전환은 My 맨 아래에 있음)
      container.read(cachedTeamLeaderIdProvider.notifier).becomeMember('한빛소장');
      await tester.pumpAndSettle();
      expect(
        find.textContaining('팀원 화면 — 팀장 오더 일정과 내 일정·내 정산은 보이고'),
        findsOneWidget,
      );
      await tapAt(tester, find.byKey(const Key('team-tab-jobs')));
      expect(
        find.textContaining('팀원 화면에서는 팀장 오더 일정과 내 일정만 보이고'),
        findsWidgets,
      );
      expect(find.textContaining('팀장 오더 일정만 보이고'), findsNothing);
      // 팀원에게는 공고 `지원 가능` 대신 `팀장 지원 가능`.
      expect(find.text('지원 가능'), findsNothing);
      expect(find.text('팀장 지원 가능'), findsWidgets);
    });
  });

  // ─────────────────────────────────────────────────────────────────
  // 6. 서브 화면 주소 — 진입·뒤로가기
  // ─────────────────────────────────────────────────────────────────
  group('6. 서브 화면 주소', () {
    testWidgets('구인·구직 현황으로 들어가면 주소에 그 경로가 남고, 뒤로 오면 홈 탭 주소다', (
      tester,
    ) async {
      final urls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.navigation,
        (call) async {
          if (call.method == 'routeInformationUpdated') {
            final args = call.arguments as Map;
            urls.add('${args['uri']}');
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.navigation,
          null,
        ),
      );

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
      await tapAt(tester, navLabel('개인'));
      expect(urls.last, '/home?mode=worker&tab=1');

      // 서브 화면 진입 — 주소가 `#/home`으로 덮이지 않고 그 경로가 됩니다.
      await tester.tap(find.byKey(const Key('personal-jobseeking-button')));
      await tester.pumpAndSettle();
      expect(urls.last, '/jobs/my-applications?scope=personal');

      // 뒤로 — 홈의 그 탭 주소로 돌아옵니다.
      await tester.tap(find.byTooltip('뒤로'));
      await tester.pumpAndSettle();
      expect(urls.last, '/home?mode=worker&tab=1');
    });
  });
}

class _JuniorProfile extends WorkerProfileNotifier {
  _JuniorProfile() {
    state = const WorkerProfile(
      name: '봉담 목수',
      trade: '목공',
      skillTier: '초공',
      phone: '010-1234-5678',
    );
  }
}
