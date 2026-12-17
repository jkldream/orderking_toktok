import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:table_calendar/table_calendar.dart';

/// 랭킹 등에서 "스케줄 보기" 시 뜨는 미니 월 달력
///
/// · 달력 위에 **`2026년 12월` 연월 헤더**를 직접 그립니다 (구름이 추가 검수 11).
///   table_calendar 기본 헤더는 로케일 설정에 따라 영어로 나오거나 빠질 수 있어
///   우리가 같은 자리에 직접 적고, ‹ › 로 달을 옮깁니다.
/// · 아래 줄에도 지금 보고 있는 달을 한 번 더 적습니다.
class MiniCalendarPopover {
  MiniCalendarPopover._();

  static Future<void> show(
    BuildContext context, {
    required String title,
    required List<ScheduleDayMark> marks,
    DateTime? focusedDay,
  }) {
    final focus = focusedDay ?? DateTime.now();
    final markMap = {
      for (final m in marks)
        DateTime(m.date.year, m.date.month, m.date.day): m.isAvailable,
    };

    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(title, style: Theme.of(context).textTheme.titleMedium),
              ),
              const SizedBox(height: AppSpacing.xs),
              _MiniCalendarBody(
                initialFocus: focus,
                firstDay: DateTime(focus.year, focus.month - 1, 1),
                lastDay: DateTime(focus.year, focus.month + 2, 0),
                markMap: markMap,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 연월 헤더 + 달력 본문 — 달을 옮기면 헤더와 아래 연월 표시가 같이 바뀍니다.
class _MiniCalendarBody extends StatefulWidget {
  const _MiniCalendarBody({
    required this.initialFocus,
    required this.firstDay,
    required this.lastDay,
    required this.markMap,
  });

  final DateTime initialFocus;
  final DateTime firstDay;
  final DateTime lastDay;
  final Map<DateTime, bool> markMap;

  @override
  State<_MiniCalendarBody> createState() => _MiniCalendarBodyState();
}

class _MiniCalendarBodyState extends State<_MiniCalendarBody> {
  late DateTime _focus = widget.initialFocus;

  void _shift(int delta) {
    setState(() {
      final next = DateTime(_focus.year, _focus.month + delta, 1);
      if (next.isBefore(DateTime(widget.firstDay.year, widget.firstDay.month))) {
        return;
      }
      if (next.isAfter(DateTime(widget.lastDay.year, widget.lastDay.month))) {
        return;
      }
      _focus = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final label = '${_focus.year}년 ${_focus.month}월';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: '이전 달',
              onPressed: () => _shift(-1),
              icon: Icon(Icons.chevron_left, color: AppColors.textSecondary),
            ),
            Expanded(
              child: Text(
                label,
                key: const ValueKey('mini-calendar-month'),
                textAlign: TextAlign.center,
                style: textTheme.titleSmall,
              ),
            ),
            IconButton(
              tooltip: '다음 달',
              onPressed: () => _shift(1),
              icon: Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ),
          ],
        ),
        TableCalendar(
          firstDay: widget.firstDay,
          lastDay: widget.lastDay,
          focusedDay: _focus,
          headerVisible: false,
          onPageChanged: (focused) => setState(() => _focus = focused),
          calendarStyle: CalendarStyle(
            outsideDaysVisible: false,
            defaultTextStyle: textTheme.bodyMedium!.copyWith(
              color: AppColors.textPrimary,
            ),
            weekendTextStyle: textTheme.bodyMedium!.copyWith(
              color: AppColors.textSecondary,
            ),
            todayDecoration: BoxDecoration(
              color: AppColors.goldSoft,
              shape: BoxShape.circle,
            ),
            todayTextStyle: textTheme.labelMedium!.copyWith(
              color: AppColors.gold,
              fontWeight: FontWeight.bold,
            ),
          ),
          calendarBuilders: CalendarBuilders(
            markerBuilder: (context, day, events) {
              final key = DateTime(day.year, day.month, day.day);
              final available = widget.markMap[key];
              if (available == null) return null;
              return Positioned(
                bottom: 1,
                child: Container(
                  width: AppSpacing.xxs + 2,
                  height: AppSpacing.xxs + 2,
                  decoration: BoxDecoration(
                    color: available ? AppColors.success : AppColors.error,
                    shape: BoxShape.circle,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            _LegendDot(color: AppColors.success, label: '가용'),
            const SizedBox(width: AppSpacing.md),
            _LegendDot(color: AppColors.error, label: '배정됨'),
            const Spacer(),
            Text(label, style: textTheme.bodySmall),
          ],
        ),
      ],
    );
  }
}

class _LegendDot extends ConsumerWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.xxs),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

/// 스케줄 보기 버튼 (가용 시 초록 점)
class ScheduleLookButton extends ConsumerWidget {
  const ScheduleLookButton({
    super.key,
    required this.hasAvailability,
    required this.onPressed,
  });

  final bool hasAvailability;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.calendar_month_outlined, size: AppSpacing.iconMd),
          if (hasAvailability)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                width: AppSpacing.statusDot,
                height: AppSpacing.statusDot,
                decoration: BoxDecoration(
                  color: AppColors.success,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
      label: const Text('스케줄'),
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.chipPadH),
        shape: RoundedRectangleBorder(borderRadius: AppRadii.borderSm),
      ),
    );
  }
}
