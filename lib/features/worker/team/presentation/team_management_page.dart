import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/constants/app_font_sizes.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';

/// 팀 정산 — 팀장 확인 → 팀원 확인 2단계.
///
/// 1) 팀장이 '정산 확인'을 누르면  → 팀원 확인 대기
/// 2) 팀원 확인 자리를 누르면      → 확인 완료
///
/// 팀 소속은 정산 상태와 별개입니다(2026-12-15 확정):
/// 팀장이 초대장을 보내고 상대가 오케이해야 팀원이 됩니다.
/// 팀원은 언제든 스스로 나갈 수 있고, 팀장은 언제든 내보낼 수 있습니다.
/// **수락해서 팀원이 된 사람만** 정산 합계에 들어갑니다.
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

    // 정산은 수락해서 팀원이 된 사람만 — 초대 대기·나감·내보냄은 빠집니다.
    final members = team.where((m) => m.membership.isMember).toList();
    final invitedCount =
        team.where((m) => m.membership == TeamMembership.invited).length;
    final total = members.fold<int>(0, (s, m) => s + m.amount);
    final doneCount =
        members.where((m) => m.stage == PayStage.memberOk).length;
    final doneSum = members
        .where((m) => m.stage == PayStage.memberOk)
        .fold<int>(0, (s, m) => s + m.amount);
    final anyBefore = members.any((m) => m.stage == PayStage.before);
    final allDone = members.isNotEmpty && doneCount == members.length;
    // 팀원도 초대 대기도 없을 때 — 빈 상태 안내를 보여 줍니다.
    final isEmptyTeam = members.isEmpty && invitedCount == 0;
    final now = DateTime.now();

    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const Key('team-scroll'),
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
                    Flexible(
                      child: Text(
                        '${now.month}월 · 팀원 ${members.length}명'
                        '${invitedCount > 0 ? ' · 초대 $invitedCount' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              if (isEmptyTeam)
                SizedBox(
                  height: AppSpacing.xxl * 3,
                  child: const OkEmptyState(
                    message: '아직 팀원이 없습니다.',
                    hint: '팀 만들기 자리는 준비 중입니다.\n'
                        '지금은 아래 [팀원 초대]로 함께 일하는 사람을 부르면, '
                        '수락한 사람부터 이번 달 정산에 들어갑니다.',
                    icon: Icons.groups_outlined,
                  ),
                )
              else ...[
                _progressCard(
                  context,
                  memberCount: members.length,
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
                    onRemove: () => _confirmRemove(context, notifier, m),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
              // 팀원 초대 — 목록 맨 끝. 초대장을 보내면 상대는 '초대 대기'가 되고,
              // 보낸 사실이 내 알림에 남습니다.
              SizedBox(
                height: AppSpacing.xxl,
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _openInviteSheet(context, notifier, team),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.gold,
                    side: BorderSide(color: AppColors.gold),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadii.borderSm,
                    ),
                  ),
                  icon: const Icon(
                    Icons.person_add_alt_1_rounded,
                    size: AppSpacing.iconMd,
                  ),
                  label: const Text(
                    '팀원 초대',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xxs,
                ),
                child: Text(
                  '팀장이 정산을 확인하면 ‘팀원 확인 대기’가 되고, 팀원이 확인하면 ‘확인 완료’로 끝납니다.\n'
                  '팀원은 언제든 스스로 팀을 나갈 수 있고(팀원 화면의 ‘팀 나가기’), 팀장은 이 화면에서 내보낼 수 있습니다.',
                  style: textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
        if (!isEmptyTeam)
          _totalBar(
            context,
            total: total,
            doneCount: doneCount,
            doneSum: doneSum,
          ),
      ],
    );
  }

  /// 팀원 초대 — 아직 팀에 없는 사람 중에서 고릅니다.
  ///
  /// 상대가 수락하는 것은 흉내내지 않습니다. 여기서는 초대장을 보낸 사실과
  /// '초대 대기' 상태까지만 남깁니다. (수락은 상대 계정에서 일어나는 일)
  Future<void> _openInviteSheet(
    BuildContext context,
    TeamSettlementNotifier notifier,
    List<TeamMember> team,
  ) async {
    final candidates = Mocks.teamInviteCandidates
        .where(
          (c) => !team.any(
            (m) =>
                m.name == c.name &&
                (m.membership == TeamMembership.member ||
                    m.membership == TeamMembership.invited),
          ),
        )
        .toList();

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.xxs,
                ),
                child: Text(
                  '팀원 초대',
                  style: textTheme.titleMedium!.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: Text(
                  '초대장을 보내면 상대는 ‘초대 대기’가 됩니다. 상대가 수락하면 팀원이 되고, 그때부터 정산에 들어갑니다.',
                  style: textTheme.bodySmall,
                ),
              ),
              if (candidates.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    '초대할 수 있는 사람이 없습니다. 인맥에 있는 사람은 모두 팀에 있습니다.',
                    style: textTheme.bodySmall,
                  ),
                )
              else
                for (final candidate in candidates)
                  ListTile(
                    title: Text(candidate.name),
                    subtitle: Text(
                      '${candidate.trade} · ${candidate.techTier} · '
                      '일당 ${_won(candidate.dailyWage)}',
                    ),
                    trailing: TextButton(
                      onPressed: () {
                        final sent = notifier.invite(candidate);
                        Navigator.of(sheetContext).pop();
                        if (!sent || !context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              '${candidate.name} 님에게 팀 초대를 보냈습니다',
                            ),
                          ),
                        );
                      },
                      child: const Text('초대'),
                    ),
                  ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        );
      },
    );
  }

  /// 팀장이 팀원을 내보낼 때 — 한 번 확인하고 진행합니다.
  Future<void> _confirmRemove(
    BuildContext context,
    TeamSettlementNotifier notifier,
    TeamMember member,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('팀에서 내보낼까요?'),
        content: Text(
          '${member.name} 님은 이번 달 정산에서 빠집니다.\n'
          '내보낸 뒤에도 다시 초대할 수 있습니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('내보내기'),
          ),
        ],
      ),
    );
    if (ok == true) notifier.removeMember(member.id);
  }

  Widget _progressCard(
    BuildContext context, {
    required int memberCount,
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
                '$doneCount / $memberCount 확인 완료',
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
              value: memberCount == 0 ? 0 : doneCount / memberCount,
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
    required VoidCallback onRemove,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final isMember = member.membership.isMember;
    final (label, color) = switch (member.stage) {
      PayStage.before => ('정산 전', AppColors.textSecondary),
      PayStage.leaderOk => ('팀원 확인 대기', AppColors.info),
      PayStage.memberOk => ('확인 완료', AppColors.success),
    };
    // 소속 상태는 정산 상태와 별개 배지로 보여 줍니다.
    final (membershipLabel, membershipColor) = switch (member.membership) {
      TeamMembership.member => ('팀원', AppColors.textSecondary),
      TeamMembership.invited => ('초대 대기', AppColors.warning),
      TeamMembership.left => ('나감', AppColors.textTertiary),
      TeamMembership.removed => ('내보냄', AppColors.error),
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
          color: member.stage == PayStage.memberOk && isMember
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
                  color: (isMember ? color : membershipColor)
                      .withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  member.name.substring(0, 1),
                  style: textTheme.titleSmall!.copyWith(
                    color: isMember ? color : membershipColor,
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
                      style: textTheme.titleSmall!.copyWith(fontSize: AppFontSizes.body),
                    ),
                    const SizedBox(height: AppSpacing.hairline),
                    Text(
                      '${member.days}일 × ${_poom(member.poom)}품 × ${_won(member.dailyWage)}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              // 소속 배지 — 초대 대기 / 팀원 / 나감 / 내보냄
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.n5,
                ),
                decoration: BoxDecoration(
                  color: membershipColor.withValues(alpha: 0.16),
                  borderRadius: AppRadii.borderPill,
                  border: Border.all(
                    color: membershipColor.withValues(alpha: 0.55),
                  ),
                ),
                child: Text(
                  membershipLabel,
                  style: textTheme.labelSmall!.copyWith(
                    color: membershipColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Divider(height: 1, color: AppColors.divider),
          const SizedBox(height: AppSpacing.sm),
          if (isMember) ...[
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
                const Spacer(),
                // 정산 2단계 배지 — 소속 배지와 따로
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.n5,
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
            Row(
              children: [
                Expanded(
                  child: _stageButton(
                    label:
                        member.stage == PayStage.before ? '정산 확인' : '팀장 확인됨',
                    enabled: member.stage == PayStage.before,
                    filled: false,
                    onTap: onLeaderConfirm,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: _stageButton(
                    label:
                        member.stage == PayStage.memberOk ? '확인 완료' : '팀원 확인',
                    enabled: member.stage == PayStage.leaderOk,
                    filled: true,
                    onTap: onMemberConfirm,
                  ),
                ),
              ],
            ),
            // 팀장 동작 자리 — 확인 시트까지 (2026-12-15: 팀원은 언제든 나갈 수 있고,
            // 팀장은 언제든 내보낼 수 있음)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onRemove,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textTertiary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(
                  Icons.person_remove_outlined,
                  size: AppSpacing.iconSm,
                ),
                label: const Text(
                  '팀에서 내보내기',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ] else
            Text(
              switch (member.membership) {
                TeamMembership.invited =>
                  '초대장을 보냈습니다. 상대가 오케이하면 팀원이 되고, 그때부터 정산에 들어갑니다.',
                TeamMembership.left => '스스로 팀을 나갔습니다. 이번 달 정산 합계에서 빠집니다.',
                TeamMembership.removed => '팀장이 내보냈습니다. 이번 달 정산 합계에서 빠집니다.',
                TeamMembership.member => '',
              },
              style: textTheme.bodySmall,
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
              Text('이번 달 총 지급액 (팀원)', style: textTheme.bodySmall),
              const SizedBox(height: AppSpacing.hairline),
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
              const SizedBox(height: AppSpacing.hairline),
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
