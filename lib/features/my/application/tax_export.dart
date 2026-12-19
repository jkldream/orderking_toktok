import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 세무 내보내기 범위는 **정산 장부만** (스펙 2.4.1·3.2·4.5).
/// 날짜·현장·공종·품수·금액·입금 확인 상태만 담습니다.
/// 신분증·통장 사본 등 서류 이미지(안심 서류)는 서버에 저장하지 않으며
/// 내보내기 자료에도 포함되지 않습니다.
enum LedgerStatus {
  confirmed('입금 확인 완료'),
  sentAwaitingConfirm('입금 완료 · 확인 대기'),
  due('입금 대기'),
  scheduled('체결 예정'),
  selfReported('외부 일감 · 자기 신고');

  const LedgerStatus(this.label);

  final String label;
}

class TaxLedgerRow {
  const TaxLedgerRow({
    required this.date,
    required this.siteName,
    required this.trade,
    required this.workerName,
    required this.poom,
    required this.amountWon,
    required this.status,
  });

  final DateTime date;
  final String siteName;
  final String trade;
  final String workerName;
  final double poom;
  final int amountWon;

  /// [LedgerStatus.label]
  final String status;

  String get dateLabel {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)}';
  }
}

String poomLabel(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(1);

bool _isWorkerContract(ContractMock c) =>
    c.siteId.startsWith('site-w') || c.workerName == Mocks.myProfile.nickname;

/// 계약·날짜별 품수에서 정산 장부 줄을 만듭니다.
///
/// - [workerSide] true: 기술자(내 출역) 쪽 계약만
/// - [workerSide] false: 업체(내가 부른 인력) 쪽 계약만
List<TaxLedgerRow> buildTaxLedger({
  required List<ContractMock> contracts,
  required List<EmployerSiteMock> sites,
  required bool workerSide,
  DateTime? today,
  List<ExternalJobMock> externalJobs = const <ExternalJobMock>[],
}) {
  final now = today ?? DateTime.now();
  final todayDate = DateTime(now.year, now.month, now.day);
  final siteNames = {for (final s in sites) s.id: s.siteName};
  final rows = <TaxLedgerRow>[];

  for (final c in contracts) {
    if (workerSide && c.isMockPlacement) continue;
    if (_isWorkerContract(c) != workerSide) continue;
    final siteName = siteNames[c.siteId] ?? c.employerName;
    for (final day in c.days) {
      final d = DateTime(day.year, day.month, day.day);
      final poom = c.poomOn(d);
      final LedgerStatus status;
      if (c.isPaidOn(d)) {
        status = LedgerStatus.confirmed;
      } else if (c.paymentSent) {
        status = LedgerStatus.sentAwaitingConfirm;
      } else if (d.isBefore(todayDate)) {
        status = LedgerStatus.due;
      } else {
        status = LedgerStatus.scheduled;
      }
      rows.add(
        TaxLedgerRow(
          date: d,
          siteName: siteName,
          trade: c.trade,
          workerName: c.workerName,
          poom: poom,
          amountWon: (poom * c.dailyWage).round(),
          status: status.label,
        ),
      );
    }
  }

  // 외부 일감(직접 받은 일)은 기술자 세무 장부에만 산입합니다 (스펙 3.2).
  if (workerSide) {
    for (final e in externalJobs) {
      final d = DateTime(e.date.year, e.date.month, e.date.day);
      rows.add(
        TaxLedgerRow(
          date: d,
          siteName: e.siteName,
          trade: e.trade,
          workerName: Mocks.myProfile.nickname,
          poom: e.poom,
          amountWon: e.amount,
          status: LedgerStatus.selfReported.label,
        ),
      );
    }
  }

  rows.sort((a, b) => a.date.compareTo(b.date));
  return rows;
}

double ledgerTotalPoom(List<TaxLedgerRow> rows) =>
    rows.fold<double>(0, (sum, r) => sum + r.poom);

int ledgerTotalWon(List<TaxLedgerRow> rows) =>
    rows.fold<int>(0, (sum, r) => sum + r.amountWon);

String _csvCell(String value) {
  final needsQuote =
      value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r');
  if (!needsQuote) return value;
  return '"${value.replaceAll('"', '""')}"';
}

/// CSV 문자열 — 첫 줄은 머리글, 엑셀에서 한글이 깨지지 않도록 BOM을 붙입니다.
String buildTaxLedgerCsv(List<TaxLedgerRow> rows) {
  final buffer = StringBuffer()
    ..write('\uFEFF')
    ..write('날짜,현장,공종,워커,품수,금액(원),입금 확인\r\n');
  for (final r in rows) {
    buffer
      ..write(
        [
          r.dateLabel,
          r.siteName,
          r.trade,
          r.workerName,
          poomLabel(r.poom),
          '${r.amountWon}',
          r.status,
        ].map(_csvCell).join(','),
      )
      ..write('\r\n');
  }
  return buffer.toString();
}

/// **화면 미리보기용** CSV — 내용은 [buildTaxLedgerCsv]와 같고 줄바꿈만 LF로 맞춥니다.
///
/// 실제 CSV는 엑셀에서 줄이 제대로 나뉘도록 CRLF(`\r\n`)를 쓰지만, Flutter의
/// SelectableText는 `\r`을 줄바꿈으로 읽지 않고 글자로 그려 줄 끝에 `☒`가
/// 붙습니다 (2026-12-19 조민2 검수 4). 복사·저장용은 CRLF 그대로 둡니다.
String buildTaxLedgerCsvPreview(List<TaxLedgerRow> rows) {
  final csv = buildTaxLedgerCsv(rows);
  final noBom = csv.startsWith('\uFEFF') ? csv.substring(1) : csv;
  return noBom.replaceAll('\r\n', '\n');
}

/// 탈퇴 보류 판정 (스펙 1.14) — 진행 중이거나 미확인 정산이 남은 계약.
/// 해당 건이 모두 종료·확인된 뒤에만 탈퇴할 수 있습니다.
class WithdrawalBlocker {
  const WithdrawalBlocker({
    required this.contractId,
    required this.label,
    required this.reason,
    required this.unpaidDayCount,
  });

  final String contractId;
  final String label;
  final String reason;
  final int unpaidDayCount;
}

List<WithdrawalBlocker> withdrawalBlockers({
  required List<ContractMock> contracts,
  required List<EmployerSiteMock> sites,
  required bool workerSide,
  DateTime? today,
}) {
  final now = today ?? DateTime.now();
  final todayDate = DateTime(now.year, now.month, now.day);
  final siteNames = {for (final s in sites) s.id: s.siteName};
  final blockers = <WithdrawalBlocker>[];

  for (final c in contracts) {
    if (workerSide && c.isMockPlacement) continue;
    if (_isWorkerContract(c) != workerSide) continue;

    final end = DateTime(c.endDate.year, c.endDate.month, c.endDate.day);
    final ongoing = !end.isBefore(todayDate);
    final unpaid = c.unpaidDays.length;
    if (!ongoing && unpaid == 0) continue;

    final label = siteNames[c.siteId] ?? c.employerName;
    final reason = ongoing
        ? (unpaid > 0 ? '진행 중 · 미지불 $unpaid일' : '진행 중')
        : '미지불 정산 $unpaid일';
    blockers.add(
      WithdrawalBlocker(
        contractId: c.id,
        label: label,
        reason: reason,
        unpaidDayCount: unpaid,
      ),
    );
  }
  return blockers;
}
