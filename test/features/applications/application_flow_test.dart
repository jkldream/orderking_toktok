import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/worker/jobs/presentation/job_seeking_history_page.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 지원 → 채용 흐름.
///
/// - 기술자: 지원하기 → 내 지원 현황에 남는다 · 중복 지원 불가 · 취소는 '지원'에서만
/// - 업체: 채용 → 확정 + 계약 + 업체 스케줄 배치 · 정원 차면 나머지 만료 · 거절
/// - 지원자 연락처는 숫자로 찍히지 않는다 · 360dp 넘침 없음
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // 시작 화면을 지나온 상태로 시작합니다 (입구 동작은 start_flow_test.dart).
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  JobPostingMock jobOf(ProviderContainer container, String id) =>
      container.read(jobBoardJobsProvider).firstWhere((job) => job.id == id);

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    Size size = const Size(900, 1400),
  }) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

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

  Future<void> switchMode(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(ModeSwitcher),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('지원 (기술자)', () {
    test('지원하면 내 지원 현황에 남고 업체 알림이 한 줄 생긴다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final job = jobOf(container, 'job-5'); // 아직 지원자가 없던 공고
      final notifier = container.read(applicationsProvider.notifier);
      final before = container.read(applicationsProvider).length;

      expect(notifier.apply(job), ApplyOutcome.applied);

      final list = container.read(applicationsProvider);
      expect(list.length, before + 1);
      final mine = list.firstWhere((a) => a.jobId == 'job-5');
      expect(mine.status, ApplicationStatus.applied);
      expect(mine.workerName, Mocks.myProfile.nickname);
      expect(mine.trade, job.tradeName);
      expect(mine.appliedAt.day, DateTime.now().day);

      final center = container.read(notificationCenterProvider);
      expect(center.items.first.kind, AlertKind.applicationReceived);
      expect(center.items.first.title, contains(Mocks.myProfile.nickname));
      expect(center.items.first.body, contains(job.siteName));
    });

    test('같은 공고에 두 번 지원할 수 없다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final job = jobOf(container, 'job-5');
      final notifier = container.read(applicationsProvider.notifier);
      notifier.apply(job);
      final count = container.read(applicationsProvider).length;
      final notifications = container
          .read(notificationCenterProvider)
          .items
          .length;

      expect(notifier.apply(job), ApplyOutcome.alreadyApplied);
      expect(container.read(applicationsProvider).length, count);
      expect(
        container.read(notificationCenterProvider).items.length,
        notifications,
      );
    });

    test('지원 취소는 지원·제안 받음에서만 된다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(applicationsProvider.notifier);
      // app-3 = 지원 상태, app-2 = 제안 받음, app-1 = 확정 상태
      expect(notifier.byId('app-3')!.status, ApplicationStatus.applied);
      expect(notifier.cancel('app-3'), isTrue);
      expect(notifier.byId('app-3'), isNull);

      expect(notifier.byId('app-2')!.status, ApplicationStatus.offered);
      expect(notifier.cancel('app-2'), isTrue);
      expect(notifier.byId('app-2'), isNull);

      expect(notifier.byId('app-1')!.status, ApplicationStatus.hired);
      expect(notifier.cancel('app-1'), isFalse);
      expect(notifier.byId('app-1')!.status, ApplicationStatus.hired);
    });
  });

  group('채용 (업체)', () {
    test('채용하면 확정되고 계약과 업체 스케줄 배치가 생긴다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final job = jobOf(container, 'job-3');
      final notifier = container.read(applicationsProvider.notifier);

      // job-3은 초공 희망인데 app-3 이현우는 준공 — 확인 후 채용(allowGradeMismatch).
      expect(
        notifier.hire('app-3', allowGradeMismatch: true),
        HireOutcome.hired,
      );

      // 지원은 확정 — 기술자 쪽 지원 현황도 같은 행을 봅니다.
      expect(notifier.byId('app-3')!.status, ApplicationStatus.hired);
      expect(notifier.hiredCountForJob('job-3'), 1);

      // 계약이 생기고, 그 현장·날짜에 배치됩니다.
      // 데모 계약 3건(기술자 출역 목업)이 이미 있고, 채용으로 job-3 계약이 더해집니다.
      final contracts = container
          .read(contractsProvider)
          .where((c) => c.jobId == 'job-3')
          .toList();
      expect(contracts, hasLength(1));
      final contract = contracts.first;
      expect(contract.jobId, 'job-3');
      expect(contract.workerName, '이현우');
      expect(contract.startDate.day, job.workStartDate.day);
      expect(contract.endDate.day, job.workEndDate.day);

      final site = container
          .read(employerSitesProvider)
          .sites
          .firstWhere((s) => s.id == contract.siteId);
      expect(site.siteName, job.siteName);
      expect(site.coversDay(job.workStartDate), isTrue);
      expect(
        container
            .read(employerSitesProvider)
            .sitesOnSelectedDay
            .map((s) => s.id),
        contains(site.id),
      );

      // 기술자에게 채용 확정 알림 한 줄
      final center = container.read(notificationCenterProvider);
      expect(center.items.first.kind, AlertKind.applicationHired);
      expect(center.items.first.title, contains(job.siteName));
    });

    test('정원이 차면 공고가 자동 마감(filled)되고 남은 지원·제안은 만료 · 모집 마감이 된다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(applicationsProvider.notifier);
      // job-3 은 1명 모집에 제안 하나(app-2 오세영)·지원 하나(app-3 이현우)
      expect(notifier.byId('app-2')!.status, ApplicationStatus.offered);
      expect(
        notifier.hire('app-3', allowGradeMismatch: true),
        HireOutcome.hired,
      );

      // 정원 충족 자동 마감 — closeJob과 똑같이 공고를 `filled`로 닫고,
      // 남은 제안(app-2)도 `만료 · 모집 마감`으로 조용히 정리합니다
      // (2026-12-19 팀장 확정: 정원 충족 자동 마감 통일).
      expect(jobOf(container, 'job-3').status, JobPostStatus.filled);
      final left = notifier.byId('app-2')!;
      expect(left.status, ApplicationStatus.expired);
      expect(left.expireReason, ApplicationExpireReason.headcountFilled);
      expect(left.expireReason!.label, '모집 마감');
      expect(notifier.seatsLeftForJob('job-3'), 0);
      // 이미 만료로 정리됐으니 채용·수락을 할 수 없습니다.
      expect(notifier.hire('app-2'), HireOutcome.notHireable);
      expect(notifier.acceptOffer('app-2'), OfferAcceptOutcome.notOfferable);
      expect(
        container.read(contractsProvider).where((c) => c.jobId == 'job-3'),
        hasLength(1),
      );
    });

    test('거절하면 상태와 알림이 남는다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(applicationsProvider.notifier);
      expect(notifier.reject('app-2'), isTrue);
      expect(notifier.byId('app-2')!.status, ApplicationStatus.rejected);
      expect(
        container.read(contractsProvider).where((c) => c.jobId == 'job-3'),
        isEmpty,
      );

      final center = container.read(notificationCenterProvider);
      expect(center.items.first.kind, AlertKind.applicationRejected);
      expect(center.items.first.title, contains('분당 아파트 도배'));
    });

    test('이미 끝난 지원은 채용할 수 없다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(applicationsProvider.notifier);
      expect(notifier.hire('app-1'), HireOutcome.notHireable); // 확정
      expect(notifier.hire('app-4'), HireOutcome.notHireable); // 거절
      expect(notifier.hire('app-5'), HireOutcome.notHireable); // 만료
      // 채용된 지원이 없으니 공고에서 생긴 계약도 없습니다.
      // (데모 출역 계약은 jobId 가 비어 있어 여기서 걸리지 않습니다)
      expect(
        container.read(contractsProvider).where((c) => c.jobId.isNotEmpty),
        isEmpty,
      );
    });
  });

  group('화면', () {
    testWidgets('지원하기를 누르면 지원함으로 바뀌고 내 지원 현황에 남는다', (tester) async {
      final container = await pumpApp(tester);
      await switchMode(tester, '워커');
      await tester.tap(navLabel('일감'));
      await tester.pumpAndSettle();

      final card = find.text('송도 카페 샷시');
      await tester.scrollUntilVisible(
        card,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(card);
      await tester.pumpAndSettle();

      // 카드가 스크롤 밖이면 탭이 빗나가므로 화면 안으로 먼저 가져옵니다
      // (기본 정렬이 최신순으로 바뀌어 카드 순서가 달라졌습니다 — 검수 16).
      await tester.ensureVisible(find.text('지원하기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('지원하기'));
      await tester.pumpAndSettle();

      // 지원 전 확인 — 현장·기간·일당·등급을 보여 주고 한 번 더 받습니다 (검수 1).
      expect(
        find.byKey(const Key('worker-apply-confirm-title')),
        findsOneWidget,
      );
      expect(find.textContaining('이 조건으로 지원하기'), findsOneWidget);
      // 확인하기 전에는 지원이 남지 않습니다 (확인 단계가 실제로 막습니다).
      expect(
        container.read(applicationsProvider.notifier).hasApplied('job-5'),
        isFalse,
      );
      await tester.tap(find.byKey(const Key('worker-apply-confirm-submit')));
      await tester.pumpAndSettle();

      expect(find.text('지원함'), findsOneWidget);
      expect(
        container.read(applicationsProvider.notifier).hasApplied('job-5'),
        isTrue,
      );
      expect(find.text('지원했습니다 · 구인·구직 현황에 바로 올라갑니다'), findsOneWidget);

      // 개인 구인구직은 `개인` 탭 제목 줄 오른쪽 `구인구직` 버튼으로 여는
      // 별도 전체 화면이다 (2026-12-19 확정).
      await tester.tap(navLabel('개인'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('personal-jobseeking-button')));
      await tester.pumpAndSettle();
      expect(find.text('구인·구직 현황'), findsWidgets);
      expect(find.text('송도 카페 샷시'), findsOneWidget);
    });

    testWidgets('개인 구인구직 — 4단계 탭과 상태 배지·입금 확인 한 줄', (tester) async {
      final container = await pumpApp(tester);
      // 내가 지원한 건 + 내가 받은 체결 제안을 심어 둡니다.
      // (목업의 다른 작업자 지원·계약은 개인 구인구직에 섞이지 않습니다 — 2026-12-19 P1)
      final n = container.read(applicationsProvider.notifier);
      final job5 = container
          .read(jobBoardJobsProvider)
          .firstWhere((j) => j.id == 'job-5');
      expect(
        n.apply(job5, phone: '010-1234-5678', techTier: '준공'),
        ApplyOutcome.applied,
      );
      final job3 = container
          .read(jobBoardJobsProvider)
          .firstWhere((j) => j.id == 'job-3');
      expect(n.apply(job3, phone: '010-1234-5678'), ApplyOutcome.applied);
      final mine3 = container
          .read(applicationsProvider)
          .firstWhere((a) => a.jobId == 'job-3');
      expect(n.sendOffers('job-3', [mine3.id]), isNotEmpty);

      await switchMode(tester, '워커');
      await tester.tap(navLabel('개인'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('personal-jobseeking-button')));
      await tester.pumpAndSettle();

      // 지원·제안 단계가 먼저 — 제안 받은 내 건에는 두 버튼이 있다.
      expect(find.text('지원·제안'), findsWidgets);
      expect(find.text('송도 카페 샷시'), findsWidgets);
      expect(find.text('분당 아파트 도배'), findsWidgets);
      expect(find.text('제안 받음'), findsWidgets);
      expect(find.text('체결하기'), findsWidgets);
      expect(find.text('거절'), findsWidgets);
      // 목업의 다른 작업자 지원(망원동 오피스텔 인테리어 등)은 섞이지 않습니다.
      expect(find.textContaining('망원동 오피스텔 인테리어'), findsNothing);

      // 체결확정 — 내 계약이 정산 단계별로 나뉜다.
      // (아래 일감 탭에도 같은 4단계 탭이 살아 있으므로 이 화면 안에서 찾습니다)
      final page = find.byType(JobSeekingHistoryPage);
      Finder tab(String label) =>
          find.descendant(of: page, matching: find.text(label));

      await tester.tap(tab('체결확정').first);
      await tester.pumpAndSettle();
      final inHired = find.textContaining('한빛건설').evaluate().isNotEmpty;

      // 입금대기 — 미확인 경과일과 [입금 확인] 버튼.
      // (데모 계약이 오늘 끝나는 날에는 그 계약이 입금대기로 올라오므로 두 탭을 모두 봅니다)
      await tester.tap(tab('입금대기').first);
      await tester.pumpAndSettle();
      final inDue = find.textContaining('한빛건설').evaluate().isNotEmpty;
      expect(inHired || inDue, isTrue);
      expect(find.textContaining('영통종합인테리어'), findsWidgets);
      expect(find.text('입금 확인'), findsWidgets);

      // 완료 — 입금 확인을 마친 계약.
      await tester.tap(tab('완료').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('대성인테리어'), findsWidgets);
    });

    testWidgets('업체 지원자 관리 — 연락처는 숫자로 뜨지 않고 전화 버튼만', (tester) async {
      await pumpApp(tester);
      await tester.tap(navLabel('구인'));
      await tester.pumpAndSettle();

      final button = find.text('지원자 2명');
      await tester.scrollUntilVisible(
        button,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(find.text('오세영'), findsOneWidget);
      expect(find.text('이현우'), findsOneWidget);
      expect(find.textContaining('010'), findsNothing);
      expect(find.byTooltip('전화'), findsNWidgets(2));
      expect(find.text('채용'), findsNWidgets(2));
      expect(find.text('거절'), findsNWidgets(2));
      // 내 장부에 있는 사람은 등급이 붙고, 지원 시각이 보인다.
      expect(find.textContaining('함께 일한'), findsNWidgets(2));
      expect(find.textContaining('지원 '), findsWidgets);

      // 채용 → (희망 등급 초공과 다른 준공 지원자라) 확인 다이얼로그 → 확인
      await tester.tap(find.text('채용').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('그래도 채용할까요?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('grade-mismatch-hire-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('채용 확정 · 스케줄의 이 현장에 배치했습니다'), findsOneWidget);
      // 정원이 다 차 자동 마감(filled) — 남은 제안은 `만료 · 모집 마감`으로 정리되고
      // 마감 배지가 뜨며 액션 버튼이 사라집니다 (2026-12-19 팀장 확정).
      expect(find.text('제안 보냄'), findsNothing);
      expect(find.text('만료 · 모집 마감'), findsWidgets);
      expect(
        find.byKey(const Key('applicant-job-closed-badge')),
        findsOneWidget,
      );
      expect(find.text('모집 마감'), findsOneWidget);
      expect(find.text('지원 2명 · 확정 1명 · 거절·만료 1명'), findsOneWidget);
      expect(find.text('제안'), findsNothing);
      expect(find.text('채용'), findsNothing);
      expect(find.text('거절'), findsNothing);
    });

    testWidgets('갤럭시 폭(360)에서 지원 현황·지원자 관리가 넘치지 않는다', (tester) async {
      await pumpApp(tester, size: const Size(360, 740));
      await switchMode(tester, '워커');
      await tester.tap(navLabel('일감'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '일감');

      await tester.tap(navLabel('개인'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('personal-jobseeking-button')));
      await tester.pumpAndSettle();
      expect(find.text('구인·구직 현황'), findsWidgets);
      expect(tester.takeException(), isNull, reason: '개인 구인구직');

      await tester.tap(find.byTooltip('뒤로'));
      await tester.pumpAndSettle();

      // 업체 모드 — 지원자 관리 화면
      await switchMode(tester, '업체');
      await tester.tap(navLabel('구인'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '업체 구인');

      final button = find.text('지원자 2명');
      await tester.scrollUntilVisible(
        button,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '지원자 관리');
      expect(find.text('오세영'), findsOneWidget);
    });
  });
}
