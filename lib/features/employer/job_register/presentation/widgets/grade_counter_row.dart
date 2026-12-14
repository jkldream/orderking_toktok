import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';

/// - N + 인원·일당 조절 행
/// 인원 > 0 이면 골드 테두리, 마우스 호버 시에도 테두리 강조.
class GradeCounterRow extends StatefulWidget {
  const GradeCounterRow({
    super.key,
    required this.label,
    required this.headcount,
    required this.wageManwon,
    required this.onHeadcountChanged,
    required this.onWageChanged,
    this.highlight = false,
  });

  final String label;
  final int headcount;
  final int wageManwon;
  final ValueChanged<int> onHeadcountChanged;
  final ValueChanged<int> onWageChanged;
  final bool highlight;

  @override
  State<GradeCounterRow> createState() => _GradeCounterRowState();
}

class _GradeCounterRowState extends State<GradeCounterRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final active = widget.highlight || widget.headcount > 0;
    final borderColor = active
        ? AppColors.gold
        : (_hovered ? AppColors.goldMuted : AppColors.divider);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: active ? AppColors.goldSoft : Colors.transparent,
          borderRadius: AppRadii.borderSm,
          // 두께 고정 — 호버 시 글자 위치 흔들림 방지
          border: Border.all(color: borderColor, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.label,
              style: textTheme.titleSmall?.copyWith(
                color: active ? AppColors.gold : null,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: _Counter(
                    label: '인원',
                    value: widget.headcount,
                    min: 0,
                    max: 99,
                    onChanged: widget.onHeadcountChanged,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _Counter(
                    label: '일당(만원)',
                    value: widget.wageManwon,
                    min: 0,
                    max: 100,
                    onChanged: widget.onWageChanged,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: textTheme.labelSmall),
        const SizedBox(height: AppSpacing.xxs),
        Row(
          children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: value > min ? () => onChanged(value - 1) : null,
              icon: const Icon(Icons.remove),
            ),
            Text('$value', style: textTheme.titleSmall),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: value < max ? () => onChanged(value + 1) : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
      ],
    );
  }
}
