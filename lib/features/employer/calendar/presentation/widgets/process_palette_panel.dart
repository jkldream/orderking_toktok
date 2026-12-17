import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';

/// 달력 **아래 영역만** 공종 팔레트 세팅으로 바꿉니다 — 페이지 이동 없음.
///
/// 스펙 2.1.1 흐름:
/// ① [현장 추가](날짜 하루 + 현장명) ② 공종 18개 중 물감 선택
/// ③ 달력 날짜를 터치해 색칠 ④ 아코디언 공종별 [상세 설정]에서 등급별 인원·
/// 예상 일당·자재비 입력 ⑤ 총 공사 금액(인건비+자재비)·공종 진척도
/// ⑥ [완료]로 첫날~마지막 날 공사 기간 확정, [구인공고]로 인원·일당을 넘겨 게시.
class ProcessPalettePanel extends ConsumerStatefulWidget {
  const ProcessPalettePanel({
    super.key,
    required this.session,
    required this.onSelectTrade,
    required this.onDetailChanged,
    required this.onApplyPreset,
    required this.onSavePreset,
    required this.onComplete,
    required this.onCancel,
    required this.onOpenJobPost,
    this.onLongPressTrade,
  });

  final ProcessScheduleSession session;
  final ValueChanged<String> onSelectTrade;
  final void Function({
    required String processName,
    int? senior,
    int? mid,
    int? junior,
    int? seniorWageWon,
    int? midWageWon,
    int? juniorWageWon,
    int? materialCostWon,
  })
  onDetailChanged;
  final ValueChanged<List<String>> onApplyPreset;
  final ValueChanged<String> onSavePreset;
  final VoidCallback onComplete;
  final VoidCallback onCancel;
  final VoidCallback onOpenJobPost;
  final ValueChanged<String>? onLongPressTrade;

  static final _won = NumberFormat('#,###');

  @override
  ConsumerState<ProcessPalettePanel> createState() =>
      _ProcessPalettePanelState();
}

class _ProcessPalettePanelState extends ConsumerState<ProcessPalettePanel> {
  String? _expandedName;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final session = widget.session;
    final painted = session.paintedDrafts;
    final presets = ref.watch(tradePresetsProvider);

    // 상세 설정을 편집 중인 공종이 사라졌으면 접습니다.
    if (_expandedName != null && session.drafts[_expandedName] == null) {
      _expandedName = null;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${session.siteName} · 공종 팔레트',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
              ),
              TextButton(
                onPressed: widget.onCancel,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('취소'),
              ),
            ],
          ),
          Text(
            '공종을 고른 뒤 달력 날짜를 터치·드래그해 칠하세요. '
            '[완료]를 누르면 칠한 첫날~마지막 날이 공사 기간이 됩니다.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),

          // ── 공종 프리셋 (자주 쓰는 구성 저장·불러오기)
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final preset in presets)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: ActionChip(
                      label: Text(preset.name),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => widget.onApplyPreset(preset.trades),
                    ),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.save_outlined, size: 16),
                  label: const Text('프리셋 저장'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      _savePreset(painted.map((d) => d.name).toList()),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // ── 공종 18개 팔레트
          LayoutBuilder(
            builder: (context, constraints) {
              const columns = 4;
              final gap = AppSpacing.xs;
              final chipW =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (var i = 0; i < Mocks.registerTradeOptions.length; i++)
                    _TradeChip(
                      name: Mocks.registerTradeOptions[i],
                      orderIndex: i,
                      width: chipW,
                      active:
                          session.activeProcessName ==
                          Mocks.registerTradeOptions[i],
                      painted:
                          session
                              .drafts[Mocks.registerTradeOptions[i]]
                              ?.dayKeys
                              .isNotEmpty ??
                          false,
                      onTap: () =>
                          widget.onSelectTrade(Mocks.registerTradeOptions[i]),
                      onLongPress: widget.onLongPressTrade == null
                          ? null
                          : () => widget.onLongPressTrade!(
                              Mocks.registerTradeOptions[i],
                            ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),

          // ── 아코디언 공종별 상세 설정
          if (painted.isEmpty)
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.navyElevated,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: AppColors.divider),
              ),
              child: Text(
                '아직 칠한 공종이 없습니다. 위에서 공종을 고르고 달력 날짜를 눌러 주세요.',
                style: textTheme.bodySmall,
              ),
            )
          else ...[
            Text('공종별 상세 설정', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            for (var i = 0; i < painted.length; i++)
              _ProcessAccordion(
                draft: painted[i],
                orderIndex: i,
                expanded: _expandedName == painted[i].name,
                paintedNames: painted.map((d) => d.name).toList(),
                onToggle: () => setState(() {
                  _expandedName = _expandedName == painted[i].name
                      ? null
                      : painted[i].name;
                }),
                onSelectTab: (name) => setState(() => _expandedName = name),
                onDetailChanged: widget.onDetailChanged,
              ),
            const SizedBox(height: AppSpacing.md),
          ],

          // ── 총 공사 금액 시뮬레이션 + 공종 진척도
          _SimulationCard(session: session),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: widget.onOpenJobPost,
                  child: const Text('구인공고'),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: ElevatedButton(
                  onPressed: widget.onComplete,
                  child: const Text('완료'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _savePreset(List<String> trades) async {
    if (trades.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('공종을 먼저 칠해 주세요.')));
      return;
    }
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('공종 프리셋 저장'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: '예) 주거 기본'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('저장'),
          ),
        ],
      ),
    );
    if (name == null || !mounted) return;
    widget.onSavePreset(name);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('프리셋을 저장했습니다: ${trades.length}개 공종')),
    );
  }
}

class _TradeChip extends StatelessWidget {
  const _TradeChip({
    required this.name,
    required this.orderIndex,
    required this.width,
    required this.active,
    required this.painted,
    required this.onTap,
    this.onLongPress,
  });

  final String name;
  final int orderIndex;
  final double width;
  final bool active;
  final bool painted;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = SiteColorPalette.forProcess(name, orderIndex: orderIndex);
    final filled = active || painted;
    return SizedBox(
      width: width,
      height: 36,
      child: Material(
        color: filled ? color : AppColors.chipBackground,
        borderRadius: AppRadii.borderSm,
        child: InkWell(
          borderRadius: AppRadii.borderSm,
          onTap: onTap,
          onLongPress: onLongPress,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: AppRadii.borderSm,
              border: Border.all(
                color: active ? AppColors.gold : AppColors.divider,
                width: active ? 2 : 1,
              ),
            ),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelMedium?.copyWith(
                color: filled ? AppColors.textOnGold : AppColors.textPrimary,
                fontWeight: active || painted ? FontWeight.bold : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProcessAccordion extends StatelessWidget {
  const _ProcessAccordion({
    required this.draft,
    required this.orderIndex,
    required this.expanded,
    required this.paintedNames,
    required this.onToggle,
    required this.onSelectTab,
    required this.onDetailChanged,
  });

  final ProcessPaintDraft draft;
  final int orderIndex;
  final bool expanded;
  final List<String> paintedNames;
  final VoidCallback onToggle;
  final ValueChanged<String> onSelectTab;
  final void Function({
    required String processName,
    int? senior,
    int? mid,
    int? junior,
    int? seniorWageWon,
    int? midWageWon,
    int? juniorWageWon,
    int? materialCostWon,
  })
  onDetailChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = SiteColorPalette.forProcess(
      draft.name,
      orderIndex: orderIndex,
    );
    final days =
        draft.dayKeys
            .map((k) => DateTime(k ~/ 10000, (k % 10000) ~/ 100, k % 100))
            .toList()
          ..sort();
    final range = days.isEmpty
        ? '-'
        : '${days.first.month}/${days.first.day} ~ ${days.last.month}/${days.last.day}';

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: expanded ? color : AppColors.divider),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                children: [
                  Container(
                    width: AppSpacing.sm,
                    height: AppSpacing.sm,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      '${draft.name} · $range · ${draft.days}일',
                      style: textTheme.labelMedium!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    draft.totalHeadcount == 0
                        ? '인원 미정'
                        : '${draft.totalHeadcount}명',
                    style: textTheme.labelSmall!.copyWith(
                      color: draft.totalHeadcount == 0
                          ? AppColors.textTertiary
                          : AppColors.gold,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.sm,
                0,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 공종 목차 탭 — 한 화면 안에서 다른 공종으로 넘겨 편집
                  SizedBox(
                    height: 32,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final name in paintedNames)
                          Padding(
                            padding: const EdgeInsets.only(
                              right: AppSpacing.xxs,
                            ),
                            child: ChoiceChip(
                              label: Text(name),
                              selected: name == draft.name,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) => onSelectTab(name),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _GradeEditRow(
                    label: '기공',
                    headcount: draft.seniorHeadcount,
                    wageManwon: (draft.seniorWageWon / 10000).round(),
                    onHeadcount: (v) =>
                        onDetailChanged(processName: draft.name, senior: v),
                    onWage: (v) => onDetailChanged(
                      processName: draft.name,
                      seniorWageWon: v * 10000,
                    ),
                  ),
                  _GradeEditRow(
                    label: '준공',
                    headcount: draft.midHeadcount,
                    wageManwon: (draft.midWageWon / 10000).round(),
                    onHeadcount: (v) =>
                        onDetailChanged(processName: draft.name, mid: v),
                    onWage: (v) => onDetailChanged(
                      processName: draft.name,
                      midWageWon: v * 10000,
                    ),
                  ),
                  _GradeEditRow(
                    label: '초공',
                    headcount: draft.juniorHeadcount,
                    wageManwon: (draft.juniorWageWon / 10000).round(),
                    onHeadcount: (v) =>
                        onDetailChanged(processName: draft.name, junior: v),
                    onWage: (v) => onDetailChanged(
                      processName: draft.name,
                      juniorWageWon: v * 10000,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: AppSpacing.xxl + AppSpacing.xs,
                        child: Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.sm),
                          child: Text('자재비', style: textTheme.labelMedium),
                        ),
                      ),
                      Expanded(
                        child: _NumberField(
                          key: ValueKey('material-${draft.name}'),
                          suffix: '만원',
                          initial: (draft.materialCostWon / 10000).round(),
                          min: SiteInputLimits.minMaterialCostWon ~/ 10000,
                          max: SiteInputLimits.maxMaterialCostManwon,
                          emptyMeansZero: true,
                          emptyMessage: '자재비를 입력해 주세요.',
                          rangeMessage:
                              '자재비는 0 ~ 10억원(100,000만원)까지 입력할 수 있습니다.',
                          onChanged: (v) => onDetailChanged(
                            processName: draft.name,
                            materialCostWon: v * 10000,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    '인건비 ${ProcessPalettePanel._won.format(draft.laborCostWon)}원'
                    ' · 자재비 ${ProcessPalettePanel._won.format(draft.materialCostWon)}원'
                    ' · 합계 ${ProcessPalettePanel._won.format(draft.totalCostWon)}원',
                    style: textTheme.labelSmall!.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _GradeEditRow extends StatelessWidget {
  const _GradeEditRow({
    required this.label,
    required this.headcount,
    required this.wageManwon,
    required this.onHeadcount,
    required this.onWage,
  });

  final String label;
  final int headcount;
  final int wageManwon;
  final ValueChanged<int> onHeadcount;
  final ValueChanged<int> onWage;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: AppSpacing.xxl + AppSpacing.xs,
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(label, style: textTheme.labelMedium),
            ),
          ),
          IconButton(
            onPressed: headcount > SiteInputLimits.minHeadcount
                ? () => onHeadcount(headcount - 1)
                : null,
            icon: const Icon(Icons.remove_circle_outline, size: 20),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text('$headcount명', style: textTheme.labelMedium),
          ),
          IconButton(
            onPressed: headcount < SiteInputLimits.maxHeadcount
                ? () => onHeadcount(headcount + 1)
                : null,
            icon: const Icon(Icons.add_circle_outline, size: 20),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _NumberField(
              key: ValueKey('wage-$label-$headcount'),
              suffix: '만원',
              initial: wageManwon,
              min: SiteInputLimits.minDailyWageManwon,
              max: SiteInputLimits.maxDailyWageManwon,
              emptyMessage: '$label 일당을 입력해 주세요.',
              rangeMessage: '일당은 1만원 ~ 1,000만원까지 입력할 수 있습니다.',
              onChanged: onWage,
            ),
          ),
        ],
      ),
    );
  }
}

/// 숫자 입력 — 자기 controller를 들고 있다가 **유효한 값**일 때만 알립니다.
///
/// 빈값·0·음수·비정상 숫자는 인라인 오류를 보여 주고 모델 값을 바꾸지 않습니다.
class _NumberField extends StatefulWidget {
  const _NumberField({
    super.key,
    required this.initial,
    required this.suffix,
    required this.onChanged,
    required this.min,
    required this.max,
    required this.emptyMessage,
    required this.rangeMessage,
    this.emptyMeansZero = false,
  });

  final int initial;
  final String suffix;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final String emptyMessage;
  final String rangeMessage;
  final bool emptyMeansZero;

  @override
  State<_NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<_NumberField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial == 0 ? '' : '${widget.initial}',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      if (widget.emptyMeansZero) {
        setState(() => _error = null);
        widget.onChanged(0);
      } else {
        setState(() => _error = widget.emptyMessage);
      }
      return;
    }
    final value = int.tryParse(trimmed);
    if (value == null) {
      setState(() => _error = '숫자만 입력해 주세요.');
      return;
    }
    if (value < widget.min || value > widget.max) {
      setState(() => _error = widget.rangeMessage);
      return;
    }
    setState(() => _error = null);
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      textAlign: TextAlign.end,
      decoration: InputDecoration(
        isDense: true,
        suffixText: widget.suffix,
        errorText: _error,
        errorMaxLines: 2,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xxs,
        ),
      ),
      onChanged: _onChanged,
    );
  }
}

class _SimulationCard extends StatelessWidget {
  const _SimulationCard({required this.session});

  final ProcessScheduleSession session;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final painted = session.paintedDrafts.length;
    final filled = session.paintedDrafts
        .where((d) => d.totalHeadcount > 0)
        .length;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navyElevated,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('총 공사 금액 시뮬레이션', style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: _CostCell(label: '인건비', value: session.laborCostWon),
              ),
              Expanded(
                child: _CostCell(label: '자재비', value: session.materialCostWon),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '총 ${ProcessPalettePanel._won.format(session.totalCostWon)}원',
            style: textTheme.titleMedium!.copyWith(color: AppColors.gold),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: AppRadii.borderXs,
                  child: LinearProgressIndicator(
                    value: session.progressPercent / 100,
                    minHeight: AppSpacing.xs,
                    backgroundColor: AppColors.navyOverlay,
                    color: AppColors.gold,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                '공종 진척도 ${session.progressPercent}%',
                style: textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.hairline),
          Text(
            '공종 $painted개 · 인원 입력 $filled개',
            style: textTheme.labelSmall!.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _CostCell extends StatelessWidget {
  const _CostCell({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.labelSmall!.copyWith(color: AppColors.textSecondary),
        ),
        Text(
          '${ProcessPalettePanel._won.format(value)}원',
          style: textTheme.labelMedium!.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
