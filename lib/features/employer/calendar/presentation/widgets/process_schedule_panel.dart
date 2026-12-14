import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/job_register_mocks.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';

/// 공정 스케줄 전체화면용 — 공간 필터 · 공정 버튼 · 폼 저장 · 확정
class ProcessSchedulePanel extends StatelessWidget {
  const ProcessSchedulePanel({
    super.key,
    required this.session,
    required this.spaceFilter,
    required this.onSpaceFilterChanged,
    required this.onSelectProcess,
    required this.onLongPressProcess,
    required this.onSaveForm,
    required this.onConfirm,
    this.onDismissActive,
  });

  final ProcessScheduleSession session;
  final String spaceFilter;
  final ValueChanged<String> onSpaceFilterChanged;
  final ValueChanged<String> onSelectProcess;
  final ValueChanged<String> onLongPressProcess;
  final VoidCallback onSaveForm;
  final VoidCallback onConfirm;

  /// 공정 버튼이 아닌 곳을 누르면 활성 공정 선택 해제(칠한 일정 확정 표시)
  final VoidCallback? onDismissActive;

  static const _chipColumns = 4;
  static const _controlHeight = AppSpacing.xl;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final names = processNamesForSpaceFilter(spaceFilter);

    return GestureDetector(
      onTap: onDismissActive,
      behavior: HitTestBehavior.deferToChild,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              onTap: onDismissActive,
              behavior: HitTestBehavior.opaque,
              child: Text(
                '공정을 고른 뒤 달력 날짜를 터치·드래그해 칠하세요. 길게 누르면 색을 바꿀 수 있습니다.',
                style: textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: _controlHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: AppRadii.borderSm,
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: spaceFilter,
                            isExpanded: true,
                            isDense: true,
                            style: textTheme.labelMedium,
                            items: mockProcessSpaceFilterLabels
                                .map(
                                  (label) => DropdownMenuItem(
                                    value: label,
                                    child: Text(label),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              onDismissActive?.call();
                              if (v != null) onSpaceFilterChanged(v);
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: const Size(0, _controlHeight),
                      maximumSize: const Size(double.infinity, _controlHeight),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      side: BorderSide(color: AppColors.divider),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadii.borderSm,
                      ),
                    ),
                    onPressed: () {
                      onDismissActive?.call();
                      onSaveForm();
                    },
                    child: const Text('공정 폼 저장'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            LayoutBuilder(
              builder: (context, constraints) {
                final gap = AppSpacing.xs;
                final chipW =
                    (constraints.maxWidth - gap * (_chipColumns - 1)) /
                        _chipColumns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: names.asMap().entries.map((entry) {
                    final name = entry.value;
                    final orderIndex = entry.key;
                    final draft = session.drafts[name];
                    final active = session.activeProcessName == name;
                    final hasDays =
                        draft != null && draft.dayKeys.isNotEmpty;
                    final processColor = SiteColorPalette.forProcess(
                      name,
                      orderIndex: orderIndex,
                      colorOverrideArgb: draft?.colorOverrideArgb,
                    );
                    // 미추가: 중립 / 스케줄에 추가됨·활성: 고유색, 글자는 검정 통일
                    final filled = hasDays || active;
                    final bg = filled
                        ? processColor
                        : AppColors.chipBackground;
                    final fg = filled
                        ? AppColors.textOnGold
                        : AppColors.textPrimary;

                    return SizedBox(
                      width: chipW,
                      height: _controlHeight,
                      child: Material(
                        color: bg,
                        borderRadius: AppRadii.borderSm,
                        child: InkWell(
                          borderRadius: AppRadii.borderSm,
                          onTap: () => onSelectProcess(name),
                          onLongPress: () => onLongPressProcess(name),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: AppRadii.borderSm,
                              border: Border.all(
                                color: active
                                    ? AppColors.gold
                                    : AppColors.divider,
                                width: active ? 2.5 : 1,
                              ),
                            ),
                            child: Text(
                              name,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelMedium?.copyWith(
                                color: fg,
                                fontWeight:
                                    active || hasDays ? FontWeight.bold : null,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: AppSpacing.md),
            ElevatedButton(
              onPressed: () {
                onDismissActive?.call();
                onConfirm();
              },
              child: const Text('공정 스케줄 확정'),
            ),
          ],
        ),
      ),
    );
  }
}
