import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/worker/dashboard/application/worker_schedule_notifier.dart';
import 'package:order_king/features/worker/dashboard/presentation/worker_dashboard_page.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/worker_month_calendar.dart';
import 'package:order_king/features/worker/jobs/application/worker_job_status.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 기술자 '개인' (스펙 3.2) — 품수(`*`)·0품 휴무·현장 일지·입금 확인 동기화.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpPage(
    WidgetTester tester,
    ProviderContainer container, {
    Size size = const Size(420, 1600),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: WorkerDashboardPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// 목업 계약 하나(한빛건설 · 7~18일)의 날짜 하나를 0품 우천으로.
  DateTime changeToRain(ProviderContainer container, {double poom = 0}) {
    final contract = container
        .read(contractsProvider)
        .firstWhere((c) => c.id == 'contract-w2');
    final day = contract.days.firstWhere(
      (d) => d.day == 16,
      orElse: () => contract.days.first,
    );
    container
        .read(poomLedgerProvider.notifier)
        .setDay(
          contract: contract,
          day: day,
          value: poom,
          reason: PoomReason.rain,
        );
    return day;
  }

  test('업체가 고친 품수가 내 출역에 즉시 반영된다 (`*`·사유)', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final before = container.read(workerScheduleProvider);
    final amountBefore = before.monthAmount;
    final day = changeToRain(container);

    final after = container.read(workerScheduleProvider);
    final shift = after.shifts.firstWhere(
      (s) => s.contractId == 'contract-w2' && s.isOn(day),
    );
    expect(shift.poom, 0);
    expect(shift.changed, isTrue);
    expect(shift.changeReason, '우천');
    // 0품은 정산에서 빠집니다 — 그날 노임이 사라지고, 출역 일수로도 세지 않습니다.
    expect(shift.amount, 0);
    expect(after.monthAmount, amountBefore - 260000);
    expect(after.monthRestDays.length, 1);
    expect(after.changedShifts.length, 1);
  });

  test('반나절(0.5품) 조정도 달력·합계에 바로 반영된다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final before = container.read(workerScheduleProvider).monthPoom;
    final day = changeToRain(container, poom: 0.5);
    final after = container.read(workerScheduleProvider);
    expect(after.monthPoom, before - 0.5);
    expect(
      after.shifts.firstWhere((s) => s.isOn(day)).changeReason,
      '우천',
    );
  });

  testWidgets('달력에 0품 휴무·`*`가 보이고 변동 기록이 하단에 남는다', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final day = changeToRain(container);

    await pumpPage(tester, container);

    // 달력 — 0품 휴무 아이콘과 `*` 표시
    final calendar = find.byType(WorkerMonthCalendar);
    expect(
      find.descendant(
        of: calendar,
        matching: find.byIcon(Icons.water_drop_outlined),
      ),
      findsOneWidget,
    );
    expect(find.descendant(of: calendar, matching: find.text('*')), findsOneWidget);

    // 날짜를 누르면 그날 상세 — 0품 휴무 안내
    await tester.tap(
      find.descendant(of: calendar, matching: find.text('${day.day}')).first,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('0품 휴무'), findsWidgets);
    expect(find.textContaining('정산에서 빠집니다'), findsWidgets);

    // 하단 변동 기록 — 사유와 전→후 품수
    expect(find.text('품수 변동 기록'), findsOneWidget);
    expect(find.textContaining('한빛건설 · 우천 · 1품 → 0품'), findsOneWidget);
  });

  testWidgets('현장 일지 한 줄을 남기면 업체 현장 일지와 같은 곳에 저장된다', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await pumpPage(tester, container);

    // 16일 — 한빛건설 봉담 현장
    final calendar = find.byType(WorkerMonthCalendar);
    await tester.tap(
      find.descendant(of: calendar, matching: find.text('16')).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('현장 일지'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '자재 입고 늦어 오후 시작');
    await tester.pumpAndSettle();
    await tester.tap(find.text('남기기'));
    await tester.pumpAndSettle();

    final logs = container.read(workLogsProvider);
    final log = logs.firstWhere((l) => l.memo == '자재 입고 늦어 오후 시작');
    expect(log.siteId, 'site-w2');
    expect(log.date.day, 16);

    // 같은 저장소를 업체 현장 상세가 읽으므로, 화면에도 그 줄이 보인다.
    expect(find.textContaining('자재 입고 늦어 오후 시작'), findsWidgets);
  });

  test('내 스케줄에서 그날 [입금 확인]을 누르면 내 일감도 완료로 옮겨진다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    WorkerJobBoard board() => buildWorkerJobBoard(
      applications: container.read(applicationsProvider),
      contracts: container.read(contractsProvider),
      jobs: container.read(jobBoardJobsProvider),
      today: DateTime.now(),
    );

    expect(
      board().rows.singleWhere((r) => r.contractId == 'contract-w3').stage,
      WorkerJobStage.paymentDue,
    );

    final contract = container
        .read(contractsProvider)
        .firstWhere((c) => c.id == 'contract-w3');
    for (final day in contract.unpaidDays) {
      container.read(contractsProvider.notifier).confirmPaid(contract.id, day);
    }

    expect(
      board().rows.singleWhere((r) => r.contractId == 'contract-w3').stage,
      WorkerJobStage.done,
      reason: '모든 날을 확인하면 완료',
    );
    // 달력도 같은 계약을 봅니다.
    final shifts = container
        .read(workerScheduleProvider)
        .shifts
        .where((s) => s.contractId == 'contract-w3');
    expect(shifts.every((s) => s.paid), isTrue);
  });

  testWidgets('출역이 없는 빈 날은 가용일로 안내한다', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await pumpPage(tester, container);

    // 목업 출역은 1~18일에만 있습니다 — 20일은 빈 날.
    final calendar = find.byType(WorkerMonthCalendar);
    await tester.tap(
      find.descendant(of: calendar, matching: find.text('20')).first,
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('이 날짜에는 출역 기록이 없습니다'), findsOneWidget);
    // 빈 날 안내 + 아래쪽 설명 두 곳에 '일할 수 있는 날' 안내가 나옵니다.
    expect(find.textContaining('일할 수 있는 날'), findsWidgets);
  });
}
