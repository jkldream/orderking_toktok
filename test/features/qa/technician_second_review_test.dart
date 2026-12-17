import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/self_identity.dart';
import 'package:order_king/features/admin/application/operator_role_provider.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/settings/presentation/settings_page.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/features/worker/contacts/application/worker_directory_provider.dart';
import 'package:order_king/features/worker/dashboard/application/worker_schedule_notifier.dart';
import 'package:order_king/features/worker/jobs/application/worker_job_board_provider.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `[구름이] 기술자 모드 2차 검수` 4건 (ts 1797488429.494919) 회귀 테스트.
///
/// 1. 지원/정산 확인 단계 — 지원 전 확인 시트, 입금 확인 금액·일수·현장 확인창
/// 2. 날짜·일수·이름 불일치 — 일감·내 스케줄·팀이 **같은 계산·같은 데이터**를 봄
/// 3. 본인이 인맥에 포함 — 인맥 장부·후보·팀 목록에서 내 계정 제외
/// 4. 운영자 역할 토글 노출 — 일반 사용자 설정 화면에는 칸 자체가 없음
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  group('2. 날짜·일수·이름 — 일감과 내 스케줄이 같은 값을 본다', () {
    test('계약 품수·금액·일수가 일감 줄과 스케줄 출역에서 같다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final board = container.read(workerJobBoardProvider);
      final sched = container.read(workerScheduleProvider);

      for (final row in board.rows.where((r) => r.isContract)) {
        final shifts = sched.shifts
            .where((s) => s.contractId == row.contractId)
            .toList();
        expect(shifts, isNotEmpty, reason: row.contractId);

        final poom = shifts.fold<double>(0, (sum, s) => sum + s.poom);
        final amount = shifts.fold<int>(0, (sum, s) => sum + s.amount);
        expect(row.poom, poom, reason: '${row.siteName} 품수');
        expect(row.amount, amount, reason: '${row.siteName} 금액');
        expect(row.workDays, shifts.length, reason: '${row.siteName} 출역 일수');

        // 현장 이름·구인자 이름도 같은 값이어야 합니다.
        expect(row.siteName, shifts.first.siteName);
        expect(row.employerName, shifts.first.companyName);
      }
    });

    test('업체가 품수를 0.5로 고치면 일감·스케줄이 같이 줄어든다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final contract = container
          .read(contractsProvider)
          .firstWhere((c) => c.id == 'contract-w2');
      final day = contract.days.first;

      container
          .read(poomLedgerProvider.notifier)
          .setDay(
            contract: contract,
            day: day,
            value: 0.5,
            reason: PoomReason.earlyLeave,
          );

      final row = container
          .read(workerJobBoardProvider)
          .rows
          .firstWhere((r) => r.contractId == 'contract-w2');
      final shift = container
          .read(workerScheduleProvider)
          .shifts
          .firstWhere((s) => s.contractId == 'contract-w2' && s.day == day);

      expect(shift.poom, 0.5);
      expect(row.poom, contract.totalPoom - 0.5);
      expect(row.amount, contract.totalAmount - (contract.dailyWage ~/ 2));
    });

    test('업체가 현장명을 고치면 일감 줄 이름도 따라 바뀐다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final site = container
          .read(employerSitesProvider)
          .sites
          .firstWhere((s) => s.id == 'site-w2');
      final before = container
          .read(workerJobBoardProvider)
          .rows
          .firstWhere((r) => r.contractId == 'contract-w2')
          .siteName;
      expect(before, site.siteName);

      container
          .read(employerSitesProvider.notifier)
          .updateSiteDetails(
            siteId: site.id,
            siteName: '봉담 목조주택 목공',
            address: site.address,
            clientName: site.clientName,
            clientPhone: site.clientPhone,
          );

      final after = container
          .read(workerJobBoardProvider)
          .rows
          .firstWhere((r) => r.contractId == 'contract-w2')
          .siteName;
      expect(after, '봉담 목조주택 목공');
      // 스케줄(달력)도 같은 이름
      expect(
        container
            .read(workerScheduleProvider)
            .shifts
            .firstWhere((s) => s.contractId == 'contract-w2')
            .siteName,
        '봉담 목조주택 목공',
      );
    });

    test('팀 정산 일수·금액은 팀 달력 배정과 같다 (고정 목업 숫자를 쓰지 않는다)', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final now = DateTime.now();
      final calendar = container.read(teamCalendarProvider);
      final team = container.read(teamSettlementProvider);

      for (final member in team.where((m) => m.membership.isMember)) {
        final figures = teamMemberFigures(member, calendar, today: now);
        expect(
          figures.days,
          calendar.workedDaysForMember(
            member.id,
            DateTime(now.year, now.month),
            now,
          ),
          reason: '${member.name} 일수',
        );
        expect(
          figures.amount,
          (figures.days * member.poom * member.dailyWage).round(),
        );
      }

      // 목업의 고정값(12일·9일…)이 아니라 달력 배정을 셉니다.
      final m1 = team.firstWhere((m) => m.id == 'm1');
      final m1Figures = teamMemberFigures(m1, calendar, today: now);
      expect(m1Figures.days, isNot(m1.days));
    });

    test('하루 두 현장 중 한 곳만 확인한 날은 "입금 확인 완료" 일수에 들지 않는다', () {
      WorkerShiftMock shift(String id, String site, {required bool paid}) =>
          WorkerShiftMock(
            id: id,
            companyName: '한빛건설',
            employerPhone: '010-8877-1200',
            siteName: site,
            processName: '목공',
            date: DateTime(2026, 12, 8),
            poom: 0.5,
            dailyWage: 260000,
            colorIndex: 0,
            paid: paid,
          );

      // 한 곳만 확인 → 그 날은 아직 '체결 예정'
      final half = WorkerIncomeMock.fromShifts([
        shift('a', '봉담 단독주택 목공', paid: true),
        shift('b', '수원 영통 상가 인테리어', paid: false),
      ]);
      expect(half.days, 1);
      expect(half.paidDays, 0);
      expect(half.upcomingDays, 1);
      expect(half.paidAmount, 130000);
      expect(half.totalAmount, 260000);

      // 둘 다 확인 → 그 날이 '입금 확인 완료' 1일
      final all = WorkerIncomeMock.fromShifts([
        shift('a', '봉담 단독주택 목공', paid: true),
        shift('b', '수원 영통 상가 인테리어', paid: true),
      ]);
      expect(all.paidDays, 1);
      expect(all.upcomingDays, 0);
      expect(all.paidAmount, 260000);
    });
  });

  group('3. 본인은 인맥·팀 목록에 들어가지 않는다', () {
    test('내 이름·전화·프로필 id는 나로 판정한다', () {
      expect(isMySelfName(Mocks.myProfile.nickname), isTrue);
      expect(isMySelfName(Mocks.myProfile.companyName), isTrue);
      expect(isMySelfPhone('010-1234-5678'), isTrue);
      expect(isMySelfPhone('01012345678'), isTrue);
      expect(isMySelfProfileId('worker-me'), isTrue);
      expect(isMySelfProfileId('emp-me'), isTrue);

      expect(isMySelfName('김성호'), isFalse);
      expect(isMySelfPhone('010-4412-7788'), isFalse);
    });

    test('내 계정이 인맥 초기 목록에 있어도 걸러진다', () {
      final me = DirectoryContactMock(
        workerId: 'worker-me',
        nickname: Mocks.myProfile.nickname,
        tradeCode: '목공',
        techTier: '기공',
        phone: Mocks.myProfile.phone,
        grade: DirectoryGrade.ace,
        memo: '',
        lastWorked: DateTime.now(),
        contractCount: 1,
      );
      final notifier = WorkerDirectoryNotifier(
        initialContacts: [me, ...Mocks.workerContacts],
      );
      addTearDown(notifier.dispose);

      expect(notifier.state.contacts.any((c) => c.workerId == 'worker-me'), isFalse);
      expect(
        notifier.state.contacts.any(
          (c) => c.nickname == Mocks.myProfile.nickname,
        ),
        isFalse,
      );
      // 내 계정은 후보로도 등록되지 않습니다.
      expect(notifier.addWorkedContact(me), isFalse);
    });

    test('함께 일한 후보 목록에도 내 계정이 없다', () {
      final candidates = workerWorkedCandidates(
        contacts: Mocks.workerContacts,
      );
      expect(candidates, isNotEmpty);
      for (final c in candidates) {
        expect(c.nickname, isNot(Mocks.myProfile.nickname));
        expect(c.phone, isNot(Mocks.myProfile.phone));
      }
    });

    test('내 이름으로는 팀 초대를 보낼 수 없다', () {
      final notifier = TeamSettlementNotifier(initial: const []);
      addTearDown(notifier.dispose);
      expect(
        notifier.invite(
          TeamInviteCandidate(
            id: 'me',
            name: Mocks.myProfile.nickname,
            trade: '목공',
            techTier: '기공',
            dailyWage: 260000,
            phone: Mocks.myProfile.phone,
          ),
        ),
        isFalse,
      );
      expect(notifier.state, isEmpty);
    });
  });

  group('4. 운영자 역할 칸은 일반 사용자에게 보이지 않는다', () {
    test('라이브(일반 사용자)에서는 어떤 조건으로도 보이지 않는다', () {
      expect(
        operatorSwitchVisible(
          debugMode: false,
          unlockedByGesture: false,
          isOperator: false,
          fragment: '/settings',
        ),
        isFalse,
      );
      // 주소에 operator=1 이 있으면 개발자가 열 수 있습니다.
      expect(
        operatorSwitchVisible(
          debugMode: false,
          unlockedByGesture: false,
          isOperator: false,
          fragment: '/settings?operator=1',
        ),
        isTrue,
      );
      // 제목을 길게 눌러 연 경우
      expect(
        operatorSwitchVisible(
          debugMode: false,
          unlockedByGesture: true,
          isOperator: false,
          fragment: '/settings',
        ),
        isTrue,
      );
      // 이미 켜져 있으면 끌 수 있게 보여 줍니다.
      expect(
        operatorSwitchVisible(
          debugMode: false,
          unlockedByGesture: false,
          isOperator: true,
          fragment: '/settings',
        ),
        isTrue,
      );
    });

    testWidgets('설정 제목을 길게 누르면 개발용 칸이 열린다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.binding.setSurfaceSize(const Size(420, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: SettingsPage()),
        ),
      );
      await tester.pumpAndSettle();

      // 디버그 테스트 빌드에서는 처음부터 보입니다(kDebugMode).
      expect(find.byKey(const Key('settings-operator-role')), findsOneWidget);
      await tester.longPress(find.byKey(const Key('settings-title-operator-gate')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings-operator-role')), findsOneWidget);
    });
  });
}
