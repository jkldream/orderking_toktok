import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/persistence/ok_local_codec.dart';
import 'package:order_king/core/persistence/ok_local_store.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/presentation/job_board_page.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/job_registration_page.dart';
import 'package:order_king/features/worker/jobs/application/worker_job_status.dart';
import 'package:order_king/features/worker/jobs/presentation/job_seeking_history_page.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-19 마지막 재검수 잔여 2건 회귀 테스트 —
/// ① 업체 `01 현장 선택`: 공고와 1:1인 저장 현장 시드의 기본 주소·좌표, 복제·최근
///    공고 자동 매칭(`청담 빌라 전기`까지), 기기에 남은 옛 저장 현장 백필.
/// ② 워커 문구 `구인·구직` 통일 + 데모 인맥 2차 정렬(기공→준공→초공) 날짜 샘플.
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
    Size size = const Size(900, 1600),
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

  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  JobPostingMock jobOf(String id) =>
      Mocks.jobPostings.firstWhere((j) => j.id == id);

  EmployerSiteMock oldSite({
    String id = 'site-job-old',
    String name = '청담 빌라 전기',
    String address = '',
  }) {
    final now = DateTime.now();
    return EmployerSiteMock(
      id: id,
      siteName: name,
      address: address,
      startDate: now.add(const Duration(days: 7)),
      endDate: now.add(const Duration(days: 9)),
      rainbowIndex: 4,
      processes: [
        SiteProcessMock(
          id: 'proc-old',
          name: '전기',
          startDate: now.add(const Duration(days: 7)),
          endDate: now.add(const Duration(days: 9)),
          seniorHeadcount: 1,
          seniorWageWon: 320000,
          plannedDays: 3,
        ),
      ],
    );
  }

  // ────────────────────────────────────────────────────────────────
  // 1. 저장 현장 시드 — 공고 job-1~job-5와 1:1, 주소·좌표가 들어 있다
  // ────────────────────────────────────────────────────────────────
  group('1. 저장 현장 시드 주소·좌표', () {
    test('내 구인공고 job-1~job-5에 1:1 저장 현장 시드가 있고 주소·좌표가 같다', () {
      for (final id in ['job-1', 'job-2', 'job-3', 'job-4', 'job-5']) {
        final job = jobOf(id);
        expect(job.siteId, isNotEmpty, reason: '$id siteId');
        final site = Mocks.sites.firstWhere((s) => s.id == job.siteId);
        expect(site.siteName, job.siteName);
        expect(site.address, job.addressDetail);
        expect(site.latitude, job.latitude);
        expect(site.longitude, job.longitude);
        expect(site.jobId, job.id);
      }
    });

    test('청담 빌라 전기 저장 현장에 기본 주소·좌표가 들어 있다', () {
      final site = Mocks.sites.firstWhere((s) => s.siteName == '청담 빌라 전기');
      expect(site.id, 'site-job-4');
      expect(site.address, '서울특별시 강남구 역삼동 123-45');
      expect(site.latitude, 37.5006);
      expect(site.longitude, 127.0366);
    });

    test('모든 저장 현장 시드에 기본 주소와 좌표가 있다', () {
      for (final site in Mocks.sites) {
        expect(site.address.trim(), isNotEmpty, reason: site.id);
        expect(site.latitude, isNotNull, reason: site.id);
        expect(site.longitude, isNotNull, reason: site.id);
      }
    });

    test('좌표는 저장(JSON)하고 다시 읽어도 그대로다', () {
      final site = Mocks.sites.firstWhere((s) => s.id == 'site-job-4');
      final restored = OkLocalCodec.siteFromJson(OkLocalCodec.siteToJson(site));
      expect(restored, isNotNull);
      expect(restored!.latitude, 37.5006);
      expect(restored.longitude, 127.0366);
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 2. 복제·최근 공고 매칭 — siteId → 현장명+주소 → 현장명
  // ────────────────────────────────────────────────────────────────
  group('2. 청담 빌라 전기 자동 연결', () {
    test('matchSavedSiteForPrefill — siteId, 현장명+주소, 현장명 순으로 찾는다', () {
      final job = jobOf('job-4');
      final sites = Mocks.sites;

      // ① siteId(projectId) 일치
      final byId = matchSavedSiteForPrefill(JobPrefillData.fromJob(job), sites);
      expect(byId?.id, 'site-job-4');

      // ② siteId가 비어 있어도 현장명+기본 주소가 같으면 연결
      final noIdJob = job.copyWith(siteId: '');
      final byNameAddress = matchSavedSiteForPrefill(
        JobPrefillData.fromJob(noIdJob),
        sites,
      );
      expect(byNameAddress?.id, 'site-job-4');

      // ③ 옛 저장 현장처럼 주소가 비어 있어도 현장명이 같으면 연결
      final legacy = [oldSite()];
      final byName = matchSavedSiteForPrefill(
        JobPrefillData.fromJob(noIdJob),
        legacy,
      );
      expect(byName?.id, 'site-job-old');

      // 이름이 다르면 연결하지 않는다
      final other = [oldSite(name: '다른 현장')];
      expect(
        matchSavedSiteForPrefill(JobPrefillData.fromJob(noIdJob), other),
        isNull,
      );
    });

    testWidgets('청담 빌라 전기 공고 복제 — 기존 현장 불러오기로 열리고 주소·좌표가 채워진다', (
      tester,
    ) async {
      final job = jobOf('job-4');
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(jobRegistrationPrefillProvider.notifier).state =
          JobPrefillData.fromJob(job);

      await pumpPage(tester, const JobRegistrationPage(), container: container);

      final form = container.read(jobRegistrationProvider);
      expect(form.savedSiteMode, isTrue);
      expect(form.siteId, 'site-job-4');
      expect(form.siteName, '청담 빌라 전기');
      expect(form.region, '서울 강남');
      expect(form.addressDetail, '서울특별시 강남구 역삼동 123-45');
      expect(form.latitude, 37.5006);
      expect(form.longitude, 127.0366);
      expect(
        find.byKey(ValueKey('job-saved-site-picker-site-job-4-${Mocks.sites.length}')),
        findsOneWidget,
      );
    });

    testWidgets('최근 공고 불러오기 — 주소가 빈 옛 저장 현장도 현장명으로 연결된다', (
      tester,
    ) async {
      final site = oldSite(id: 'site-legacy-chungdam');
      final job = jobOf('job-4').copyWith(id: 'job-recent-chungdam', siteId: '');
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
        size: const Size(420, 1700),
      );
      await tapAt(tester, find.byKey(const Key('job-recent-load')));
      await tapAt(
        tester,
        find.byKey(const Key('job-recent-job-recent-chungdam')),
      );

      final form = container.read(jobRegistrationProvider);
      expect(form.savedSiteMode, isTrue);
      expect(form.siteId, 'site-legacy-chungdam');
      // 저장 현장에 주소가 없으므로 공고 prefill의 주소·좌표가 그대로 남는다.
      expect(form.addressDetail, '서울특별시 강남구 역삼동 123-45');
      expect(form.latitude, 37.5006);
    });

    testWidgets('저장 현장 목록이 바뀌어 siteId가 옛 현장 id와 달라도 같은 이름의 현장이 골라져 보인다', (
      tester,
    ) async {
      // 기기에 남은 옛 현장(id 다름)으로 목록이 바뀐 뒤에도 siteId가 시드 id로 남은 경우.
      final site = oldSite(id: 'site-legacy-seed');
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(initialSites: [site]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await pumpPage(tester, const JobRegistrationPage(), container: container);

      container.read(jobRegistrationProvider.notifier)
        ..linkSavedSite('site-job-4')
        ..setSiteName('청담 빌라 전기');
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('job-saved-site-picker-site-legacy-seed-1')),
        findsOneWidget,
      );
      expect(find.text('청담 빌라 전기'), findsWidgets);
    });

    testWidgets('기존 현장 불러오기에서 청담 빌라 전기를 고르면 주소·좌표가 채워진다', (
      tester,
    ) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await pumpPage(tester, const JobRegistrationPage(), container: container);

      await tapAt(tester, find.byKey(const Key('job-site-mode-saved')));
      await tapAt(
        tester,
        find.byKey(ValueKey('job-saved-site-picker--${Mocks.sites.length}')),
      );
      await tapAt(tester, find.text('청담 빌라 전기').last);

      final form = container.read(jobRegistrationProvider);
      expect(form.siteId, 'site-job-4');
      expect(form.siteName, '청담 빌라 전기');
      expect(form.region, '서울 강남');
      expect(form.addressDetail, '서울특별시 강남구 역삼동 123-45');
      expect(form.latitude, 37.5006);
      expect(form.longitude, 127.0366);
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 3. 기기에 남은 옛 저장 현장·공고 백필
  // ────────────────────────────────────────────────────────────────
  group('3. 기기에 남은 옛 데이터 백필', () {
    test('주소 없는 옛 청담 빌라 전기 현장은 시드에서 주소·좌표를 채우고 중복을 만들지 않는다', () async {
      final legacy = oldSite(id: 'site-job-1729999999999');
      final legacyJson = OkLocalCodec.siteToJson(legacy)
        ..remove('lat')
        ..remove('lng');
      SharedPreferences.setMockInitialValues({
        OkLocalStore.sitesKey: jsonEncode([legacyJson]),
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(employerSitesProvider);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final sites = container.read(employerSitesProvider).sites;
      final chungdam =
          sites.where((s) => s.siteName == '청담 빌라 전기').toList();
      // 이름이 같은 목업 현장(site-job-4)을 또 넣지 않고, 기기에 남은 현장을 그대로 씁니다.
      expect(chungdam, hasLength(1));
      expect(chungdam.single.id, 'site-job-1729999999999');
      expect(chungdam.single.address, '서울특별시 강남구 역삼동 123-45');
      expect(chungdam.single.latitude, 37.5006);
      expect(chungdam.single.longitude, 127.0366);
      // 다른 공고 시드 현장(job-1~3, 5)은 빠진 채로 함께 들어옵니다.
      expect(sites.any((s) => s.id == 'site-job-1'), isTrue);
      expect(sites.any((s) => s.id == 'site-job-5'), isTrue);
    });

    test('기기에 남은 옛 목업 공고(siteId 없음)는 시드의 siteId를 채운다', () async {
      final legacyJob = OkLocalCodec.jobToJson(jobOf('job-4').copyWith(siteId: ''));
      SharedPreferences.setMockInitialValues({
        OkLocalStore.jobsKey: jsonEncode([legacyJob]),
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(jobBoardJobsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final job = container
          .read(jobBoardJobsProvider)
          .firstWhere((j) => j.id == 'job-4');
      expect(job.siteId, 'site-job-4');
    });

    test('공고 등록으로 현장을 만들면 주소·좌표·jobId가 함께 저장된다', () {
      final notifier = EmployerSitesNotifier(
        initialSites: const [],
        persist: false,
      );
      final now = DateTime.now();
      final id = notifier.ensureSiteFromJob(
        siteName: '청담 빌라 전기',
        trade: '전기',
        startDate: now.add(const Duration(days: 7)),
        endDate: now.add(const Duration(days: 9)),
        senior: 1,
        seniorWageWon: 320000,
        address: '서울특별시 강남구 역삼동 123-45',
        latitude: 37.5006,
        longitude: 127.0366,
        jobId: 'job-new',
      );
      final site = notifier.state.siteById(id)!;
      expect(site.address, '서울특별시 강남구 역삼동 123-45');
      expect(site.latitude, 37.5006);
      expect(site.longitude, 127.0366);
      expect(site.jobId, 'job-new');
    });

    test('주소·좌표 없이 만들어진 옛 현장에 공고를 다시 올리면 주소·좌표를 채운다', () {
      final legacy = oldSite(id: 'site-legacy-fill');
      final notifier = EmployerSitesNotifier(
        initialSites: [legacy],
        persist: false,
      );
      final now = DateTime.now();
      final id = notifier.ensureSiteFromJob(
        siteName: '청담 빌라 전기',
        trade: '전기',
        startDate: now.add(const Duration(days: 7)),
        endDate: now.add(const Duration(days: 9)),
        senior: 1,
        seniorWageWon: 320000,
        address: '서울특별시 강남구 역삼동 123-45',
        latitude: 37.5006,
        longitude: 127.0366,
        jobId: 'job-new',
      );
      final site = notifier.state.siteById(id)!;
      expect(id, 'site-legacy-fill');
      expect(site.address, '서울특별시 강남구 역삼동 123-45');
      expect(site.latitude, 37.5006);
      expect(site.longitude, 127.0366);
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 4. 워커 문구 `구인·구직` 통일
  // ────────────────────────────────────────────────────────────────
  group('4. 구인구직 → 구인·구직', () {
    testWidgets('개인 구인·구직 현황 상단 설명문에 구인구직이 남아 있지 않다', (tester) async {
      await pumpPage(
        tester,
        const JobSeekingHistoryPage(scope: JobSeekingScope.personal),
        size: const Size(420, 1500),
      );
      expect(find.textContaining('구인구직'), findsNothing);
      expect(find.textContaining('[팀] 탭의 구인·구직에서 봅니다'), findsOneWidget);
    });

    testWidgets('팀 구인·구직 현황 상단 설명문에 구인구직이 남아 있지 않다', (tester) async {
      await pumpPage(
        tester,
        const JobSeekingHistoryPage(scope: JobSeekingScope.team),
        size: const Size(420, 1500),
      );
      expect(find.textContaining('구인구직'), findsNothing);
      expect(find.textContaining('[개인] 탭의 구인·구직에서 봅니다'), findsOneWidget);
    });

    testWidgets('일감 빈 상태 안내가 구인·구직으로 적힌다', (tester) async {
      final container = ProviderContainer(
        overrides: [
          jobBoardJobsProvider.overrideWith(
            (ref) => JobBoardJobsNotifier(initialJobs: const [], persist: false),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.read(modeProvider.notifier).setMode(AppMode.worker);

      await pumpPage(
        tester,
        const JobBoardPage(),
        container: container,
        size: const Size(420, 1200),
      );
      expect(find.text('지금은 올라온 일감이 없습니다.'), findsOneWidget);
      expect(find.textContaining('구인구직'), findsNothing);
      expect(find.textContaining('[개인] 탭의 구인·구직에서'), findsOneWidget);
    });
  });

  // ────────────────────────────────────────────────────────────────
  // 5. 데모 인맥 2차 정렬 — 초공이 준공보다 최근에 일한 샘플
  // ────────────────────────────────────────────────────────────────
  group('5. 데모 인맥 2차 정렬 체감', () {
    test('같은 분류(제외) 안에서 초공(오세영)이 준공(한지훈)보다 최근에 일했지만 준공이 먼저다', () {
      final contacts = Mocks.workerContacts;
      final han = contacts.firstWhere((c) => c.nickname == '한지훈');
      final oh = contacts.firstWhere((c) => c.nickname == '오세영');
      expect(han.techTier, '준공');
      expect(oh.techTier, '초공');
      expect(han.grade, oh.grade);
      expect(oh.lastWorked!.isAfter(han.lastWorked!), isTrue);

      final sorted = [...contacts]..sort(compareDirectoryContacts);
      final hanIndex = sorted.indexWhere((c) => c.nickname == '한지훈');
      final ohIndex = sorted.indexWhere((c) => c.nickname == '오세영');
      expect(hanIndex, lessThan(ohIndex));
    });

    test('기공 → 준공 → 초공 순서가 최근 일한 날짜보다 먼저다', () {
      final sorted = [...Mocks.workerContacts]..sort(compareDirectoryContacts);
      final tiers = sorted.map((c) => c.techTier).toList();
      // 분류(최우선→예비→제외)마다 등급이 기공 → 준공 → 초공 순으로 나온다.
      final firstJunior = tiers.indexOf('초공');
      final lastMid = tiers.lastIndexOf('준공');
      expect(firstJunior, greaterThan(lastMid));
    });
  });
}
