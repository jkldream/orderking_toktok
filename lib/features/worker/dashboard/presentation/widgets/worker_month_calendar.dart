import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/month_bar_layout.dart';
import 'package:order_king/shared/widgets/month_calendar_parts.dart';

/// 기술자 '내 스케줄' 월 달력 — 내가 실제로 일한 날.
///
/// 업체 달력([EmployerMonthCalendar])과 **같은 엔진**을 씁니다:
/// 4px 막대, 레인 배정, ‹ › 월 이동, 현장별 파스텔 색.
/// 다른 점은 하나 — 여기는 **보기만** 합니다. 현장 추가·수정·공종 페인팅이 없고,
/// 날짜 칸에 그날 입금 상태(체크 = 입금 확인 완료 / 점 = 체결 예정)만 붙습니다.
class WorkerMonthCalendar extends StatelessWidget {
  const WorkerMonthCalendar({
    super.key,
    required this.focusedMonth,
    required this.selectedDate,
    required this.shifts,
    required this.onSelectDate,
    required this.onShiftMonth,
  });

  final DateTime focusedMonth;
  final DateTime selectedDate;

  /// 그 달의 출역 (하루에 두 현장이면 두 줄)
  final List<WorkerShiftMock> shifts;

  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<int> onShiftMonth;

  static const _weekdayLabels = ['일', '월', '화', '수', '목', '금', '토'];

  /// 입금 표시 크기
  static const markSize = AppSpacing.xs + AppSpacing.hairline;

  /// 같은 현장인지 가르는 이름 — 업체명까지 같아야 한 줄로 이어집니다.
  static String siteKeyOf(WorkerShiftMock shift) =>
      '${shift.companyName}|${shift.siteName}';

  /// 달력 막대의 공통 색 뜻 — 범례와 달력이 같은 말을 쓰도록 한 곳에 둡니다.
  static const barColorLegend = '막대 색 = 현장 (현장마다 다른 색)';

  /// 같은 날 두 현장이면 막대가 위아래 두 줄로 쌓입니다.
  static const overlapLegend = '막대가 두 줄 = 같은 날 두 현장';

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final weeks = monthCalendarWeeks(focusedMonth);

    final monthShifts = shifts
        .where(
          (s) =>
              s.date.year == focusedMonth.year &&
              s.date.month == focusedMonth.month,
        )
        .toList();

    // 연속한 날은 현장별로 한 막대 — 주가 바뀌면 _WorkerWeekRow가 잘라 그립니다.
    // 막대 안에는 **현장명**을 찍습니다 (업체 월 달력과 같은 방식 — 2026-12-19 통일).
    final runs = mergeDayRuns([
      for (final shift in monthShifts)
        MonthBarDay(
          id: siteKeyOf(shift),
          day: shift.day,
          color: SiteColorPalette.at(shift.colorIndex),
          label: shift.siteName,
        ),
    ]);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: '지난달',
                  onPressed: () => onShiftMonth(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    '${focusedMonth.year}년 ${focusedMonth.month}월',
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: '다음달',
                  onPressed: () => onShiftMonth(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Row(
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
            const SizedBox(height: AppSpacing.xs),
            for (final weekStart in weeks)
              _WorkerWeekRow(
                // 주마다 붙는 이름표 — 막대가 날짜 숫자 **아래**에 있는지
                // 테스트가 바로 확인합니다.
                key: ValueKey<String>('worker-week-${_dayKey(weekStart)}'),
                weekStart: weekStart,
                focusedMonth: focusedMonth,
                selectedDate: selectedDate,
                shifts: monthShifts,
                runs: runs,
                onSelectDate: onSelectDate,
              ),
          ],
        ),
      ),
    );
  }
}

class _WorkerWeekRow extends StatelessWidget {
  const _WorkerWeekRow({
    super.key,
    required this.weekStart,
    required this.focusedMonth,
    required this.selectedDate,
    required this.shifts,
    required this.runs,
    required this.onSelectDate,
  });

  final DateTime weekStart;
  final DateTime focusedMonth;
  final DateTime selectedDate;
  final List<WorkerShiftMock> shifts;
  final List<MonthBarRun> runs;
  final ValueChanged<DateTime> onSelectDate;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final segments = layoutWeekBarSegments(weekStart: weekStart, runs: runs);
    final laneCount = segments.isEmpty
        ? 0
        : segments.map((e) => e.lane).reduce((a, b) => a > b ? a : b) + 1;
    final barHeight = MonthCalendarBarMetrics.barHeight;
    final barGap = MonthCalendarBarMetrics.barGap;
    final barsHeight = laneCount == 0
        ? AppSpacing.xs
        : laneCount * (barHeight + barGap) + AppSpacing.xxs;

    // 날짜 숫자 **아래로** 막대가 붙습니다 — 업체 스케줄 달력과 같은 규칙
    // (막대가 숫자 위에 있으면 앞 주 일정으로 읽혀서, 2026-12-17 구름이 1차 검수).
    return Column(
      children: [
        SizedBox(
          height: MonthCalendarMetrics.dayCellHeight,
          child: Row(
            children: List.generate(7, (col) {
              final day = weekStart.add(Duration(days: col));
              final dayShifts = shifts
                  .where(
                    (s) =>
                        s.date.year == day.year &&
                        s.date.month == day.month &&
                        s.date.day == day.day,
                  )
                  .toList();

              return Expanded(
                child: _WorkerDayCell(
                  day: day,
                  focusedMonth: focusedMonth,
                  selectedDate: selectedDate,
                  textTheme: textTheme,
                  weekdayIndex: col,
                  hasWork: dayShifts.isNotEmpty,
                  paidAll:
                      dayShifts.isNotEmpty && dayShifts.every((s) => s.paid),
                  // 0품(우천·결근)만 있는 날 — 일했지만 정산에서 빠진 휴무
                  isRest:
                      dayShifts.isNotEmpty &&
                      dayShifts.every((s) => s.poom <= 0),
                  // 업체·팀장이 품수를 고친 날 — `*` (스펙 1.4)
                  changed: dayShifts.any((s) => s.changed),
                  onTap: () => onSelectDate(day),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: MonthCalendarMetrics.dayToBarGap),
        SizedBox(
          key: ValueKey<String>(
            'worker-week-bars-${WorkerMonthCalendar._dayKey(weekStart)}',
          ),
          height: barsHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cellWidth = constraints.maxWidth / 7;
              return Stack(
                children: [
                  for (final segment in segments)
                    Positioned(
                      left: segment.startCol * cellWidth + AppSpacing.hairline,
                      width:
                          (segment.endCol - segment.startCol + 1) * cellWidth -
                          AppSpacing.hairline * 2,
                      top: segment.lane * (barHeight + barGap),
                      height: barHeight,
                      child: KeyedSubtree(
                        key: ValueKey<String>(
                          'worker-bar-lane${segment.lane}',
                        ),
                        child: MonthBar(
                          key: ValueKey<String>(
                            'worker-bar-${segment.id}-${segment.startCol}',
                          ),
                          color: segment.color,
                          label: segment.label,
                          onTap: () => onSelectDate(
                            weekStart.add(Duration(days: segment.startCol)),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: MonthCalendarMetrics.weekBottomGap),
      ],
    );
  }
}

class _WorkerDayCell extends StatelessWidget {
  const _WorkerDayCell({
    required this.day,
    required this.focusedMonth,
    required this.selectedDate,
    required this.textTheme,
    required this.weekdayIndex,
    required this.hasWork,
    required this.paidAll,
    required this.isRest,
    required this.changed,
    required this.onTap,
  });

  final DateTime day;
  final DateTime focusedMonth;
  final DateTime selectedDate;
  final TextTheme textTheme;
  final int weekdayIndex;
  final bool hasWork;
  final bool paidAll;

  /// 그날이 전부 0품(우천·현장 사정) — 정산에서 빠져요.
  final bool isRest;

  /// 품수가 고쳐진 날 — 날짜 옆에 `*`
  final bool changed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final inMonth = day.month == focusedMonth.month;
    final selected =
        day.year == selectedDate.year &&
        day.month == selectedDate.month &&
        day.day == selectedDate.day;
    final now = DateTime.now();
    final today =
        day.year == now.year && day.month == now.month && day.day == now.day;
    final weekdayColor = weekdayIndex == 0
        ? AppColors.error
        : (weekdayIndex == 6 ? AppColors.info : AppColors.textPrimary);

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.borderXs,
      child: Container(
        margin: const EdgeInsets.all(AppSpacing.hairline),
        decoration: BoxDecoration(
          color: selected ? AppColors.goldSoft : null,
          borderRadius: AppRadii.borderXs,
          border: selected
              ? Border.all(color: AppColors.gold)
              : (today ? Border.all(color: AppColors.divider) : null),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${day.day}',
                  style: textTheme.labelMedium!.copyWith(
                    color: inMonth
                        ? (selected ? AppColors.gold : weekdayColor)
                        : AppColors.textTertiary.withValues(alpha: 0.4),
                    fontWeight: selected ? FontWeight.bold : null,
                  ),
                ),
                // 품수를 고친 날 — `*` + 아이콘 (스펙 1.4)
                if (changed && inMonth)
                  Text(
                    '*',
                    style: textTheme.labelMedium!.copyWith(
                      color: AppColors.warning,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.hairline),
            if (isRest && inMonth)
              Icon(
                Icons.water_drop_outlined,
                size: WorkerMonthCalendar.markSize,
                color: AppColors.info,
              )
            else if (hasWork)
              Icon(
                paidAll ? Icons.check_rounded : Icons.circle,
                size: WorkerMonthCalendar.markSize,
                color: paidAll ? AppColors.success : AppColors.warning,
              )
            else
              const SizedBox(height: WorkerMonthCalendar.markSize),
          ],
        ),
      ),
    );
  }
}
