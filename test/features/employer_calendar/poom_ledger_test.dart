import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';

void main() {
  ContractMock contract() => ContractMock(
        id: 'c-1',
        jobId: 'job-1',
        siteId: 'site-1',
        workerName: '김성호',
        workerPhone: '010-0000-0000',
        trade: '목공',
        startDate: DateTime(2026, 12, 14),
        endDate: DateTime(2026, 12, 18),
        dailyWage: 250000,
      );

  test('체결 전 기간은 1.0품으로 자동 채워진다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final ledger = container.read(poomLedgerProvider.notifier);
    final c = contract();

    expect(ledger.poomFor(c, DateTime(2026, 12, 14)), 1.0);
    expect(ledger.totalPoom(c), 5.0);
    expect(ledger.totalWage(c), 1250000);
    expect(container.read(poomLedgerProvider).logs, isEmpty);
  });

  test('하루 품수를 사유와 함께 고치면 전→후 로그가 남는다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final ledger = container.read(poomLedgerProvider.notifier);
    final c = contract();

    ledger.setDay(
      contract: c,
      day: DateTime(2026, 12, 16),
      value: 0,
      reason: PoomReason.rain,
    );

    expect(ledger.poomFor(c, DateTime(2026, 12, 16)), 0.0);
    expect(ledger.totalPoom(c), 4.0);
    final log = container.read(poomLedgerProvider).logs.single;
    expect(log.workerName, '김성호');
    expect(log.reason, PoomReason.rain);
    expect(log.before, 1.0);
    expect(log.after, 0.0);
    expect(
      container.read(poomLedgerProvider).changedDayKeys,
      contains(20261216),
    );
  });

  test('전 기간 일괄 적용 — 1.5품으로 올리면 누적 품수와 노임이 다시 계산된다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final ledger = container.read(poomLedgerProvider.notifier);
    final c = contract();

    ledger.setAll(
      contract: c,
      value: 1.5,
      reason: PoomReason.extraWork,
    );

    expect(ledger.totalPoom(c), 7.5);
    expect(ledger.totalWage(c), 1875000);
    expect(container.read(poomLedgerProvider).logs.length, 5);
  });

  test('최대 3.0품까지만 열린다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final ledger = container.read(poomLedgerProvider.notifier);
    final c = contract();

    ledger.setDay(
      contract: c,
      day: c.startDate,
      value: 5,
      reason: PoomReason.extraWork,
    );
    expect(ledger.poomFor(c, c.startDate), 3.0);
  });
}
