import 'package:flutter/foundation.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 등급 열 순서 — 스펙 2.1.3 "기공/준공/초공이 열인 투입 체킹 표".
const List<String> kInputCheckGrades = ['기공', '준공', '초공'];

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// 투입 체킹 표의 한 칸.
///
/// [planned] = 계약(공종 계획) 때 약속한 등급별 인원수, [actual] = 그날 실제 배치.
/// 바뀐 날은 화면이 **원래 숫자와 바뀐 숫자를 함께**(`1→0`) 적습니다.
@immutable
class InputCheckCell {
  const InputCheckCell({required this.planned, required this.actual});

  final int planned;
  final int actual;

  bool get changed => planned != actual;

  /// `2` 또는 `2→1` — 변경된 날만 두 숫자를 함께 보여 줍니다 (스펙 2.1.3).
  String get label => changed ? '$planned→$actual' : '$actual';
}

/// 투입 체킹 표의 하루(행).
@immutable
class InputCheckDay {
  const InputCheckDay({
    required this.day,
    required this.cells,
    required this.poom,
    required this.amount,
    required this.stage,
    this.isToday = false,
    this.isTomorrow = false,
  });

  final DateTime day;

  /// 등급 이름 → 칸 (기공·준공·초공 순서는 [kInputCheckGrades])
  final Map<String, InputCheckCell> cells;

  /// 그날 누적 품수(계약·품수 장부 합계)
  final double poom;

  /// 그날 예상 정산액 (품수 × 일당)
  final int amount;

  /// 기록 단계 — 예정 / 당일 기록 / 최종 확정 (스펙 1.4)
  final InputDayStage stage;

  final bool isToday;
  final bool isTomorrow;

  bool get changed => cells.values.any((c) => c.changed);

  /// '2/3 · 1' 같은 화면 차례표
  String get monthDayLabel => '${day.month}/${day.day}';

  int headcount(String grade) => cells[grade]?.actual ?? 0;
  int plannedHeadcount(String grade) => cells[grade]?.planned ?? 0;

  /// '기공 2 · 준공 1 · 초공 0' — 큰 숫자 카드가 쓰는 한 줄
  String summary({bool planned = false}) {
    final parts = <String>[];
    for (final grade in kInputCheckGrades) {
      final cell = cells[grade];
      if (cell == null) continue;
      final value = planned ? cell.planned : cell.actual;
      parts.add('$grade $value');
    }
    return parts.join(' · ');
  }
}

/// 업체 **투입 체킹 표** 한 벌 — 스펙 2.1.3 (확정 2026-12-18).
///
/// - 날짜가 행, 기공/준공/초공이 열입니다.
/// - 계약(공종 계획) 때 약속한 등급별 인원수가 전 기간 기본값으로 깔리고,
///   변경이 생긴 날만 그 칸이 계획과 달라집니다(원래 숫자와 함께 표시).
/// - 오늘 투입을 크게, 내일 예정을 미리 보여 주고, 표 아래 누적 품수·예상 정산액을 씁니다.
@immutable
class InputCheckTableData {
  const InputCheckTableData({
    required this.grades,
    required this.days,
    required this.cumulativePoom,
    required this.plannedPoom,
    required this.cumulativeAmount,
    required this.expectedAmount,
    required this.today,
    required this.tomorrow,
  });

  final List<String> grades;
  final List<InputCheckDay> days;

  /// 오늘까지 누적 품수 (실적)
  final double cumulativePoom;

  /// 전 기간 계획 품수 (예정)
  final double plannedPoom;

  /// 오늘까지 예상 정산액 (실적)
  final int cumulativeAmount;

  /// 전 기간 예상 정산액
  final int expectedAmount;

  final InputCheckDay? today;
  final InputCheckDay? tomorrow;

  bool get isEmpty => days.isEmpty;

  List<InputCheckDay> get changedDays =>
      days.where((d) => d.changed).toList();

  /// 표 아래 한 줄 — '누적 6.0품 · 예상 정산액 1,560,000원'
  String get totalsLine =>
      '누적 ${_poom(cumulativePoom)}품 · 예상 정산액 ${_won(expectedAmount)}';

  /// 오늘 카드의 큰 숫자 — '기공 2 · 준공 1 · 초공 0'
  String get todaySummary => today?.summary() ?? '오늘 투입 없음';

  /// 내일 카드 — '2/19 · 기공 2 · 준공 1 · 초공 0'
  String get tomorrowSummary => tomorrow == null
      ? '내일 예정 없음'
      : '${tomorrow!.monthDayLabel} · ${tomorrow!.summary()}';

  static String _poom(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  static String _won(int value) {
    final s = value.abs().toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '${buf.toString()}원';
  }
}

/// 계약·공종 계획·품수 장부 → 투입 체킹 표 (화면과 테스트가 같은 함수를 씁니다).
///
/// [contracts]는 그 현장·공종의 계약만 넘깁니다. 미출역으로 기록된 계약은
/// 그날 사람이 나오지 않은 것이므로 인원·품수 집계에서 뺍니다.
InputCheckTableData buildInputCheckTable({
  required SiteProcessMock process,
  required List<ContractMock> contracts,
  required Map<String, Map<int, double>> poomValues,
  required DateTime today,
}) {
  final t = _dateOnly(today);
  final start = _dateOnly(process.startDate);
  final end = _dateOnly(process.endDate);

  final planned = <String, int>{
    '기공': process.seniorHeadcount,
    '준공': process.midHeadcount,
    '초공': process.juniorHeadcount,
  };

  final active = contracts.where((c) => !c.noShow).toList();
  String gradeOf(ContractMock c) =>
      c.techTier.trim().isEmpty ? '기공' : c.techTier.trim();

  final days = <InputCheckDay>[];
  var cumulativePoom = 0.0;
  var cumulativeAmount = 0;
  var expectedAmount = 0;
  InputCheckDay? todayRow;
  InputCheckDay? tomorrowRow;

  for (var d = start; !d.isAfter(end); d = d.add(const Duration(days: 1))) {
    final key = d.year * 10000 + d.month * 100 + d.day;
    final onDay = active.where((c) => c.coversDay(d)).toList();

    final cells = <String, InputCheckCell>{};
    for (final grade in kInputCheckGrades) {
      var actual = 0;
      for (final c in onDay) {
        if (gradeOf(c) != grade) continue;
        final poom = poomValues[c.id]?[key] ?? c.poomOn(d);
        if (poom > 0) actual++;
      }
      cells[grade] = InputCheckCell(
        planned: planned[grade] ?? 0,
        actual: actual,
      );
    }

    var poom = 0.0;
    var amount = 0;
    for (final c in onDay) {
      final dayPoom = poomValues[c.id]?[key] ?? c.poomOn(d);
      poom += dayPoom;
      amount += (dayPoom * c.dailyWage).round();
    }

    final stage = _stageOf(d, t, active, poomValues);
    final row = InputCheckDay(
      day: d,
      cells: cells,
      poom: poom,
      amount: amount,
      stage: stage,
      isToday: d == t,
      isTomorrow: d == t.add(const Duration(days: 1)),
    );
    days.add(row);
    expectedAmount += amount;
    if (!d.isAfter(t)) {
      cumulativePoom += poom;
      cumulativeAmount += amount;
      todayRow = d == t ? row : todayRow;
    }
    if (d == t.add(const Duration(days: 1))) tomorrowRow = row;
  }

  return InputCheckTableData(
    grades: kInputCheckGrades,
    days: days,
    cumulativePoom: cumulativePoom,
    plannedPoom: days.fold<double>(0, (sum, d) => sum + d.poom),
    cumulativeAmount: cumulativeAmount,
    expectedAmount: expectedAmount,
    today: todayRow,
    tomorrow: tomorrowRow,
  );
}

/// 하루의 기록 단계 — 계약 중 하나라도 잠겨 있지 않고 날짜가 지났으면 '당일 기록'.
InputDayStage _stageOf(
  DateTime day,
  DateTime today,
  List<ContractMock> contracts,
  Map<String, Map<int, double>> poomValues,
) {
  if (contracts.isEmpty) {
    return day.isAfter(today) ? InputDayStage.planned : InputDayStage.recorded;
  }
  if (contracts.every((c) => c.lockedAt(today))) return InputDayStage.locked;
  return day.isAfter(today) ? InputDayStage.planned : InputDayStage.recorded;
}
