import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/month_bar_layout.dart';

/// 공종 페인팅 오버레이 데이터
class ProcessPaintOverlay {
  const ProcessPaintOverlay({
    required this.drafts,
    required this.activeProcessName,
  });

  final Map<String, ProcessPaintDraft> drafts;
  final String? activeProcessName;
}

/// 월 달력 + 현장 연속 막대 / 공종 페인팅
class EmployerMonthCalendar extends StatelessWidget {
  const EmployerMonthCalendar({
    super.key,
    required this.focusedMonth,
    required this.selectedDate,
    required this.sites,
    required this.onSelectDate,
    required this.onShiftMonth,
    this.onPaintDrag,
    this.onPaintErase,
    this.onOutsidePaintTap,
    this.onSelectSite,
    this.processPaint,
    this.titleOverride,
    this.exceptionDays = const {},
  });

  final DateTime focusedMonth;
  final DateTime selectedDate;
  final List<EmployerSiteMock> sites;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<int> onShiftMonth;
  final ValueChanged<DateTime>? onPaintDrag;

  /// 드래그 지우기 — 이미 칠한 날에서 드래그를 시작하면 그 날들을 지웁니다.
  final ValueChanged<DateTime>? onPaintErase;

  /// 달력 카드 밖이 아니라, 달력 헤더·빈 여백 등 날짜 칸이 아닌 곳을 탭했을 때
  final VoidCallback? onOutsidePaintTap;

  /// 현장 색 범례에서 현장 이름을 눌렀을 때 — 그 현장의 날짜로 이동해 카드를 엽니다.
  final ValueChanged<String>? onSelectSite;
  final ProcessPaintOverlay? processPaint;
  final String? titleOverride;

  /// 품수를 고친 날 (`*` + 아이콘 표시 — 스펙 1.4). dayKey = y*10000+m*100+d
  final Set<int> exceptionDays;

  static const _weekdayLabels = ['일', '월', '화', '수', '목', '금', '토'];

  /// 현장 타임라인 막대 — 슬림 (기존 8px의 절반)
  /// 기술자 출역 달력과 같은 치수를 [MonthCalendarMetrics]에서 가져옵니다.
  static const siteBarHeight = MonthCalendarMetrics.barHeight;
  static const dayToBarGap = MonthCalendarMetrics.dayToBarGap;
  static const weekBottomGap = MonthCalendarMetrics.weekBottomGap;

  static const _barHeight = siteBarHeight;
  static const _barGap = MonthCalendarMetrics.barGap;
  static const _dayNumberHeight = AppSpacing.lg;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final weeks = monthCalendarWeeks(focusedMonth);
    final monthSites = sites
        .where((s) => _overlapsMonth(s, focusedMonth))
        .toList();
    final monthStart = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final monthEnd = DateTime(focusedMonth.year, focusedMonth.month + 1, 0);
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
                monthStart: monthStart,
                monthEnd: monthEnd,
                onSelectDate: onSelectDate,
                onPaintDrag: onPaintDrag,
                onPaintErase: onPaintErase,
                processPaint: processPaint,
                painting: painting,
                exceptionDays: exceptionDays,
              ),
            ),
            // 막대만으로는 어느 현장인지 알 수 없습니다 —
            // 이 달에 걸친 현장의 색과 이름을 달력 아래에 나란히 보여 줍니다.
            // (구름이 2차 검수 1.2: 현장명 라벨·범례 없음)
            if (!painting)
              _SiteColorLegend(
                sites: monthSites,
                onSelectSite: onSelectSite,
              ),
          ],
        ),
      ),
    );
  }

  static bool _overlapsMonth(EmployerSiteMock s, DateTime month) {
    final mStart = DateTime(month.year, month.month, 1);
    final mEnd = DateTime(month.year, month.month + 1, 0);
    final sStart = DateTime(
      s.startDate.year,
      s.startDate.month,
      s.startDate.day,
    );
    final sEnd = DateTime(s.endDate.year, s.endDate.month, s.endDate.day);
    return !sEnd.isBefore(mStart) && !sStart.isAfter(mEnd);
  }
}

/// 달력 아래 현장 색 범례 — 막대 색 = 현장 색을 이름과 함께 보여 줍니다.
///
/// · 이 달에 걸친 현장만 (달을 옮기면 그 달 기준으로 바뀝니다)
/// · 현장 이름을 누르면 그 현장의 날짜로 이동해 아래 현장 카드를 펼칩니다
/// · 이 달에 현장이 없으면 빈 달임을 한 줄로 알려 줍니다
///   (막대가 사라진 것처럼 보이지 않게)
class _SiteColorLegend extends StatelessWidget {
  const _SiteColorLegend({required this.sites, this.onSelectSite});

  final List<EmployerSiteMock> sites;
  final ValueChanged<String>? onSelectSite;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (sites.isEmpty) {
      return Padding(
        key: const ValueKey('site-legend-empty'),
        padding: const EdgeInsets.only(top: AppSpacing.xs),
        child: Text(
          '이 달에 걸친 현장이 없습니다.',
          textAlign: TextAlign.center,
          style: textTheme.labelSmall!.copyWith(
            color: AppColors.textTertiary,
          ),
        ),
      );
    }

    final sorted = [...sites]..sort((a, b) => a.startDate.compareTo(b.startDate));

    return Padding(
      key: const ValueKey('site-color-legend'),
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '현장 색',
            style: textTheme.labelSmall!.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xxs,
            children: [
              for (final site in sorted)
                _LegendItem(
                  key: ValueKey('site-legend-${site.id}'),
                  site: site,
                  onTap: onSelectSite == null
                      ? null
                      : () => onSelectSite!(site.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({super.key, required this.site, this.onTap});

  final EmployerSiteMock site;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = SiteColorPalette.at(site.colorIndex);
    final dot = Container(
      width: AppSpacing.sm,
      height: AppSpacing.sm,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppSpacing.hairline),
      ),
    );
    final label = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 132),
      child: Text(
        site.siteName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.labelSmall,
      ),
    );

    return Tooltip(
      message:
          '${site.siteName}\n'
          '${site.startDate.month}/${site.startDate.day}'
          '~${site.endDate.month}/${site.endDate.day}',
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.borderXs,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.hairline,
            vertical: AppSpacing.hairline,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [dot, const SizedBox(width: AppSpacing.xxs), label],
          ),
        ),
      ),
    );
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
    required this.monthStart,
    required this.monthEnd,
    required this.onSelectDate,
    required this.painting,
    this.onPaintDrag,
    this.onPaintErase,
    this.processPaint,
    this.exceptionDays = const {},
  });

  final DateTime weekStart;
  final DateTime focusedMonth;
  final DateTime monthStart;
  final DateTime monthEnd;
  final DateTime selectedDate;
  final List<EmployerSiteMock> sites;
  final double dayNumberHeight;
  final double barHeight;
  final double barGap;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<DateTime>? onPaintDrag;
  final ValueChanged<DateTime>? onPaintErase;
  final ProcessPaintOverlay? processPaint;
  final bool painting;
  final Set<int> exceptionDays;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // 공종 스케줄을 칠하는 동안에는 다른 현장 막대를 숨기고 페인팅만 보여 줍니다.
    if (painting && processPaint != null) {
      return _PaintWeekRow(
        weekStart: weekStart,
        focusedMonth: focusedMonth,
        selectedDate: selectedDate,
        processPaint: processPaint!,
        dayNumberHeight: dayNumberHeight,
        onSelectDate: onSelectDate,
        onPaintDrag: onPaintDrag,
        onPaintErase: onPaintErase,
      );
    }

    // 전월/익월로 이어지는 현장은 이 달에 들어오는 부분만 잘라 그립니다.
    // (달을 넘겨도 사라지지 않고 해당 월 범위만큼 그대로 보입니다)
    DateTime clipStart(DateTime d) =>
        d.isBefore(monthStart) ? monthStart : d;
    DateTime clipEnd(DateTime d) =>
        d.isAfter(monthEnd) ? monthEnd : d;
    final segments = layoutWeekBarSegments(
      weekStart: weekStart,
      runs: [
        for (final site in sites)
          if (!site.endDate.isBefore(monthStart) &&
              !site.startDate.isAfter(monthEnd))
            MonthBarRun(
              id: site.id,
              start: clipStart(site.startDate),
              end: clipEnd(site.endDate),
              color: SiteColorPalette.at(site.colorIndex),
            ),
      ],
    );

    final laneCount = segments.isEmpty
        ? 0
        : segments.map((e) => e.lane).reduce((a, b) => a > b ? a : b) + 1;
    final barsHeight = laneCount == 0
        ? AppSpacing.xs
        : laneCount * (barHeight + barGap) + AppSpacing.xxs;

    // 날짜 숫자 **아래로** 막대가 붙습니다 (막대가 숫자를 가리지 않게).
    return Column(
      children: [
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
                  exceptionMarked: exceptionDays.contains(
                    day.year * 10000 + day.month * 100 + day.day,
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: EmployerMonthCalendar.dayToBarGap),
        SizedBox(
          key: const ValueKey('week-bars'),
          height: barsHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cellW = constraints.maxWidth / 7;
              return Stack(
                children: [
                  for (final seg in segments)
                    Positioned(
                      left: seg.startCol * cellW + AppSpacing.hairline,
                      width:
                          (seg.endCol - seg.startCol + 1) * cellW -
                          AppSpacing.hairline * 2,
                      top: seg.lane * (barHeight + barGap),
                      height: barHeight,
                      child: Container(
                        decoration: BoxDecoration(
                          color: seg.color,
                          borderRadius: BorderRadius.zero,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: EmployerMonthCalendar.weekBottomGap),
      ],
    );
  }
}

/// 팔레트에서 칠하는 동안의 한 주 — 공종별 막대에 색과 **공종명 라벨**을 함께 보여
/// 막대만 보고 어느 공종인지 알 수 있게 합니다 (스펙 2.1.1).
///
/// · 빈 날에서 드래그 시작 → 그 주의 날들을 칠합니다(추가).
/// · 이미 칠한 날에서 드래그 시작 → 그 날들을 지웁니다(해제).
/// · 탭은 [onSelectDate]로 이어져 칠한 날을 다시 탭하면 해제됩니다.
class _PaintWeekRow extends StatefulWidget {
  const _PaintWeekRow({
    required this.weekStart,
    required this.focusedMonth,
    required this.selectedDate,
    required this.processPaint,
    required this.dayNumberHeight,
    required this.onSelectDate,
    this.onPaintDrag,
    this.onPaintErase,
  });

  final DateTime weekStart;
  final DateTime focusedMonth;
  final DateTime selectedDate;
  final ProcessPaintOverlay processPaint;
  final double dayNumberHeight;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<DateTime>? onPaintDrag;
  final ValueChanged<DateTime>? onPaintErase;

  @override
  State<_PaintWeekRow> createState() => _PaintWeekRowState();
}

class _PaintWeekRowState extends State<_PaintWeekRow> {
  /// 막대 높이 — 공종명 라벨이 들어갈 만큼 (평소 현장 막대 4px와 구분됨)
  static const _labelBarHeight = 16.0;
  static const _labelBarGap = AppSpacing.hairline;

  /// 드래그 좌표를 읽을 날짜 칸 영역 — 다시 그려져도 같은 영역을 가리키도록
  /// GlobalKey로 잡습니다(이전 빌드의 context는 다시 그린 뒤 비어 있을 수 있음).
  final _areaKey = GlobalKey();

  /// 드래그 모드 — true면 지우기, false면 칠하기, null이면 드래그 아님
  bool? _dragErase;
  int? _lastDragKey;
  Offset? _downPosition;

  /// 드래그 중 만난 날들 — 손을 뗄 때 한 번에 반영합니다.
  /// (드래그 도중 상태를 바꾸면 달력이 다시 그려지며 제스처가 끊깁니다)
  final List<DateTime> _dragDays = <DateTime>[];

  int _key(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  DateTime? _dayAtGlobal(Offset global) {
    final box = _areaKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final local = box.globalToLocal(global);
    final cellW = box.size.width / 7;
    if (cellW <= 0) return null;
    return widget.weekStart.add(
      Duration(days: (local.dx / cellW).floor().clamp(0, 6)),
    );
  }

  void _onPanDown(DragDownDetails details) {
    _downPosition = details.globalPosition;
  }

  void _trackAt(Offset global, {required bool start}) {
    final active = widget.processPaint.activeProcessName;
    final draft = active == null ? null : widget.processPaint.drafts[active];
    if (draft == null) return;
    final day = _dayAtGlobal(global);
    if (day == null) return;
    final key = _key(day);
    if (start) {
      _dragErase = draft.dayKeys.contains(key);
      _lastDragKey = key;
      _dragDays
        ..clear()
        ..add(day);
      return;
    }
    if (_dragErase == null) return;
    if (key == _lastDragKey) return;
    // 되돌아 지나온 날은 다시 넣지 않습니다(같은 날에 두 번 적용 방지).
    if (_dragDays.any((d) => _key(d) == key)) return;
    _lastDragKey = key;
    _dragDays.add(day);
  }

  void _endDrag({required bool apply}) {
    final erase = _dragErase;
    final days = List<DateTime>.from(_dragDays);
    _dragErase = null;
    _lastDragKey = null;
    _downPosition = null;
    _dragDays.clear();
    if (!apply || erase == null || days.isEmpty) return;
    for (final day in days) {
      if (erase) {
        widget.onPaintErase?.call(day);
      } else {
        widget.onPaintDrag?.call(day);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final processPaint = widget.processPaint;
    final active = processPaint.activeProcessName;
    final activeDraft = active == null ? null : processPaint.drafts[active];

    // 모든 공종의 막대 — 활성 공종을 맨 윗줄(레인 0)에 둡니다.
    final draftNames = processPaint.drafts.keys.toList();
    final orderedNames = <String>[
      if (active != null && processPaint.drafts.containsKey(active)) active,
      ...draftNames.where((n) => n != active),
    ];

    final bars =
        <
          ({
            int startCol,
            int endCol,
            String name,
            int? colorOverride,
            int lane,
          })
        >[];
    final laneEnds = <int>[];
    for (final name in orderedNames) {
      final draft = processPaint.drafts[name]!;
      final cols = <int>[];
      for (var col = 0; col < 7; col++) {
        final day = widget.weekStart.add(Duration(days: col));
        if (draft.dayKeys.contains(_key(day))) cols.add(col);
      }
      if (cols.isEmpty) continue;
      // 이어진 날은 한 막대로 묶고, 겹치는 공종은 아래 레인으로 쌓습니다.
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
        bars.add((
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

    final barsHeight = laneEnds.isEmpty
        ? 0.0
        : laneEnds.length * (_labelBarHeight + _labelBarGap);

    return Column(
      children: [
        SizedBox(
          height: widget.dayNumberHeight + AppSpacing.sm,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return GestureDetector(
                key: _areaKey,
                behavior: HitTestBehavior.opaque,
                onPanDown: _onPanDown,
                onPanStart: (details) {
                  // 손을 댄 날에서 드래그를 시작하고, 제스처가 인식된 자리까지
                  // 지나온 날도 함께 담습니다(팬 슬롭 36px 동안 지나친 칸).
                  final pos = _downPosition ?? details.globalPosition;
                  _trackAt(pos, start: true);
                  if (details.globalPosition != pos) {
                    _trackAt(details.globalPosition, start: false);
                  }
                },
                onPanUpdate: (details) =>
                    _trackAt(details.globalPosition, start: false),
                onPanEnd: (_) => _endDrag(apply: true),
                onPanCancel: () => _endDrag(apply: false),
                child: Stack(
                  children: [
                    Row(
                      children: List.generate(7, (col) {
                        final day = widget.weekStart.add(Duration(days: col));
                        final filled =
                            activeDraft?.dayKeys.contains(_key(day)) ?? false;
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
                            onTap: () => widget.onSelectDate(day),
                            child: Container(
                              margin: const EdgeInsets.all(AppSpacing.hairline),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: filled
                                    ? fillColor?.withValues(alpha: 0.85)
                                    : null,
                                borderRadius: AppRadii.borderXs,
                                border: _sameDay(day, widget.selectedDate)
                                    ? Border.all(color: AppColors.gold)
                                    : null,
                              ),
                              child: Text(
                                '${day.day}',
                                style: textTheme.labelMedium!.copyWith(
                                  color: day.month == widget.focusedMonth.month
                                      ? AppColors.textPrimary
                                      : AppColors.textTertiary.withValues(
                                          alpha: 0.4,
                                        ),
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
        if (barsHeight > 0)
          SizedBox(
            height: barsHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth / 7;
                return Stack(
                  children: [
                    for (final bar in bars)
                      Positioned(
                        left: bar.startCol * width + AppSpacing.hairline,
                        width:
                            (bar.endCol - bar.startCol + 1) * width -
                            AppSpacing.hairline * 2,
                        top: bar.lane * (_labelBarHeight + _labelBarGap),
                        height: _labelBarHeight,
                        child: _PaintBarLabel(
                          key: ValueKey('paint-bar-${bar.name}'),
                          name: bar.name,
                          color: SiteColorPalette.forProcess(
                            bar.name,
                            orderIndex: processPaint.drafts.keys
                                .toList()
                                .indexOf(bar.name),
                            colorOverrideArgb: bar.colorOverride,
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
}

/// 팔레트 막대 — 공종 색 + 공종명 라벨 (막대만 보고 식별).
class _PaintBarLabel extends StatelessWidget {
  const _PaintBarLabel({super.key, required this.name, required this.color});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final foreground = color.computeLuminance() > 0.35
        ? AppColors.textOnGold
        : AppColors.textPrimary;
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.hairline),
      decoration: BoxDecoration(
        color: color,
        borderRadius: AppRadii.borderXs,
      ),
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: textTheme.labelSmall?.copyWith(
          height: 1.1,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
      ),
    );
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;


class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.focusedMonth,
    required this.selectedDate,
    required this.textTheme,
    required this.weekdayIndex,
    required this.onTap,
    this.exceptionMarked = false,
  });

  final DateTime day;
  final DateTime focusedMonth;
  final DateTime selectedDate;
  final TextTheme textTheme;
  final int weekdayIndex;
  final VoidCallback onTap;

  /// 품수를 고친 날 — `*` + 작은 수정 아이콘 (스펙 1.4)
  final bool exceptionMarked;

  @override
  Widget build(BuildContext context) {
    final inMonth = day.month == focusedMonth.month;
    final selected =
        day.year == selectedDate.year &&
        day.month == selectedDate.month &&
        day.day == selectedDate.day;
    final today =
        day.year == DateTime.now().year &&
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
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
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
            if (exceptionMarked)
              Positioned(
                right: 0,
                top: 0,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '*',
                      style: textTheme.labelSmall!.copyWith(
                        height: 1,
                        color: AppColors.warning,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Icon(
                      Icons.edit_note,
                      size: 10,
                      color: AppColors.warning.withValues(alpha: 0.9),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
