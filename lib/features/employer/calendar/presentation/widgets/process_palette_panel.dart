import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';

/// 달력 **아래 영역만** 공종 팔레트 세팅으로 바꿉니다 — 페이지 이동 없음.
///
/// 2026-12-18 팀장 직접 검수 5·6으로 **공종 팔레트 설정만** 남겼습니다.
/// · 여기서는 공종을 고르고 달력에 **색칠(기간)만** 합니다.
/// · [완료]를 누르면 현장·공종 기간이 저장되고 **인력배치 페이지**로 넘어갑니다.
/// · 인원 설정·시뮬레이션·구인공고는 그 인력배치 페이지에서 합니다.
class ProcessPalettePanel extends ConsumerStatefulWidget {
  const ProcessPalettePanel({
    super.key,
    required this.session,
    required this.onSelectTrade,
    required this.onApplyPreset,
    required this.onSavePreset,
    required this.onComplete,
    required this.onCancel,
    this.onLongPressTrade,
  });

  final ProcessScheduleSession session;
  final ValueChanged<String> onSelectTrade;
  final ValueChanged<List<String>> onApplyPreset;
  final ValueChanged<String> onSavePreset;
  final VoidCallback onComplete;
  final VoidCallback onCancel;
  final ValueChanged<String>? onLongPressTrade;

  @override
  ConsumerState<ProcessPalettePanel> createState() =>
      _ProcessPalettePanelState();
}

class _ProcessPalettePanelState extends ConsumerState<ProcessPalettePanel> {
  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final session = widget.session;
    final painted = session.paintedDrafts;
    final presets = ref.watch(tradePresetsProvider);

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
                child: const Text('닫기'),
              ),
            ],
          ),
          Text(
            '공종을 고른 뒤 달력 날짜를 터치·드래그해 기간을 칠하세요. '
            '[완료]를 누르면 공사 기간이 확정되고 인력배치 화면에서 인원·구인공고를 정합니다.',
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

          // ── 칠한 공종 요약 (인원·일당은 인력배치에서)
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
            Text('칠한 공종', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            for (var i = 0; i < painted.length; i++)
              _PaintedProcessRow(draft: painted[i], orderIndex: i),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '인원·일당·시뮬레이션·구인공고는 [완료] 뒤 인력배치 페이지에서 정합니다.',
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],

          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: widget.onCancel,
                  child: const Text('취소'),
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

/// 칠한 공종 한 줄 — 이름·기간·일수만 보여 줍니다 (인원·일당은 인력배치에서).
class _PaintedProcessRow extends StatelessWidget {
  const _PaintedProcessRow({required this.draft, required this.orderIndex});

  final ProcessPaintDraft draft;
  final int orderIndex;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = SiteColorPalette.forProcess(
      draft.name,
      orderIndex: orderIndex,
      colorOverrideArgb: draft.colorOverrideArgb,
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
      margin: const EdgeInsets.only(bottom: AppSpacing.xxs),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderSm,
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Container(
            width: AppSpacing.sm,
            height: AppSpacing.sm,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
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
        ],
      ),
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
                color: filled
                    ? SiteColorPalette.inkFor(color)
                    : AppColors.textPrimary,
                fontWeight: active || painted ? FontWeight.bold : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
