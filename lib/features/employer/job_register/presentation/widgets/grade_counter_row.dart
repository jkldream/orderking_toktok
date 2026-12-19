import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';

/// 등급별 일당 조절 행 — 모집 등급으로 열어 둔 등급마다 한 줄
/// (2026-12-19 팀장 지시: 인원은 등급별이 아니라 총 모집 인원 하나로 정합니다).
///
/// 골드 테두리, 마우스 호버 시에도 테두리 강조.
class GradeCounterRow extends StatefulWidget {
  const GradeCounterRow({
    super.key,
    required this.label,
    required this.wageManwon,
    required this.onWageChanged,
    this.highlight = false,
  });

  final String label;
  final int wageManwon;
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
    final active = widget.highlight;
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
        child: Row(
          children: [
            Expanded(
              child: Text(
                widget.label,
                style: textTheme.titleSmall?.copyWith(
                  color: active ? AppColors.gold : null,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            _Counter(
              keyPrefix: 'grade-wage-${widget.label}',
              label: '일당(만원)',
              value: widget.wageManwon,
              min: 0,
              max: 100,
              onChanged: widget.onWageChanged,
            ),
          ],
        ),
      ),
    );
  }
}

/// **총 모집 인원 N명** 조절 행 — 모집 등급을 몇 개 열든 총 인원 하나로 뽑습니다.
class TotalHeadcountRow extends StatefulWidget {
  const TotalHeadcountRow({
    super.key,
    required this.headcount,
    required this.onChanged,
  });

  final int headcount;
  final ValueChanged<int> onChanged;

  @override
  State<TotalHeadcountRow> createState() => _TotalHeadcountRowState();
}

class _TotalHeadcountRowState extends State<TotalHeadcountRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final active = widget.headcount > 0;
    final borderColor = active
        ? AppColors.gold
        : (_hovered ? AppColors.goldMuted : AppColors.divider);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: active ? AppColors.goldSoft : Colors.transparent,
          borderRadius: AppRadii.borderSm,
          border: Border.all(color: borderColor, width: 1.5),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '총 모집 인원',
                style: textTheme.titleSmall?.copyWith(
                  color: active ? AppColors.gold : null,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            _Counter(
              keyPrefix: 'job-total-headcount',
              label: '인원',
              value: widget.headcount,
              min: 0,
              max: 99,
              onChanged: widget.onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({
    required this.keyPrefix,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String keyPrefix;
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
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: Key('$keyPrefix-minus'),
              visualDensity: VisualDensity.compact,
              onPressed: value > min ? () => onChanged(value - 1) : null,
              icon: const Icon(Icons.remove),
            ),
            Text('$value', key: Key('$keyPrefix-value'), style: textTheme.titleSmall),
            IconButton(
              key: Key('$keyPrefix-plus'),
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
