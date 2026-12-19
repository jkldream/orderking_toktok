import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_site_card.dart';
import 'package:order_king/features/worker/dashboard/application/worker_schedule_notifier.dart';
import 'package:order_king/features/worker/dashboard/presentation/worker_dashboard_page.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/worker_day_detail_card.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/worker_month_calendar.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 끊긴 흐름 셋을 이은 자리 — **전에는 이랬는데 이제 이렇게 된다**를 남깁니다.
///
/// X1 채용 → 기술자 '개인'에 그 날짜가 생긴다 (계약이 유일한 재료)
/// X2 입금 확인 → 그 날이 체크로 바뀌고 이번 달 숫자가 따라온다 · 업체 요청 알림이 그 날짜로
/// X3 팀 초대 수락 → 팀원이 된다 (나가기·내보내기는 까닭까지 남는다)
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

  group('X1 채용이 기술자 스케줄로 건너간다', () {
    test('데모 계약 3건이 기존 12일 출역을 그대로 만들고, 업체 스케줄과 현장 이름이 같다', () {
      // 출역의 재료는 계약 하나 — 목업도 계약에서 만들어집니다.
      expect(Mocks.contracts, hasLength(3));

      final shifts = Mocks.workerShifts;
      final days = shifts.map((s) => s.day).toSet();
      expect(days, hasLength(12));
      expect(shifts, hasLength(14));
      expect(shifts.fold<int>(0, (sum, s) => sum + s.amount), 3120000);

      // 기술자 달력의 현장 이름이 업체 스케줄에도 그대로 있습니다.
      for (final shift in shifts) {
        expect(
          Mocks.sites.any((site) => site.siteName == shift.siteName),
          isTrue,
          reason: '${shift.siteName} 이 업체 스케줄에 있어야 합니다',
        );
      }
    });

    test('채용하면 그 날짜 구간이 기술자 달력에 생기고 이번 달 수입이 올라간다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final job = container
          .read(jobBoardJobsProvider)
          .firstWhere((j) => j.id == 'job-3');
      final before = container.read(workerScheduleProvider);
      expect(
        before.shifts.where((s) => s.siteName == job.siteName),
        isEmpty,
        reason: '전에는 채용해도 기술자 달력에 아무것도 안 생겼습니다',
      );
      final beforeMonthAmount = before.monthAmount;

      // 업체가 채용 → 계약 → 그 계약의 날짜가 출역이 됩니다.
      // 내(봉담 목수)가 지원한 건이 채용돼야 내 달력에 생깁니다
      // (2026-12-19 재검수 P1 — 다른 지원자 계약은 내 달력에 넣지 않음).
      final apps = container.read(applicationsProvider.notifier);
      expect(apps.apply(job, phone: '010-1234-5678'), ApplyOutcome.applied);
      final myApp = apps.myApplicationFor(job.id)!;
      expect(
        apps.hire(myApp.id, allowGradeMismatch: true),
        HireOutcome.hired,
      );

      final after = container.read(workerScheduleProvider);
      final made = after.shifts
          .where((s) => s.siteName == job.siteName)
          .toList();

      expect(made, hasLength(3), reason: 'job-3 은 사흘짜리 일감');
      expect(made.map((s) => s.date.day).toSet(), {
        job.workStartDate.day,
        job.workStartDate.add(const Duration(days: 1)).day,
        job.workEndDate.day,
      });
      // 업체 이름·공종·일당도 계약에서 그대로 옵니다.
      expect(made.first.companyName, job.employer.nickname);
      expect(made.first.processName, job.tradeName);
      expect(made.first.dailyWage, job.dailyWage);
      expect(made.every((s) => !s.paid), isTrue, reason: '아직 입금 확인 전');

      // 이번 달에 든 날만큼 이번 달 수입이 올라갑니다.
      final inMonth = made
          .where(
            (s) =>
                s.date.year == after.focusedMonth.year &&
                s.date.month == after.focusedMonth.month,
          )
          .length;
      expect(after.monthAmount, beforeMonthAmount + inMonth * job.dailyWage);

      // 업체 '인력배치'와 같은 현장 이름을 씁니다.
      final contract = container
          .read(contractsProvider)
          .firstWhere((c) => c.jobId == 'job-3');
      final site = container
          .read(employerSitesProvider)
          .sites
          .firstWhere((s) => s.id == contract.siteId);
      expect(site.siteName, job.siteName);
      expect(made.every((s) => s.siteName == site.siteName), isTrue);
    });
  });

  group('X2 입금 확인을 기술자 쪽에서', () {
    test('입금 확인을 누르면 계약의 그 날이 채워지고 이번 달 숫자가 바뀐다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(workerScheduleProvider.notifier);
      final before = container.read(workerScheduleProvider);
      final target = before.shifts.firstWhere((s) => !s.paid);

      expect(notifier.confirmPaid(target), isTrue);

      final after = container.read(workerScheduleProvider);
      final confirmed = after.shifts.firstWhere((s) => s.id == target.id);
      expect(confirmed.paid, isTrue);
      expect(confirmed.paidConfirmedAt, isNotNull);

      expect(after.paidDayCount, before.paidDayCount + 1);
      expect(after.paidAmount, before.paidAmount + target.amount);
      expect(after.monthAmount, before.monthAmount, reason: '총액은 그대로');

      // 계약에도 적힙니다 (계약이 유일한 재료)
      final contract = container
          .read(contractsProvider)
          .firstWhere((c) => c.id == target.contractId);
      expect(contract.isPaidOn(target.date), isTrue);

      // 업체에게 확인 한 줄
      final center = container.read(notificationCenterProvider);
      expect(center.items.first.kind, AlertKind.paymentConfirm);
      expect(center.items.first.title, contains('입금 확인 완료'));

      // 같은 날 다시 눌러도 두 번 세지 않습니다.
      expect(notifier.confirmPaid(target), isFalse);
      expect(
        container.read(workerScheduleProvider).paidDayCount,
        before.paidDayCount + 1,
      );
    });

    testWidgets('날짜 카드의 [입금 확인]을 누르면 점이 체크로 바뀐다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(body: WorkerDashboardPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final calendar = find.byType(WorkerMonthCalendar);
      expect(
        find.descendant(
          of: calendar,
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsNWidgets(8),
      );

      // 아직 확인이 안 된 가장 이른 날 — 전에는 누를 수가 없던 자리입니다.
      final target = Mocks.workerShifts
          .where((s) => !s.paid)
          .reduce((a, b) => a.date.isBefore(b.date) ? a : b);
      final dayCell = find
          .descendant(of: calendar, matching: find.text('${target.date.day}'))
          .first;
      await tester.tap(dayCell);
      await tester.pumpAndSettle();

      final card = find.byType(WorkerDayDetailCard);
      expect(
        find.descendant(of: card, matching: find.text('입금 확인')),
        findsOneWidget,
      );

      await tester.tap(find.descendant(of: card, matching: find.text('입금 확인')));
      await tester.pumpAndSettle();

      // 누르면 바로 바뀌지 않고 **업체·현장·품수·금액 확인 시트**가 먼저 뜹니다 (검수 1).
      expect(find.textContaining('입금받은 것이 맞으면'), findsOneWidget);
      await tester.tap(find.text('입금 확인').last);
      await tester.pumpAndSettle();

      // 그 날짜의 점이 체크로 — 달력 체크가 하나 늘고, 카드도 완료로 바뀝니다.
      expect(
        find.descendant(
          of: calendar,
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsNWidgets(9),
      );
      expect(
        find.descendant(of: card, matching: find.textContaining('입금 확인 완료')),
        findsWidgets,
      );
      expect(
        find.descendant(of: card, matching: find.text('입금 확인')),
        findsNothing,
      );
    });

    testWidgets('업체 입금 확인 요청 알림을 누르면 기술자 내 스케줄 그 날짜로 간다', (tester) async {
      final center = NotificationCenter();
      final container = ProviderContainer(
        overrides: [notificationCenterProvider.overrideWith((ref) => center)],
      );
      addTearDown(container.dispose);

      await tester.binding.setSurfaceSize(const Size(900, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const OrderKingApp(),
        ),
      );
      await tester.pumpAndSettle();
      // 스펙 1.1 (v1.9.0): 첫 화면은 게시판 — 업체 스케줄 탭으로 옮깁니다.
      await tester.tap(navLabel('현장'));
      await tester.pumpAndSettle();

      // 봉담 단독주택 목공(site-w2)은 이번 달 7~18일 현장입니다 — 오늘(19일 이후)이면
      // 그날 현장 카드가 비어 보이므로, 그 현장이 있는 날(첫 미확인 날)을 골라 엽니다.
      final w2Contract = Mocks.contracts.firstWhere(
        (c) => c.siteId == 'site-w2',
      );
      final w2Day = w2Contract.unpaidDays.isNotEmpty
          ? w2Contract.unpaidDays.first
          : w2Contract.endDate;
      container.read(employerSitesProvider.notifier).selectDate(w2Day);
      await tester.pumpAndSettle();

      // 업체 스케줄 — 입금대기 현장(봉담)을 펼쳐 [입금 확인 요청]
      // (2026-12-19 — 카드 탭은 인력배치로 가므로 펼침은 카드의 화살표 버튼으로)
      await tester.tap(
        find.descendant(
          of: find.ancestor(
            of: find.descendant(
              of: find.byType(EmployerSiteCard),
              matching: find.text('봉담 단독주택 목공'),
            ),
            matching: find.byType(EmployerSiteCard),
          ),
          matching: find.byKey(const ValueKey('site-expand-toggle')),
        ),
      );
      await tester.pumpAndSettle();
      final requestButton = find.text('입금 확인 요청');
      await tester.ensureVisible(requestButton);
      await tester.pumpAndSettle();
      await tester.tap(requestButton);
      await tester.pumpAndSettle();

      // 알림이 그 현장의 첫 미확인 날짜를 가리킵니다. (전에는 갈 곳이 없었습니다)
      final alert = center.items.first;
      expect(alert.title, '봉담 단독주택 목공 입금 확인 요청');
      expect(alert.targetPath, startsWith('/worker/schedule?date='));

      // 종 → 알림 → 기술자 '개인' 그 날짜
      // (알림은 **기술자 알림**이라 업체 모드 알림함에는 나오지 않습니다 — 분리 확인)
      expect(
        center
            .itemsFor(isWorker: false)
            .where((n) => n.title == '봉담 단독주택 목공 입금 확인 요청'),
        isEmpty,
        reason: '업체 모드 알림함에는 기술자 알림이 섞이지 않습니다',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(ModeSwitcher),
          matching: find.text('워커'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('공지&알림'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('봉담 단독주택 목공 입금 확인 요청'));
      await tester.pumpAndSettle();

      final state = container.read(workerScheduleProvider);
      final firstUnpaid = Mocks.contracts
          .firstWhere((c) => c.siteId == 'site-w2')
          .unpaidDays
          .first;
      expect(state.selectedDate.day, firstUnpaid.day);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
        reason: '워커 모드의 두 번째 탭(개인)',
      );
      expect(
        find.descendant(
          of: find.byType(WorkerDayDetailCard),
          matching: find.text('봉담 단독주택 목공 · 목공'),
        ),
        findsOneWidget,
      );
    });
  });

  group('X3 팀 초대가 실제로 팀원이 된다', () {
    test('받은 초대를 수락하면 팀원이 되고, 팀장에게 알림이 남는다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(teamInvitesProvider.notifier);
      final invites = container.read(teamInvitesProvider);
      final waiting = invites.firstWhere((i) => i.isWaiting);
      final currentMember = invites.firstWhere((i) => i.isMember);

      // 한 번에 1팀에만 소속 (스펙 3.4) — 이미 팀원인 팀이 있으면 수락이 막힙니다.
      expect(notifier.accept(waiting.id), isFalse);
      expect(
        container
            .read(teamInvitesProvider)
            .firstWhere((i) => i.id == waiting.id)
            .status,
        TeamInviteStatus.waiting,
      );
      expect(notifier.acceptBlockReason(waiting.id), contains('한 번에 1팀'));

      // 지금 팀을 나가면 수락할 수 있습니다.
      expect(notifier.leave(currentMember.id), isTrue);
      expect(notifier.accept(waiting.id), isTrue);

      final accepted = container
          .read(teamInvitesProvider)
          .firstWhere((i) => i.id == waiting.id);
      expect(accepted.status, TeamInviteStatus.member);
      expect(accepted.answeredAt, isNotNull);

      final center = container.read(notificationCenterProvider);
      expect(center.items.first.kind, AlertKind.teamInvite);
      expect(center.items.first.title, contains('수락했습니다'));
      expect(center.items.first.body, contains(waiting.teamName));

      // 두 번 눌러도 한 번만.
      expect(notifier.accept(waiting.id), isFalse);
    });

    test('거절하면 거절함으로 남고, 팀원은 본인 탈퇴로 나간다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(teamInvitesProvider.notifier);
      final invites = container.read(teamInvitesProvider);
      final waiting = invites.where((i) => i.isWaiting).toList();
      final member = invites.firstWhere((i) => i.isMember);

      expect(notifier.decline(waiting.first.id), isTrue);
      expect(
        container
            .read(teamInvitesProvider)
            .firstWhere((i) => i.id == waiting.first.id)
            .status,
        TeamInviteStatus.declined,
      );

      // 팀원이던 초대 — '팀 나가기'는 까닭까지 남깁니다.
      expect(notifier.leave(member.id), isTrue);
      final left = container
          .read(teamInvitesProvider)
          .firstWhere((i) => i.id == member.id);
      expect(left.status, TeamInviteStatus.left);
      expect(left.leftReason, kLeftBySelf);
      expect(
        container.read(notificationCenterProvider).items.first.title,
        contains('팀을 나갔습니다'),
      );

      // 나간 뒤에는 다시 나갈 수 없습니다.
      expect(notifier.leave(member.id), isFalse);
    });

    test('팀장 내보내기는 까닭을 팀장 내보냄으로 남긴다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(teamSettlementProvider.notifier);
      TeamMember byId(String id) =>
          container.read(teamSettlementProvider).firstWhere((m) => m.id == id);

      notifier.removeMember('m1');
      expect(byId('m1').membership, TeamMembership.removed);
      expect(byId('m1').leftReason, kLeftByLeader);

      notifier.leaveTeam('m2');
      expect(byId('m2').membership, TeamMembership.left);
      expect(byId('m2').leftReason, kLeftBySelf);

      // 정산 합계는 수락해서 팀원이 된 사람만 그대로입니다.
      final total = container
          .read(teamSettlementProvider)
          .where((m) => m.membership.isMember)
          .fold<int>(0, (sum, m) => sum + m.amount);
      // 748만 - 김성호(312만) - 박정수(225만) = 211만 (이현우 91만 + 최민재 120만)
      expect(total, 2110000);
    });

    testWidgets('팀 탭에서 받은 초대를 수락하고, 팀 나가기로 나간다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(ModeSwitcher),
          matching: find.text('워커'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(navLabel('팀'));
      await tester.pumpAndSettle();
      // 받은 초대·팀원 초대는 [공고·초대] 하위 탭에 있습니다 (검수 3.4-1).
      await tester.tap(find.byKey(const Key('team-tab-jobs')));
      await tester.pumpAndSettle();

      final teamList = find.byKey(const Key('team-scroll'));
      final scrollable = find
          .descendant(of: teamList, matching: find.byType(Scrollable))
          .first;

      // 이미 영통종합인테리어의 팀원 — 한 번에 1팀에만 소속할 수 있어 먼저 나갑니다.
      final leaveCurrent = find.byKey(
        const ValueKey<String>('invite-leave-invite-3'),
      );
      await tester.scrollUntilVisible(
        leaveCurrent,
        200,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(leaveCurrent);
      await tester.pumpAndSettle();
      await tester.tap(find.text('나가기'));
      await tester.pumpAndSettle();

      final acceptButton = find.byKey(
        const ValueKey<String>('invite-accept-invite-1'),
      );
      await tester.scrollUntilVisible(
        acceptButton,
        200,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('한빛소장 · 한빛건설'), findsOneWidget);

      // 수락 → 그 팀의 팀원이 됩니다. (팀장이 나와 다르므로 팀원 화면이 바로 열립니다)
      await tester.tap(acceptButton);
      await tester.pumpAndSettle();
      expect(find.text('한빛건설 팀원이 되었습니다'), findsOneWidget);
      expect(find.byKey(const Key('team-member-view-banner')), findsOneWidget);
      // 스냅바가 사라진 뒤에 팀 나가기 버튼을 누릅니다.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // 팀 나가기 → 확인 창 → 나가기 (까닭 '본인 탈퇴') → 팀 미소속 설정 화면으로
      final leaveButton = find.byKey(const Key('team-member-leave-button'));
      await tester.ensureVisible(leaveButton);
      await tester.pumpAndSettle();
      await tester.tap(leaveButton);
      await tester.pumpAndSettle();
      expect(find.text('팀을 나갈까요?'), findsOneWidget);
      await tester.tap(find.text('나가기'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('team-setup-card')), findsOneWidget);
      expect(find.text('나감 · 본인 탈퇴'), findsWidgets);
      expect(find.textContaining('본인 탈퇴로 나갔습니다'), findsWidgets);
    });
  });
}
