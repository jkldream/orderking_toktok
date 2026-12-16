import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:table_calendar/table_calendar.dart';

/// 랭킹 등에서 "스케줄 보기" 시 뜨는 미니 월 달력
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
      builder: (context) {
        final textTheme = Theme.of(context).textTheme;
        return SafeArea(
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
                  child: Text(title, style: textTheme.titleMedium),
                ),
                const SizedBox(height: AppSpacing.xs),
                TableCalendar(
                  firstDay: DateTime(focus.year, focus.month - 1, 1),
                  lastDay: DateTime(focus.year, focus.month + 2, 0),
                  focusedDay: focus,
                  headerStyle: HeaderStyle(
                    formatButtonVisible: false,
                    titleCentered: true,
                    titleTextStyle: textTheme.titleSmall!,
                    leftChevronIcon: Icon(
                      Icons.chevron_left,
                      color: AppColors.textSecondary,
                    ),
                    rightChevronIcon: Icon(
                      Icons.chevron_right,
                      color: AppColors.textSecondary,
                    ),
                  ),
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
                      final available = markMap[key];
                      if (available == null) return null;
                      return Positioned(
                        bottom: 1,
                        child: Container(
                          width: AppSpacing.xxs + 2,
                          height: AppSpacing.xxs + 2,
                          decoration: BoxDecoration(
                            color: available
                                ? AppColors.success
                                : AppColors.error,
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
                    Text(
                      DateFormat('yyyy년 M월').format(focus),
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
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
