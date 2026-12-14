import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 공정 페인팅 오버레이 데이터
class ProcessPaintOverlay {
  const ProcessPaintOverlay({
    required this.drafts,
    required this.activeProcessName,
  });

  final Map<String, ProcessPaintDraft> drafts;
  final String? activeProcessName;
}

/// 월 달력 + 현장 연속 막대 / 공정 페인팅
class EmployerMonthCalendar extends StatelessWidget {
  const EmployerMonthCalendar({
    super.key,
    required this.focusedMonth,
    required this.selectedDate,
    required this.sites,
    required this.onSelectDate,
    required this.onShiftMonth,
    this.onPaintDrag,
    this.onOutsidePaintTap,
    this.processPaint,
    this.titleOverride,
  });

  final DateTime focusedMonth;
  final DateTime selectedDate;
  final List<EmployerSiteMock> sites;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<int> onShiftMonth;
  final ValueChanged<DateTime>? onPaintDrag;

  /// 달력 카드 밖이 아니라, 달력 헤더·빈 여백 등 날짜 칸이 아닌 곳을 탭했을 때
  final VoidCallback? onOutsidePaintTap;
  final ProcessPaintOverlay? processPaint;
  final String? titleOverride;

  static const _weekdayLabels = ['일', '월', '화', '수', '목', '금', '토'];

  /// 현장 타임라인 막대 — 슬림 (기존 8px의 절반)
  static const siteBarHeight = 4.0;
  static const dayToBarGap = 2.0;
  static const weekBottomGap = AppSpacing.md;

  static const _barHeight = siteBarHeight;
  static const _barGap = AppSpacing.hairline;
  static const _dayNumberHeight = AppSpacing.lg;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final weeks = _weeksInMonth(focusedMonth);
    final monthSites =
        sites.where((s) => _overlapsMonth(s, focusedMonth)).toList();
    final painting = processPaint != null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          children: [
            GestureDetector(
              onTap: onOutsidePaintTap,
              behavior: HitTestBehavior.opaque,
              child: Row(
                children: [
                  IconButton(
                    onPressed: () {
                      onOutsidePaintTap?.call();
                      onShiftMonth(-1);
                    },
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      titleOverride ??
                          '${focusedMonth.year}년 ${focusedMonth.month}월',
                      textAlign: TextAlign.center,
                      style: textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      onOutsidePaintTap?.call();
                      onShiftMonth(1);
                    },
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: onOutsidePaintTap,
              behavior: HitTestBehavior.opaque,
              child: Row(
                children: List.generate(7, (i) {
                  final color = i == 0
                      ? AppColors.error
                      : (i == 6 ? AppColors.info : AppColors.textSecondary);
                  return Expanded(
                    child: Text(
                      _weekdayLabels[i],
                      textAlign: TextAlign.center,
                      style: textTheme.labelSmall!.copyWith(color: color),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            ...weeks.map(
              (weekStart) => _WeekRow(
                weekStart: weekStart,
                focusedMonth: focusedMonth,
                selectedDate: selectedDate,
                sites: monthSites,
                dayNumberHeight: _dayNumberHeight,
                barHeight: _barHeight,
                barGap: _barGap,
                onSelectDate: onSelectDate,
                onPaintDrag: onPaintDrag,
                processPaint: processPaint,
                painting: painting,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static List<DateTime> _weeksInMonth(DateTime month) {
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

  static bool _overlapsMonth(EmployerSiteMock s, DateTime month) {
    final mStart = DateTime(month.year, month.month, 1);
    final mEnd = DateTime(month.year, month.month + 1, 0);
    final sStart =
        DateTime(s.startDate.year, s.startDate.month, s.startDate.day);
    final sEnd = DateTime(s.endDate.year, s.endDate.month, s.endDate.day);
    return !sEnd.isBefore(mStart) && !sStart.isAfter(mEnd);
  }
}

class _WeekRow extends StatelessWidget {
  const _WeekRow({
    required this.weekStart,
    required this.focusedMonth,
    required this.selectedDate,
    required this.sites,
    required this.dayNumberHeight,
    required this.barHeight,
    required this.barGap,
    required this.onSelectDate,
    required this.painting,
    this.onPaintDrag,
    this.processPaint,
  });

  final DateTime weekStart;
  final DateTime focusedMonth;
  final DateTime selectedDate;
  final List<EmployerSiteMock> sites;
  final double dayNumberHeight;
  final double barHeight;
  final double barGap;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<DateTime>? onPaintDrag;
  final ProcessPaintOverlay? processPaint;
  final bool painting;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final weekEnd = weekStart.add(const Duration(days: 6));

    if (painting && processPaint != null) {
      return _PaintWeekRow(
        weekStart: weekStart,
        focusedMonth: focusedMonth,
        selectedDate: selectedDate,
        processPaint: processPaint!,
        dayNumberHeight: dayNumberHeight,
        onSelectDate: onSelectDate,
        onPaintDrag: onPaintDrag,
      );
    }

    final segments = _laneSegments(weekStart, weekEnd, sites);
    final laneCount = segments.isEmpty
        ? 0
        : segments.map((e) => e.lane).reduce((a, b) => a > b ? a : b) + 1;
    final barsHeight = laneCount == 0
        ? AppSpacing.xs
        : laneCount * (barHeight + barGap) + AppSpacing.xxs;

    return Column(
      children: [
        SizedBox(
          height: barsHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cellW = constraints.maxWidth / 7;
              return Stack(
                children: [
                  for (final seg in segments)
                    Positioned(
                      left: seg.startCol * cellW + AppSpacing.hairline,
                      width: (seg.endCol - seg.startCol + 1) * cellW -
                          AppSpacing.hairline * 2,
                      top: seg.lane * (barHeight + barGap),
                      height: barHeight,
                      child: Container(
                        decoration: BoxDecoration(
                          color: SiteColorPalette.at(seg.site.colorIndex),
                          borderRadius: BorderRadius.zero,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: EmployerMonthCalendar.dayToBarGap),
        SizedBox(
          height: dayNumberHeight,
          child: Row(
            children: List.generate(7, (col) {
              final day = weekStart.add(Duration(days: col));
              return Expanded(
                child: _DayCell(
                  day: day,
                  focusedMonth: focusedMonth,
                  selectedDate: selectedDate,
                  textTheme: textTheme,
                  weekdayIndex: col,
                  onTap: () => onSelectDate(day),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: EmployerMonthCalendar.weekBottomGap),
      ],
    );
  }

  static List<_BarSegment> _laneSegments(
    DateTime weekStart,
    DateTime weekEnd,
    List<EmployerSiteMock> sites,
  ) {
    final raw = <_BarSegment>[];
    for (final site in sites) {
      final s = DateTime(
        site.startDate.year,
        site.startDate.month,
        site.startDate.day,
      );
      final e = DateTime(
        site.endDate.year,
        site.endDate.month,
        site.endDate.day,
      );
      if (e.isBefore(weekStart) || s.isAfter(weekEnd)) continue;

      final startCol =
          s.isBefore(weekStart) ? 0 : s.difference(weekStart).inDays;
      final endCol = e.isAfter(weekEnd) ? 6 : e.difference(weekStart).inDays;
      raw.add(
        _BarSegment(
          site: site,
          startCol: startCol.clamp(0, 6),
          endCol: endCol.clamp(0, 6),
          lane: 0,
        ),
      );
    }

    raw.sort((a, b) {
      final c = a.startCol.compareTo(b.startCol);
      if (c != 0) return c;
      return (b.endCol - b.startCol).compareTo(a.endCol - a.startCol);
    });

    final laneEnds = <int>[];
    final placed = <_BarSegment>[];
    for (final seg in raw) {
      var lane = 0;
      while (lane < laneEnds.length && laneEnds[lane] >= seg.startCol) {
        lane++;
      }
      if (lane == laneEnds.length) {
        laneEnds.add(seg.endCol);
      } else {
        laneEnds[lane] = seg.endCol;
      }
      placed.add(
        _BarSegment(
          site: seg.site,
          startCol: seg.startCol,
          endCol: seg.endCol,
          lane: lane,
        ),
      );
    }
    return placed;
  }
}

class _PaintWeekRow extends StatelessWidget {
  const _PaintWeekRow({
    required this.weekStart,
    required this.focusedMonth,
    required this.selectedDate,
    required this.processPaint,
    required this.dayNumberHeight,
    required this.onSelectDate,
    this.onPaintDrag,
  });

  final DateTime weekStart;
  final DateTime focusedMonth;
  final DateTime selectedDate;
  final ProcessPaintOverlay processPaint;
  final double dayNumberHeight;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<DateTime>? onPaintDrag;

  int _key(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final active = processPaint.activeProcessName;
    final activeDraft =
        active == null ? null : processPaint.drafts[active];

    // 다른 공정: 얇은 바용 세그먼트
    final thinBars =
        <({int startCol, int endCol, String name, int? colorOverride, int lane})>[];
    final laneEnds = <int>[];
    for (final draft in processPaint.drafts.values) {
      if (draft.name == active) continue;
      final cols = <int>[];
      for (var col = 0; col < 7; col++) {
        final day = weekStart.add(Duration(days: col));
        if (draft.dayKeys.contains(_key(day))) cols.add(col);
      }
      if (cols.isEmpty) continue;
      // merge contiguous
      var start = cols.first;
      var prev = cols.first;
      for (var i = 1; i <= cols.length; i++) {
        if (i < cols.length && cols[i] == prev + 1) {
          prev = cols[i];
          continue;
        }
        var lane = 0;
        while (lane < laneEnds.length && laneEnds[lane] >= start) {
          lane++;
        }
        if (lane == laneEnds.length) {
          laneEnds.add(prev);
        } else {
          laneEnds[lane] = prev;
        }
        thinBars.add((
          startCol: start,
          endCol: prev,
          name: draft.name,
          colorOverride: draft.colorOverrideArgb,
          lane: lane,
        ));
        if (i < cols.length) {
          start = cols[i];
          prev = cols[i];
        }
      }
    }

    final thinBarHeight = EmployerMonthCalendar.siteBarHeight;
    final thinBarGap = AppSpacing.hairline;
    final thinHeight = laneEnds.isEmpty
        ? 0.0
        : laneEnds.length * (thinBarHeight + thinBarGap);

    return Column(
      children: [
        SizedBox(
          height: dayNumberHeight + AppSpacing.sm,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cellW = constraints.maxWidth / 7;
              return GestureDetector(
                onPanUpdate: onPaintDrag == null
                    ? null
                    : (details) {
                        final box = context.findRenderObject() as RenderBox?;
                        if (box == null) return;
                        final local = box.globalToLocal(details.globalPosition);
                        final col = (local.dx / cellW).floor().clamp(0, 6);
                        onPaintDrag!(weekStart.add(Duration(days: col)));
                      },
                child: Stack(
                  children: [
                    Row(
                      children: List.generate(7, (col) {
                        final day = weekStart.add(Duration(days: col));
                        final filled = activeDraft?.dayKeys.contains(_key(day)) ??
                            false;
                        final fillColor = activeDraft == null
                            ? null
                            : SiteColorPalette.forProcess(
                                activeDraft.name,
                                orderIndex: processPaint.drafts.keys
                                    .toList()
                                    .indexOf(activeDraft.name),
                                colorOverrideArgb:
                                    activeDraft.colorOverrideArgb,
                              );

                        return Expanded(
                          child: GestureDetector(
                            onTap: () => onSelectDate(day),
                            child: Container(
                              margin: const EdgeInsets.all(AppSpacing.hairline),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: filled
                                    ? fillColor?.withValues(alpha: 0.85)
                                    : null,
                                borderRadius: AppRadii.borderXs,
                                border: _sameDay(day, selectedDate)
                                    ? Border.all(color: AppColors.gold)
                                    : null,
                              ),
                              child: Text(
                                '${day.day}',
                                style: textTheme.labelMedium!.copyWith(
                                  color: day.month == focusedMonth.month
                                      ? (filled
                                          ? AppColors.textPrimary
                                          : AppColors.textPrimary)
                                      : AppColors.textTertiary
                                          .withValues(alpha: 0.4),
                                  fontWeight: filled ? FontWeight.bold : null,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        if (thinHeight > 0)
          SizedBox(
            height: thinHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final cellW = constraints.maxWidth / 7;
                return Stack(
                  children: [
                    for (final bar in thinBars)
                      Positioned(
                        left: bar.startCol * cellW + AppSpacing.hairline,
                        width: (bar.endCol - bar.startCol + 1) * cellW -
                            AppSpacing.hairline * 2,
                        top: bar.lane * (thinBarHeight + thinBarGap),
                        height: thinBarHeight,
                        child: Container(
                          decoration: BoxDecoration(
                            color: SiteColorPalette.forProcess(
                              bar.name,
                              orderIndex: processPaint.drafts.keys
                                  .toList()
                                  .indexOf(bar.name),
                              colorOverrideArgb: bar.colorOverride,
                            ),
                            borderRadius: BorderRadius.zero,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.focusedMonth,
    required this.selectedDate,
    required this.textTheme,
    required this.weekdayIndex,
    required this.onTap,
  });

  final DateTime day;
  final DateTime focusedMonth;
  final DateTime selectedDate;
  final TextTheme textTheme;
  final int weekdayIndex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final inMonth = day.month == focusedMonth.month;
    final selected = day.year == selectedDate.year &&
        day.month == selectedDate.month &&
        day.day == selectedDate.day;
    final today = day.year == DateTime.now().year &&
        day.month == DateTime.now().month &&
        day.day == DateTime.now().day;
    final weekdayColor = weekdayIndex == 0
        ? AppColors.error
        : (weekdayIndex == 6 ? AppColors.info : AppColors.textPrimary);

    return InkWell(
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        decoration: selected
            ? BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.goldSoft,
                border: Border.all(color: AppColors.gold),
              )
            : (today
                ? BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.divider),
                  )
                : null),
        child: Text(
          '${day.day}',
          style: textTheme.labelMedium!.copyWith(
            color: inMonth
                ? (selected ? AppColors.gold : weekdayColor)
                : AppColors.textTertiary.withValues(alpha: 0.4),
            fontWeight: selected ? FontWeight.bold : null,
          ),
        ),
      ),
    );
  }
}

class _BarSegment {
  const _BarSegment({
    required this.site,
    required this.startCol,
    required this.endCol,
    required this.lane,
  });

  final EmployerSiteMock site;
  final int startCol;
  final int endCol;
  final int lane;
}
