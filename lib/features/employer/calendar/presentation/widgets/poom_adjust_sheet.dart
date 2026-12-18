import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';

/// 날짜별 품수 조정 시트를 엽니다 — 인력배치의 기술자 줄과
/// **투입 체킹 표의 칸**이 같은 시트를 씁니다 (스펙 1.4).
///
/// [day]를 주면 그 날짜를 골라 놓은 채로 열립니다. 체킹 표에서 `12/18 · 기공` 칸을
/// 누르면 그 날짜 품수 조정으로 바로 이어집니다 (2026-12-18 검수 3).
Future<void> showPoomAdjustSheet(
  BuildContext context,
  ContractMock contract, {
  DateTime? day,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => PoomAdjustSheet(contract: contract, initialDay: day),
  );
}

/// 날짜별 품수 조정 — 칩 7개 + 사유 5종 + 일괄 적용 (스펙 1.4)
class PoomAdjustSheet extends ConsumerStatefulWidget {
  const PoomAdjustSheet({super.key, required this.contract, this.initialDay});

  final ContractMock contract;

  /// 열자마자 골라 둘 날짜 (체킹 표에서 칸을 눌렀을 때)
  final DateTime? initialDay;

  @override
  ConsumerState<PoomAdjustSheet> createState() => _PoomAdjustSheetState();
}

class _PoomAdjustSheetState extends ConsumerState<PoomAdjustSheet> {
  late DateTime _selectedDay = _initialDay();

  /// [저장]을 누르기 전까지의 편집값 — 날짜 key → 품수.
  ///
  /// 칩을 누르는 동안에는 이 초안만 바뀌고 장부(poomLedgerProvider)는 그대로입니다.
  /// [저장]에서만 장부에 반영하고, [취소]하면 아무것도 바뀌지 않습니다.
  final Map<int, double> _pending = {};
  bool _allDays = false;
  PoomReason _reason = PoomReason.other;

  DateTime _initialDay() {
    final days = _days;
    final wanted = widget.initialDay;
    if (wanted == null || days.isEmpty) return days.isEmpty ? widget.contract.startDate : days.first;
    final d = DateTime(wanted.year, wanted.month, wanted.day);
    for (final day in days) {
      if (day.year == d.year && day.month == d.month && day.day == d.day) {
        return day;
      }
    }
    return days.first;
  }

  List<DateTime> get _days {
    final days = <DateTime>[];
    final c = widget.contract;
    final start = DateTime(
      c.startDate.year,
      c.startDate.month,
      c.startDate.day,
    );
    final end = DateTime(c.endDate.year, c.endDate.month, c.endDate.day);
    for (var d = start; !d.isAfter(end); d = d.add(const Duration(days: 1))) {
      days.add(d);
    }
    return days;
  }

  /// 저장된 장부 값 위에 저장 전 초안을 얹은 값.
  double _valueFor(PoomLedgerNotifier ledger, DateTime day) =>
      _pending[poomDayKey(day)] ?? ledger.poomFor(widget.contract, day);

  double _previewTotalPoom(PoomLedgerNotifier ledger) =>
      _days.fold<double>(0, (sum, d) => sum + _valueFor(ledger, d));

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // 상태를 watch해야 장부가 바뀐 뒤 선택 표시와 미리보기가 다시 그려진다.
    ref.watch(poomLedgerProvider);
    final ledger = ref.read(poomLedgerProvider.notifier);
    final current = _allDays
        ? _commonAllDaysPoom(ledger)
        : _valueFor(ledger, _selectedDay);
    final previewPoom = _previewTotalPoom(ledger);
    final previewWage = (previewPoom * widget.contract.dailyWage).round();

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          MediaQuery.of(context).viewInsets.bottom + AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '품수 조정 · ${widget.contract.workerName}',
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '기술자는 조회만 하고, 업체·팀장만 고칩니다. '
              '0.5품 단위 · 야간 연장 포함 최대 3.0품.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                ChoiceChip(
                  label: const Text('날짜 선택'),
                  selected: !_allDays,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _allDays = false),
                ),
                const SizedBox(width: AppSpacing.xs),
                ChoiceChip(
                  label: const Text('전 기간 일괄'),
                  selected: _allDays,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _allDays = true),
                ),
              ],
            ),
            if (!_allDays) ...[
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _days.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.xxs),
                  itemBuilder: (context, index) {
                    final day = _days[index];
                    final key = poomDayKey(day);
                    final changed =
                        ledger.changedDaysOf(widget.contract.id).contains(key) ||
                        _pending.containsKey(key);
                    final selected = day == _selectedDay;
                    return ChoiceChip(
                      key: Key(
                        'poom-day-${day.month}/${day.day}',
                      ),
                      label: Text(
                        '${day.month}/${day.day}'
                        '${changed ? ' *' : ''}',
                      ),
                      selected: selected,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _selectedDay = day),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Text(
              _allDays
                  ? (current == null
                        ? '전 기간에 적용할 품수를 고르세요'
                        : '전 기간 품수: ${current.toStringAsFixed(1)}품')
                  : '${_selectedDay.month}/${_selectedDay.day} 품수: '
                        '${current!.toStringAsFixed(1)}품',
              style: textTheme.labelMedium,
            ),
            const SizedBox(height: AppSpacing.hairline),
            Text(
              '합계 ${previewPoom.toStringAsFixed(1)}품'
              ' · '
              '${MoneyFormat.won(previewWage)}'
              '${_pending.isEmpty ? '' : ' · 저장 전'}',
              style: textTheme.labelSmall!.copyWith(
                color: _pending.isEmpty
                    ? AppColors.textSecondary
                    : AppColors.gold,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Wrap(
              spacing: AppSpacing.xxs,
              runSpacing: AppSpacing.xxs,
              children: [
                for (final value in kPoomChips)
                  ChoiceChip(
                    label: Text(value.toStringAsFixed(value % 1 == 0 ? 0 : 1)),
                    selected: current == value,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => _pick(value),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('사유', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xxs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              children: [
                for (final reason in PoomReason.values)
                  ChoiceChip(
                    label: Text(reason.label),
                    selected: _reason == reason,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _reason = reason),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '우천 0품은 휴무로 정산에서 빠지고, 공종 마감일은 밀리지 않습니다.',
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            if (_pending.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '저장을 누르면 ${_pending.length}일의 품수가 반영됩니다.',
                style: textTheme.labelSmall!.copyWith(color: AppColors.gold),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('poom-sheet-cancel'),
                    onPressed: _cancel,
                    child: const Text('취소'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: ElevatedButton(
                    key: const Key('poom-sheet-save'),
                    onPressed: _save,
                    child: const Text('저장'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 전 기간 품수가 모두 같으면 그 값, 다르면 null(혼합).
  double? _commonAllDaysPoom(PoomLedgerNotifier ledger) {
    final days = _days;
    if (days.isEmpty) return null;
    final first = _valueFor(ledger, days.first);
    for (final day in days.skip(1)) {
      if (_valueFor(ledger, day) != first) return null;
    }
    return first;
  }

  /// 칩 선택 — 장부가 아니라 초안만 바꿉니다(저장 전 미리보기).
  void _pick(double value) {
    final ledger = ref.read(poomLedgerProvider.notifier);
    setState(() {
      if (_allDays) {
        for (final day in _days) {
          final key = poomDayKey(day);
          if (ledger.poomFor(widget.contract, day) == value) {
            _pending.remove(key);
          } else {
            _pending[key] = value;
          }
        }
      } else {
        final key = poomDayKey(_selectedDay);
        if (ledger.poomFor(widget.contract, _selectedDay) == value) {
          _pending.remove(key);
        } else {
          _pending[key] = value;
        }
      }
    });
  }

  /// [취소] — 초안을 버리고 닫습니다. 장부는 바뀌지 않습니다.
  void _cancel() {
    Navigator.of(context).pop();
  }

  /// [저장] — 초안을 장부(exception_log)에 반영하고 닫습니다.
  void _save() {
    final messenger = ScaffoldMessenger.of(context);
    final ledger = ref.read(poomLedgerProvider.notifier);
    if (_pending.isEmpty) {
      Navigator.of(context).pop();
      messenger.showSnackBar(const SnackBar(content: Text('바뀐 품수가 없습니다.')));
      return;
    }
    final entries = _pending.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    var applied = 0;
    for (final entry in entries) {
      final ok = ledger.setDay(
        contract: widget.contract,
        day: poomDayFromKey(entry.key),
        value: entry.value,
        reason: _reason,
      );
      if (ok) applied++;
    }
    final latest = ref.read(poomLedgerProvider).logs;
    Navigator.of(context).pop();
    if (applied == 0) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('정산이 최종 확정되어 잠겼습니다. 품수는 더 고칠 수 없습니다.'),
        ),
      );
      return;
    }
    if (latest.isEmpty) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '${latest.first.workerName} · '
          '${latest.first.day.month}/${latest.first.day.day} · '
          '${latest.first.reason.label} · '
          '${latest.first.before.toStringAsFixed(1)}→'
          '${latest.first.after.toStringAsFixed(1)}품 · 상대에게 통보했습니다',
        ),
      ),
    );
  }
}
