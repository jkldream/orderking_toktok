import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_spacing.dart';

/// 월 달력 막대의 공통 치수.
///
/// 업체 스케줄 달력과 기술자 출역 달력이 **같은 막대**로 보이도록
/// 한 곳에서 정합니다. (4px 막대·2px 틈 — 7월에 정한 값 그대로)
abstract final class MonthCalendarMetrics {
  MonthCalendarMetrics._();

  /// 현장 타임라인 막대 높이 — 7월 8px의 절반
  static const barHeight = 4.0;

  /// 레인 사이 틈
  static const barGap = AppSpacing.hairline;

  /// 날짜 숫자와 막대 사이
  static const dayToBarGap = 2.0;

  /// 주와 주 사이
  static const weekBottomGap = AppSpacing.md;

  /// 날짜 칸 높이 (숫자 + 입금 표시)
  static const dayCellHeight = AppSpacing.xl;
}

/// 달력 한 주에 그릴 막대 하나 (현장 하나 = 색 하나)
class MonthBarRun {
  const MonthBarRun({
    required this.id,
    required this.start,
    required this.end,
    required this.color,
    this.label = '',
  });

  /// 같은 현장의 조각을 묶는 이름 (현장 id / 색 묶음)
  final String id;
  final DateTime start;
  final DateTime end;
  final Color color;

  /// 막대 위에 직접 찍는 이름 — 색만으로 어느 현장인지 알 수 없을 때 (업체 달력)
  final String label;
}

/// 하루짜리 출역 표시 — 연속한 날은 [mergeDayRuns]에서 하나로 이어집니다.
class MonthBarDay {
  const MonthBarDay({
    required this.id,
    required this.day,
    required this.color,
    this.label = '',
  });

  final String id;
  final DateTime day;
  final Color color;

  /// 이어진 막대 안에 찍을 이름 (개인=현장명, 팀=팀원 이름)
  final String label;
}

/// 주 안에서 자리를 잡은 막대 조각
class MonthBarSegment {
  const MonthBarSegment({
    required this.id,
    required this.startCol,
    required this.endCol,
    required this.lane,
    required this.color,
    this.label = '',
  });

  /// 0(일)~6(토)
  final int startCol;
  final int endCol;

  /// 0이 맨 위 레인 — 겹치는 현장은 아래 레인으로 쌓입니다.
  final int lane;

  final String id;
  final Color color;

  /// 막대 위에 직접 찍는 이름 (비어 있으면 색만)
  final String label;
}

DateTime monthCalendarDateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// 그 달을 덮는 일~토 주들의 첫 날
List<DateTime> monthCalendarWeeks(DateTime month) {
  final first = DateTime(month.year, month.month, 1);
  final start = first.subtract(Duration(days: first.weekday % 7));
  final last = DateTime(month.year, month.month + 1, 0);
  final end = last.add(Duration(days: 6 - (last.weekday % 7)));
  final weeks = <DateTime>[];
  for (var d = start; !d.isAfter(end); d = d.add(const Duration(days: 7))) {
    weeks.add(d);
  }
  return weeks;
}

/// 하루짜리 표시들을 현장별로 **연속한 날끼리** 이어 하나의 막대로 만듭니다.
///
/// 주가 바뀌면 [layoutWeekBarSegments]가 잘라 주므로, 1일~말일 사이는 이어집니다.
List<MonthBarRun> mergeDayRuns(List<MonthBarDay> days) {
  if (days.isEmpty) return const [];

  final sorted = [...days]
    ..sort((a, b) {
      final byId = a.id.compareTo(b.id);
      if (byId != 0) return byId;
      return a.day.compareTo(b.day);
    });

  final runs = <MonthBarRun>[];
  var runStart = sorted.first.day;
  var runEnd = sorted.first.day;
  var runId = sorted.first.id;
  var runColor = sorted.first.color;
  var runLabel = sorted.first.label;

  void flush() {
    runs.add(
      MonthBarRun(
        id: runId,
        start: runStart,
        end: runEnd,
        color: runColor,
        label: runLabel,
      ),
    );
  }

  for (final item in sorted.skip(1)) {
    final day = monthCalendarDateOnly(item.day);
    final continues = item.id == runId && day.difference(runEnd).inDays == 1;
    if (continues) {
      runEnd = day;
      continue;
    }
    flush();
    runId = item.id;
    runStart = day;
    runEnd = day;
    runColor = item.color;
    runLabel = item.label;
  }
  flush();
  return runs;
}

/// 한 주(일~토) 안에서 겹치는 막대를 위아래 레인으로 배정합니다.
///
/// 업체 달력의 7월 엔진(`_laneSegments`)을 그대로 옮긴 것 — 정렬 규칙과
/// 레인 배정 방식이 같아 두 달력의 막대가 같은 모양으로 나옵니다.
List<MonthBarSegment> layoutWeekBarSegments({
  required DateTime weekStart,
  required List<MonthBarRun> runs,
}) {
  final start = monthCalendarDateOnly(weekStart);
  final end = start.add(const Duration(days: 6));

  final raw = <MonthBarSegment>[];
  for (final run in runs) {
    final runStart = monthCalendarDateOnly(run.start);
    final runEnd = monthCalendarDateOnly(run.end);
    if (runEnd.isBefore(start) || runStart.isAfter(end)) continue;

    final startCol = runStart.isBefore(start)
        ? 0
        : runStart.difference(start).inDays;
    final endCol = runEnd.isAfter(end) ? 6 : runEnd.difference(start).inDays;
    raw.add(
      MonthBarSegment(
        id: run.id,
        startCol: startCol.clamp(0, 6),
        endCol: endCol.clamp(0, 6),
        lane: 0,
        color: run.color,
        label: run.label,
      ),
    );
  }

  raw.sort((a, b) {
    final c = a.startCol.compareTo(b.startCol);
    if (c != 0) return c;
    return (b.endCol - b.startCol).compareTo(a.endCol - a.startCol);
  });

  final laneEnds = <int>[];
  final placed = <MonthBarSegment>[];
  for (final segment in raw) {
    var lane = 0;
    while (lane < laneEnds.length && laneEnds[lane] >= segment.startCol) {
      lane++;
    }
    if (lane == laneEnds.length) {
      laneEnds.add(segment.endCol);
    } else {
      laneEnds[lane] = segment.endCol;
    }
    placed.add(
      MonthBarSegment(
        id: segment.id,
        startCol: segment.startCol,
        endCol: segment.endCol,
        lane: lane,
        color: segment.color,
        label: segment.label,
      ),
    );
  }
  return placed;
}
