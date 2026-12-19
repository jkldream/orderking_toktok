import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/router/app_router.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/applications/application/offer_rules.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/worker/jobs/presentation/job_seeking_history_page.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// **체결 제안 → 선착순 확정**.
///
/// - 업체: 여러 명 선택 → 체결 제안(1.5배수 경고) · 개별 '제안' · 바로 '채용' 유지
/// - 기술자: '체결 요청' 알림 → 내 지원 현황 카드 강조 → 「체결하기」/「거절」
/// - 판정은 **누른 순간의 남은 자리** 하나뿐입니다. 제안에 유효 시간은 없습니다
///   — 12시간이 지나도 자리가 있으면 확정, 이미 찼으면 '이미 체결된 건입니다'.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // 시작 화면을 지나온 상태로 시작합니다 (입구 동작은 start_flow_test.dart).
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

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

  Future<void> openApplicants(WidgetTester tester, String label) async {
    final button = find.text(label);
    await tester.scrollUntilVisible(
      button,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  group('규칙 — 1.5배수', () {
    test('정원의 1.5배수를 넘길 때만 한 줄 경고한다 (막지는 않는다)', () {
      expect(offerTargetCount(2), 3);
      expect(offerTargetCount(1), 2);
      expect(offerTargetCount(3), 5);

      expect(offerVolumeWarning(headcount: 2, selected: 2), isNull);
      expect(
        offerVolumeWarning(headcount: 2, selected: 3),
        '모집 2명인데 3명에게 보냅니다 · 먼저 수락한 사람만 확정됩니다',
      );
      expect(offerVolumeWarning(headcount: 1, selected: 2), isNotNull);
      expect(offerVolumeWarning(headcount: 3, selected: 4), isNull);
      expect(offerVolumeWarning(headcount: 3, selected: 5), isNotNull);
    });
  });

  group('업체 — 체결 제안', () {
    test('여러 명에게 보내면 상태가 제안 보냄이 되고 알림이 두 줄(업체·기술자) 남는다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(applicationsProvider.notifier);
      final sent = notifier.sendOffers('job-4', ['app-6', 'app-7']);

      expect(sent, hasLength(2));
      expect(notifier.byId('app-6')!.status, ApplicationStatus.offered);
      expect(notifier.byId('app-7')!.status, ApplicationStatus.offered);
      expect(notifier.byId('app-6')!.offerSentAt, isNotNull);
      expect(notifier.offeredCountForJob('job-4'), 2);

      final center = container.read(notificationCenterProvider);
      // 기술자에게 먼저 — '체결 요청' 알림(누르면 그 카드로).
      expect(center.items[0].kind, AlertKind.offerReceived);
      expect(center.items[0].title, contains('체결 요청'));
      expect(center.items[0].title, contains('청담 빌라 전기'));
      expect(center.items[0].targetPath, '/jobs/my-applications?jobId=job-4');
      // 업체에게 — 보냈다는 확인 한 줄.
      expect(center.items[1].kind, AlertKind.offerSent);
      expect(center.items[1].title, contains('체결 제안을 보냈습니다'));
      expect(center.items[1].title, contains('정대현'));
      expect(center.items[1].title, contains('문태수'));
      // 시간(3시간) 얘기는 어디에도 없습니다.
      expect(center.items[0].body.contains('시간'), isFalse);
      expect(center.items[1].body.contains('시간'), isFalse);
      expect(center.items[0].body, contains('먼저 수락한 사람'));
    });

    test('이미 정리된 지원(확정·거절·만료)에는 제안이 나가지 않는다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(applicationsProvider.notifier);
      final sent = notifier.sendOffers('job-4', ['app-4', 'app-6']);

      expect(sent, hasLength(1));
      expect(notifier.byId('app-4')!.status, ApplicationStatus.rejected);
      expect(notifier.byId('app-6')!.status, ApplicationStatus.offered);
    });

    test('자리가 없으면 아무도 제안을 받을 수 없다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(applicationsProvider.notifier);
      // job-1 은 목공 2명 모집에 확정 2명 — 정원 충족 자동 마감(filled)입니다.
      expect(notifier.seatsLeftForJob('job-1'), 0);
      expect(notifier.sendOffers('job-1', ['app-10']), isEmpty);
      // 남은 대기 지원(app-10)도 시드부터 `만료 · 모집 마감`으로 정리되어 있습니다.
      expect(notifier.byId('app-10')!.status, ApplicationStatus.expired);
      expect(
        notifier.byId('app-10')!.expireReason,
        ApplicationExpireReason.headcountFilled,
      );
    });

    test('개별 채용(바로 확정)은 그대로 남아 있다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(applicationsProvider.notifier);
      // job-4는 기공 희망인데 app-7 문태수는 준공 — 확인 후 채용(allowGradeMismatch).
      expect(
        notifier.hire('app-7', allowGradeMismatch: true),
        HireOutcome.hired,
      );
      expect(notifier.byId('app-7')!.status, ApplicationStatus.hired);
      expect(
        container.read(contractsProvider).where((c) => c.jobId == 'job-4'),
        hasLength(1),
      );
      // 정원(1명)이 찼으니 공고는 자동 마감(filled)되고, 남은 지원(app-6)도
      // `만료 · 모집 마감`으로 조용히 정리됩니다 (2026-12-19 팀장 확정).
      expect(
        container
            .read(jobBoardJobsProvider)
            .firstWhere((j) => j.id == 'job-4')
            .status,
        JobPostStatus.filled,
      );
      final left = notifier.byId('app-6')!;
      expect(left.status, ApplicationStatus.expired);
      expect(left.expireReason, ApplicationExpireReason.headcountFilled);
      expect(notifier.seatsLeftForJob('job-4'), 0);
      expect(notifier.hire('app-6'), HireOutcome.notHireable);
    });
  });

  group('기술자 — 체결하기(YES)', () {
    test('자리가 남아 있으면 확정 + 계약 + 스케줄 배치 + 알림 두 줄', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(applicationsProvider.notifier);
      notifier.sendOffers('job-3', ['app-2']);
      final job = container
          .read(jobBoardJobsProvider)
          .firstWhere((j) => j.id == 'job-3');

      expect(notifier.acceptOffer('app-2'), OfferAcceptOutcome.confirmed);
      expect(notifier.byId('app-2')!.status, ApplicationStatus.hired);
      expect(notifier.hiredCountForJob('job-3'), 1);

      final contracts = container
          .read(contractsProvider)
          .where((c) => c.jobId == 'job-3')
          .toList();
      expect(contracts, hasLength(1));
      final contract = contracts.first;
      expect(contract.jobId, 'job-3');
      expect(contract.workerName, '오세영');
      expect(contract.startDate.day, job.workStartDate.day);

      final site = container
          .read(employerSitesProvider)
          .sites
          .firstWhere((s) => s.id == contract.siteId);
      expect(site.siteName, job.siteName);
      expect(site.coversDay(job.workStartDate), isTrue);

      final center = container.read(notificationCenterProvider);
      // 업체에게 — 수락했다는 한 줄. 기술자에게 — 채용 확정 한 줄. (최근이 위)
      expect(center.items[0].kind, AlertKind.offerAccepted);
      expect(center.items[0].title, contains('오세영'));
      expect(center.items[0].title, contains('수락했습니다'));
      expect(center.items[1].kind, AlertKind.applicationHired);
      expect(center.items[1].title, contains('분당 아파트 도배'));
      expect(center.items[1].body, contains('일당'));
    });

    test('두 명 제안이 동시에 살아 있고, 먼저 누른 사람이 가져간다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(applicationsProvider.notifier);
      // 목업에 1차 제안(app-2 오세영)이 살아 있는 공고에 2차 제안을 더합니다.
      expect(notifier.byId('app-2')!.status, ApplicationStatus.offered);
      expect(notifier.sendOffers('job-3', ['app-3']), hasLength(1));
      expect(notifier.byId('app-3')!.status, ApplicationStatus.offered);
      expect(notifier.byId('app-2')!.status, ApplicationStatus.offered);

      // 먼저 누른 사람이 가져갑니다.
      expect(notifier.acceptOffer('app-3'), OfferAcceptOutcome.confirmed);
      expect(notifier.byId('app-3')!.status, ApplicationStatus.hired);

      // 정원이 찬 순간 공고는 자동 마감(filled)되고, 늦게 남은 제안(app-2)도
      // `만료 · 모집 마감`으로 조용히 정리됩니다 (2026-12-19 팀장 확정).
      final left = notifier.byId('app-2')!;
      expect(left.status, ApplicationStatus.expired);
      expect(left.expireReason, ApplicationExpireReason.headcountFilled);
      expect(left.expireReason!.label, '모집 마감');
      expect(notifier.acceptOffer('app-2'), OfferAcceptOutcome.notOfferable);

      // 이 공고의 계약은 한 건뿐 — 늦게 누른 사람에게는 계약·배치가 없습니다.
      expect(
        container.read(contractsProvider).where((c) => c.jobId == 'job-3'),
        hasLength(1),
      );

      // 이미 만료로 정리됐으므로 '이미 체결된 건입니다' 알림은 따로 보내지 않습니다.
      expect(
        container
            .read(notificationCenterProvider)
            .items
            .where((n) => n.kind == AlertKind.offerClosed),
        isEmpty,
      );
    });

    test('제안 후 12시간이 지나도 자리가 있으면 확정된다', () {
      var now = DateTime(2026, 12, 15, 18);
      final container = ProviderContainer(
        overrides: [
          applicationsProvider.overrideWith(
            (ref) => ApplicationsNotifier(ref, clock: () => now),
          ),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(applicationsProvider.notifier);
      notifier.sendOffers('job-3', ['app-3']);
      expect(notifier.byId('app-3')!.offerSentAt, now);

      // 12시간 뒤에야 앱을 엽니다. 제안은 그대로 살아 있습니다.
      now = now.add(const Duration(hours: 12));
      expect(notifier.byId('app-3')!.status, ApplicationStatus.offered);
      expect(notifier.acceptOffer('app-3'), OfferAcceptOutcome.confirmed);
      expect(notifier.byId('app-3')!.status, ApplicationStatus.hired);
    });

    test('거절하면 상태가 거절이 되고 업체에게 알림이 남는다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(applicationsProvider.notifier);
      expect(notifier.declineOffer('app-2'), OfferDeclineOutcome.declined);
      expect(notifier.byId('app-2')!.status, ApplicationStatus.rejected);
      // 같은 제안을 두 번 눌러도 아무 일도 없습니다.
      expect(notifier.declineOffer('app-2'), OfferDeclineOutcome.notOfferable);
      expect(notifier.acceptOffer('app-2'), OfferAcceptOutcome.notOfferable);
      expect(
        container.read(contractsProvider).where((c) => c.jobId == 'job-3'),
        isEmpty,
      );

      final center = container.read(notificationCenterProvider);
      expect(center.items.first.kind, AlertKind.offerDeclined);
      expect(center.items.first.title, contains('오세영'));
      expect(center.items.first.title, contains('거절'));
    });

    test('확정·거절된 지원에는 체결하기를 누를 수 없다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(applicationsProvider.notifier);
      expect(notifier.acceptOffer('app-1'), OfferAcceptOutcome.notOfferable);
      expect(notifier.acceptOffer('app-4'), OfferAcceptOutcome.notOfferable);
    });
  });

  group('화면 — 업체 여러 명 선택', () {
    testWidgets('두 명을 골라 제안 — 1.5배수 경고, 확인 시트, 제안 보냄 표시', (tester) async {
      final container = await pumpApp(tester);
      await tester.tap(navLabel('구인'));
      await tester.pumpAndSettle();

      // 청담 빌라 전기 — 모집 1명에 지원 3명(거절 1 · 지원 2)
      await openApplicants(tester, '지원자 3명');
      expect(find.text('남은 자리 1명'), findsOneWidget);

      await tester.tap(find.text('여러 명 선택'));
      await tester.pumpAndSettle();
      expect(find.byType(Checkbox), findsNWidgets(2));

      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      // 한 명만 골랐을 때는 경고가 없습니다.
      expect(find.textContaining('모집 1명인데'), findsNothing);
      expect(find.text('선택한 1명에게 체결 제안'), findsOneWidget);

      await tester.tap(find.byType(Checkbox).last);
      await tester.pumpAndSettle();
      expect(find.text('모집 1명인데 2명에게 보냅니다 · 먼저 수락한 사람만 확정됩니다'), findsOneWidget);

      await tester.tap(find.text('선택한 2명에게 체결 제안'));
      await tester.pumpAndSettle();
      // 확인 시트 — 이름과 '자리가 남아 있는 동안 먼저 수락한 사람부터'.
      expect(find.text('체결 제안'), findsOneWidget);
      expect(find.textContaining('2명에게 체결 제안을 보냅니다'), findsOneWidget);
      expect(find.textContaining('먼저 수락한 사람부터 확정됩니다'), findsOneWidget);

      await tester.tap(find.text('제안 보내기'));
      await tester.pumpAndSettle();

      expect(find.text('2명에게 체결 제안을 보냈습니다 · 먼저 수락한 사람이 확정됩니다'), findsOneWidget);
      expect(find.text('제안 보냄'), findsNWidgets(2));
      expect(find.text('제안 보냄 · 답을 기다리는 중'), findsNWidgets(2));
      // 보낸 뒤에는 선택 모드가 닫힙니다.
      expect(find.byType(Checkbox), findsNothing);
      expect(
        container
            .read(applicationsProvider.notifier)
            .offeredCountForJob('job-4'),
        2,
      );
    });

    testWidgets('개별 카드의 제안 버튼도 한 명에게 제안을 보낸다', (tester) async {
      final container = await pumpApp(tester);
      await tester.tap(navLabel('구인'));
      await tester.pumpAndSettle();

      await openApplicants(tester, '지원자 3명');
      await tester.tap(find.text('제안').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('님에게 체결 제안을 보냅니다'), findsOneWidget);

      await tester.tap(find.text('제안 보내기'));
      await tester.pumpAndSettle();
      expect(find.text('제안 보냄'), findsOneWidget);
      expect(
        container
            .read(applicationsProvider.notifier)
            .offeredCountForJob('job-4'),
        1,
      );
    });

    testWidgets('정원이 찬 공고(정원 충족 자동 마감)는 모집 마감으로 보이고 액션 버튼이 없다', (tester) async {
      final container = await pumpApp(tester);
      await tester.tap(navLabel('구인'));
      await tester.pumpAndSettle();

      // 망원동 오피스텔 — 목공 2명 모집에 확정 2명(정원 충족 자동 마감 filled + 늦은 지원 1명).
      // 활성 게시판에서는 빠지고 `내 구인 현황`(마감·지난 공고 묶음)에서 들어갑니다.
      await tester.tap(find.byKey(const Key('job-board-employer-status')));
      await tester.pumpAndSettle();
      expect(find.text('마감·지난 공고 1건'), findsOneWidget);

      final applicantsButton = find.byKey(
        const Key('employer-status-applicants-job-1'),
      );
      await tester.ensureVisible(applicantsButton);
      await tester.pumpAndSettle();
      await tester.tap(applicantsButton);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('applicant-job-closed-badge')), findsOneWidget);
      expect(find.text('모집 마감'), findsOneWidget);
      // 남은 대기 지원(남기훈)도 `만료 · 모집 마감`으로 정리되어 있습니다.
      expect(find.text('만료 · 모집 마감'), findsWidgets);
      // 제안·채용·거절 버튼은 내지 않습니다.
      expect(find.text('제안'), findsNothing);
      expect(find.text('채용'), findsNothing);
      expect(find.text('거절'), findsNothing);
      expect(
        container.read(applicationsProvider.notifier).seatsLeftForJob('job-1'),
        0,
      );
    });
  });

  group('화면 — 기술자 체결', () {
    /// 내 지원 + 업체 체결 제안을 심습니다 — 개인 구인구직은 **내 것만** 보여 줍니다
    /// (2026-12-19 정다현 님 피클 P1: 목업의 다른 작업자 지원·제안은 섞지 않음).
    JobApplication seedMyOffer(ProviderContainer container, String jobId) {
      final n = container.read(applicationsProvider.notifier);
      final job = container
          .read(jobBoardJobsProvider)
          .firstWhere((j) => j.id == jobId);
      expect(n.apply(job, phone: '010-1234-5678'), ApplyOutcome.applied);
      final mine = container
          .read(applicationsProvider)
          .firstWhere((a) => a.jobId == jobId);
      expect(n.sendOffers(jobId, [mine.id]), isNotEmpty);
      return container.read(applicationsProvider).firstWhere(
        (a) => a.id == mine.id,
      );
    }

    testWidgets('제안 보낸 뒤 내 지원 현황에서 체결하기 → 체결되었습니다', (tester) async {
      final container = await pumpApp(tester);
      seedMyOffer(container, 'job-4');

      await switchMode(tester, '워커');
      await tester.tap(navLabel('개인'));
      await tester.pumpAndSettle();

      // 개인 구인구직은 `개인` 탭 제목 줄 오른쪽 `구인구직` 버튼으로 여는 별도 화면 (2026-12-19 확정).
      await tester.tap(find.byKey(const Key('personal-jobseeking-button')));
      await tester.pumpAndSettle();
      // 받은 제안 한 건 — 그 줄에 [체결하기]·[거절]이 있습니다.
      expect(find.text('체결하기'), findsOneWidget);

      await tester.tap(find.text('체결하기').first);
      await tester.pumpAndSettle();
      expect(find.text('체결되었습니다'), findsOneWidget);
      expect(find.textContaining('개인 탭 달력에 올렸습니다'), findsOneWidget);

      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      // 확정된 건은 '체결확정' 단계로 옮겨집니다 (입금 확인 전).
      final page = find.byType(JobSeekingHistoryPage);
      await tester.tap(
        find.descendant(of: page, matching: find.text('체결확정')).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('체결확정'), findsWidgets); // 탭과 같은 말
      expect(
        container.read(contractsProvider).where((c) => c.jobId.isNotEmpty),
        hasLength(1),
      );
    });

    testWidgets('제안 거절 — 확인 시트 한 번, 상태가 거절로', (tester) async {
      final container = await pumpApp(tester);
      final mine = seedMyOffer(container, 'job-4');
      await switchMode(tester, '워커');
      await tester.tap(navLabel('개인'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('personal-jobseeking-button')));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(OutlinedButton, '거절').first);
      await tester.pumpAndSettle();
      expect(find.text('체결 제안 거절'), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, '거절'));
      await tester.pumpAndSettle();

      expect(find.text('제안을 거절했습니다.'), findsOneWidget);
      expect(
        container.read(applicationsProvider.notifier).byId(mine.id)!.status,
        ApplicationStatus.rejected,
      );
    });

    testWidgets('체결 요청 알림을 누르면 내 지원 현황의 그 카드로 간다', (tester) async {
      final container = await pumpApp(tester);
      // 업체가 내 지원에 제안을 보낸 상태 — 알림은 emit으로 남습니다.
      seedMyOffer(container, 'job-3');
      await tester.pumpAndSettle();

      // '체결 요청'은 **기술자 알림**이라 기술자 모드 알림함에서 엽니다 (알림 분리).
      await tester.tap(
        find.descendant(
          of: find.byType(ModeSwitcher),
          matching: find.text('워커'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('공지&알림'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('체결 요청 · 분당 아파트 도배').first);
      await tester.pumpAndSettle();

      expect(find.text('구인·구직 현황'), findsWidgets);
      expect(find.text('체결 요청'), findsWidgets); // 강조 배지
      expect(find.text('체결하기'), findsOneWidget);

      // 알림에서 온 그 화면이 그대로 눌립니다 (목록을 닫고 열어 입력이 막히지 않는지).
      await tester.tap(find.text('체결하기').first);
      await tester.pumpAndSettle();
      expect(find.text('체결되었습니다'), findsOneWidget);
    });

    testWidgets('갤럭시 폭(360)에서도 제안 카드·선택 모드가 넘치지 않는다', (tester) async {
      final container = await pumpApp(tester, size: const Size(360, 740));
      seedMyOffer(container, 'job-4');
      // 목업 4건(job-1)과 숫자가 겹치지 않도록 지원자 관리를 바로 엽니다.
      container.read(routerProvider).push('/jobs/job-4/applicants');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '지원자 관리 (360)');

      await tester.tap(find.text('여러 명 선택'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Checkbox).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '선택 모드 + 경고');

      await tester.tap(find.text('선택 취소'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('뒤로'));
      await tester.pumpAndSettle();
      await switchMode(tester, '워커');
      await tester.tap(navLabel('개인'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('personal-jobseeking-button')));
      await tester.pumpAndSettle();
      expect(find.text('체결하기'), findsWidgets);
      expect(tester.takeException(), isNull, reason: '개인 구인구직');
    });
  });
}
