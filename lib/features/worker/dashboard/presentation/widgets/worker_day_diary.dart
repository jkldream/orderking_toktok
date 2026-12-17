import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 기술자 '내 스케줄' — 고른 날의 **현장 일지 한 줄** (스펙 2.1.1 `project_work_logs`, v1은 텍스트만).
///
/// 업체 현장 상세의 현장 일지와 **같은 저장소**를 씁니다. 기술자가 여기 적으면
/// 업체 현장 일지에도 그 날 메모로 보이고, 그 반대도 같습니다 — 한 날 한 현장에
/// 메모 하나만 남습니다(같은 날 다시 적으면 덮어쓰기).
class WorkerDayDiary extends ConsumerStatefulWidget {
  const WorkerDayDiary({super.key, required this.date, required this.shifts});

  final DateTime date;

  /// 그날 출역 — 현장이 둘이면 어느 현장에 적을지 고릅니다.
  final List<WorkerShiftMock> shifts;

  @override
  ConsumerState<WorkerDayDiary> createState() => _WorkerDayDiaryState();
}

class _WorkerDayDiaryState extends ConsumerState<WorkerDayDiary> {
  final _controller = TextEditingController();
  String _siteId = '';

  @override
  void initState() {
    super.initState();
    _siteId = widget.shifts.isEmpty ? '' : widget.shifts.first.siteId;
    _loadSaved();
  }

  @override
  void didUpdateWidget(covariant WorkerDayDiary oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ids = widget.shifts.map((s) => s.siteId).toSet();
    if (!ids.contains(_siteId)) {
      _siteId = widget.shifts.isEmpty ? '' : widget.shifts.first.siteId;
    }
    if (!_sameDay(oldWidget.date, widget.date) || oldWidget.shifts != widget.shifts) {
      _loadSaved();
    }
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _loadSaved() {
    if (_siteId.isEmpty) {
      _controller.text = '';
      return;
    }
    final log = ref.read(workLogsProvider.notifier).on(_siteId, widget.date);
    _controller.text = log?.memo ?? '';
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (_siteId.isEmpty) return;
    final text = _controller.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('한 줄만 적어 주세요.')),
      );
      return;
    }
    ref
        .read(workLogsProvider.notifier)
        .add(siteId: _siteId, date: widget.date, memo: text);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('현장 일지에 남겼습니다 · 업체 현장 일지에도 함께 보입니다')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final logs = ref.watch(workLogsProvider);
    final siteIds = widget.shifts.map((s) => s.siteId).toSet();
    final saved = logs
        .where(
          (l) =>
              siteIds.contains(l.siteId) &&
              l.date.year == widget.date.year &&
              l.date.month == widget.date.month &&
              l.date.day == widget.date.day,
        )
        .toList();

    if (widget.shifts.isEmpty) {
      return Text(
        '현장 일지는 출역한 날에만 적을 수 있습니다.',
        style: textTheme.labelSmall!.copyWith(color: AppColors.textTertiary),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('현장 일지', style: textTheme.titleSmall),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                '한 줄 메모 · 업체 현장 일지와 같은 기록',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall!.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ),
          ],
        ),
        if (widget.shifts.map((s) => s.siteId).toSet().length > 1) ...[
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              for (final shift in widget.shifts)
                ChoiceChip(
                  label: Text(shift.siteName),
                  selected: _siteId == shift.siteId,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) {
                    setState(() => _siteId = shift.siteId);
                    _loadSaved();
                  },
                ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.xs),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                maxLength: 40,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
                decoration: const InputDecoration(
                  hintText: '예: 자재 입고 늦어 오후에 시작',
                  isDense: true,
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            OutlinedButton(
              onPressed: _save,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, AppSpacing.xl + AppSpacing.xxs),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                foregroundColor: AppColors.gold,
                side: BorderSide(color: AppColors.gold),
              ),
              child: const Text('남기기'),
            ),
          ],
        ),
        if (saved.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xxs),
          for (final log in saved)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.hairline),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.xxs,
                ),
                decoration: BoxDecoration(
                  color: AppColors.navyElevated,
                  borderRadius: AppRadii.borderXs,
                ),
                child: Text(
                  '${widget.shifts.firstWhere((s) => s.siteId == log.siteId, orElse: () => widget.shifts.first).siteName}'
                  ' · ${log.memo}',
                  style: textTheme.labelSmall,
                ),
              ),
            ),
        ],
      ],
    );
  }
}
