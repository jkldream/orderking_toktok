import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';

/// 팀 정산 — 팀장 확인 → 팀원 확인 2단계.
///
/// 1) 팀장이 '정산 확인'을 누르면  → 팀원 확인 대기
/// 2) 팀원 확인 자리를 누르면      → 확인 완료
class TeamManagementPage extends ConsumerWidget {
  const TeamManagementPage({super.key});

  static String _won(int v) {
    final s = v.abs().toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '${buf.toString()}원';
  }

  static String _poom(double p) =>
      p == p.roundToDouble() ? p.toInt().toString() : p.toString();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(teamSettlementProvider);
    final notifier = ref.read(teamSettlementProvider.notifier);
    final textTheme = Theme.of(context).textTheme;

    final total = team.fold<int>(0, (s, m) => s + m.amount);
    final doneCount =
        team.where((m) => m.stage == PayStage.memberOk).length;
    final doneSum = team
        .where((m) => m.stage == PayStage.memberOk)
        .fold<int>(0, (s, m) => s + m.amount);
    final anyBefore = team.any((m) => m.stage == PayStage.before);
    final allDone = doneCount == team.length;
    final now = DateTime.now();

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.md,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '팀 정산',
                      style: textTheme.headlineSmall!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${now.year}년 ${now.month}월 · ${team.length}명',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              _progressCard(
                context,
                team: team,
                doneCount: doneCount,
                anyBefore: anyBefore,
                allDone: allDone,
                onConfirmAll: notifier.confirmAllLeader,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final m in team) ...[
                _memberCard(
                  context,
                  member: m,
                  onLeaderConfirm: () => notifier.confirmLeader(m.id),
                  onMemberConfirm: () => notifier.confirmMember(m.id),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xxs,
                ),
                child: Text(
                  '팀장이 정산을 확인하면 ‘팀원 확인 대기’가 되고, 팀원이 확인하면 ‘확인 완료’로 끝납니다.',
                  style: textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
        _totalBar(context, total: total, doneCount: doneCount, doneSum: doneSum),
      ],
    );
  }

  Widget _progressCard(
    BuildContext context, {
    required List<TeamMember> team,
    required int doneCount,
    required bool anyBefore,
    required bool allDone,
    required VoidCallback onConfirmAll,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('확인 진행', style: textTheme.bodySmall),
              const Spacer(),
              Text(
                '$doneCount / ${team.length} 확인 완료',
                style: textTheme.labelMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: allDone ? AppColors.success : AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: team.isEmpty ? 0 : doneCount / team.length,
              minHeight: 8,
              backgroundColor: AppColors.chipBackground,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.success),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: anyBefore ? onConfirmAll : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.textOnGold,
                disabledBackgroundColor: AppColors.disabled,
                disabledForegroundColor: AppColors.disabledText,
                shape: RoundedRectangleBorder(borderRadius: AppRadii.borderSm),
              ),
              icon: const Icon(Icons.done_all_rounded, size: 18),
              label: Text(anyBefore ? '전체 정산 확인' : '팀장 확인 완료'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _memberCard(
    BuildContext context, {
    required TeamMember member,
    required VoidCallback onLeaderConfirm,
    required VoidCallback onMemberConfirm,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final (label, color) = switch (member.stage) {
      PayStage.before => ('정산 전', AppColors.textSecondary),
      PayStage.leaderOk => ('팀원 확인 대기', AppColors.info),
      PayStage.memberOk => ('확인 완료', AppColors.success),
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(
          color: member.stage == PayStage.memberOk
              ? AppColors.success.withValues(alpha: 0.55)
              : AppColors.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  member.name.substring(0, 1),
                  style: textTheme.titleSmall!.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${member.name} · ${member.trade}',
                      style: textTheme.titleSmall!.copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${member.days}일 × ${_poom(member.poom)}품 × ${_won(member.dailyWage)}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: AppRadii.borderPill,
                ),
                child: Text(
                  label,
                  style: textTheme.labelSmall!.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Divider(height: 1, color: AppColors.divider),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('합계', style: textTheme.bodySmall),
              const SizedBox(width: AppSpacing.xs),
              Text(
                _won(member.amount),
                style: textTheme.titleMedium!.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _stageButton(
                  label: member.stage == PayStage.before ? '정산 확인' : '팀장 확인됨',
                  enabled: member.stage == PayStage.before,
                  filled: false,
                  onTap: onLeaderConfirm,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _stageButton(
                  label: member.stage == PayStage.memberOk ? '확인 완료' : '팀원 확인',
                  enabled: member.stage == PayStage.leaderOk,
                  filled: true,
                  onTap: onMemberConfirm,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stageButton({
    required String label,
    required bool enabled,
    required bool filled,
    required VoidCallback onTap,
  }) {
    final background = enabled
        ? (filled ? AppColors.gold : Colors.transparent)
        : AppColors.navyElevated;
    final foreground = enabled
        ? (filled ? AppColors.textOnGold : AppColors.textPrimary)
        : AppColors.disabledText;

    return SizedBox(
      height: 46,
      child: TextButton(
        onPressed: enabled ? onTap : null,
        style: TextButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: AppColors.navyElevated,
          disabledForegroundColor: AppColors.disabledText,
          side: BorderSide(
            color: enabled && !filled ? AppColors.gold : Colors.transparent,
          ),
          shape: RoundedRectangleBorder(borderRadius: AppRadii.borderSm),
        ),
        child: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _totalBar(
    BuildContext context, {
    required int total,
    required int doneCount,
    required int doneSum,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('이번 달 총 지급액', style: textTheme.bodySmall),
              const SizedBox(height: 2),
              Text(
                _won(total),
                style: textTheme.headlineSmall!.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('확인 완료 $doneCount건', style: textTheme.bodySmall),
              const SizedBox(height: 2),
              Text(
                _won(doneSum),
                style: textTheme.titleSmall!.copyWith(
                  color: AppColors.success,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
