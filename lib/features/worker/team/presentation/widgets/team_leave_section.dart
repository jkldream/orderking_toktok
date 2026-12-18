import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';
import 'package:order_king/features/worker/team/application/team_role_provider.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';

/// 팀 만들기 이름 입력 다이얼로그 — 팀장 해산 뒤 재생성과 팀 미소속 설정 화면이
/// 같은 창을 씁니다 (2026-12-19 확정).
Future<String?> showTeamCreateDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (_) => const _TeamCreateDialog(),
  );
}

/// 팀장 탈퇴·해산 — 진행 중인 팀 계약이 있으면 막고, 없으면 **위임 또는 해산** 선택.
/// (스펙 3.3: 진행 중인 팀 계약이 있으면 팀장 탈퇴·팀 해산은 불가하고, 위임하거나
/// 계약이 종료된 뒤에만 가능하다)
class TeamLeaveSection extends ConsumerWidget {
  const TeamLeaveSection({super.key});

  static String _md(DateTime d) => '${d.month}/${d.day}';

  Future<void> _showOngoingDialog(
    BuildContext context,
    List<TeamContract> ongoing,
  ) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final textTheme = Theme.of(dialogContext).textTheme;
        return AlertDialog(
          title: const Text('진행 중인 팀 계약이 있어요'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '진행 중인 팀 계약이 있으면 팀장 탈퇴·팀 해산은 할 수 없습니다. '
                '계약이 종료된 뒤에 위임하거나 해산할 수 있습니다.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              for (final c in ongoing)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                  child: Text(
                    '• ${c.siteName} (${_md(c.startDate)}–${_md(c.endDate)}) · '
                    '${c.employerName}',
                    style: textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '진행 중인 계약은 다른 팀원에게 팀장을 위임해 넘기거나, 계약이 끝난 뒤 처리하세요.',
                style: textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              key: const Key('team-leave-blocked-ok'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('확인'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openLeaveOptions(BuildContext context, WidgetRef ref) async {
    final team = ref.read(teamSettlementProvider);
    final members = team.where((m) => m.membership.isMember).toList();
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '팀장 탈퇴 · 해산',
                  style: textTheme.titleMedium!.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '진행 중인 팀 계약이 없습니다. 팀원에게 팀장을 위임하거나 팀을 해산할 수 있습니다.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                ListTile(
                  key: const Key('team-leave-delegate'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.workspace_premium_outlined,
                    color: AppColors.gold,
                  ),
                  title: const Text('팀장 위임'),
                  subtitle: const Text('팀원 한 명에게 팀장을 넘깁니다'),
                  trailing: const Text('선택'),
                  onTap: () => Navigator.of(sheetContext).pop('delegate'),
                ),
                const Divider(),
                ListTile(
                  key: const Key('team-leave-disband'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.group_off_outlined,
                    color: AppColors.error,
                  ),
                  title: const Text('팀 해산'),
                  subtitle: const Text('팀원에게 해산을 알리고, 계약·정산 기록은 남깁니다'),
                  trailing: const Text('선택'),
                  onTap: () => Navigator.of(sheetContext).pop('disband'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (choice == null || !context.mounted) return;

    if (choice == 'delegate') {
      await _pickDelegate(context, ref, members);
    } else if (choice == 'disband') {
      await _confirmDisband(context, ref, members.length);
    }
  }

  Future<void> _pickDelegate(
    BuildContext context,
    WidgetRef ref,
    List<TeamMember> members,
  ) async {
    if (members.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('팀장을 넘길 팀원이 없습니다.')));
      return;
    }
    final picked = await showModalBottomSheet<TeamMember>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '새 팀장 고르기',
                  style: textTheme.titleMedium!.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                for (final m in members)
                  ListTile(
                    key: Key('team-delegate-${m.id}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(m.name),
                    subtitle: Text(
                      '${m.techTier.isEmpty ? m.trade : m.techTier} · '
                      '${m.days}일 · ${m.poom == m.poom.roundToDouble() ? m.poom.toInt() : m.poom}품',
                    ),
                    trailing: const Text('위임'),
                    onTap: () => Navigator.of(sheetContext).pop(m),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (picked == null || !context.mounted) return;
    final ok = ref.read(teamInfoProvider.notifier).delegateTo(picked.name);
    if (!ok) return;
    ref
        .read(teamActivityProvider.notifier)
        .log('팀장 위임 · ${picked.name}', kind: TeamActivityKind.note);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('팀장을 ${picked.name} 님에게 위임했습니다.')));
  }

  Future<void> _confirmDisband(
    BuildContext context,
    WidgetRef ref,
    int memberCount,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('팀을 해산할까요?'),
        content: Text(
          '팀원 $memberCount명에게 해산을 알립니다.\n'
          '계약·정산 기록은 그대로 남고, 팀원은 다른 팀에 다시 들어갈 수 있습니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            key: const Key('team-disband-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('해산하기'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final done = ref.read(teamInfoProvider.notifier).disband();
    if (!done) return;
    ref
        .read(teamActivityProvider.notifier)
        .log('팀 해산 · 기록은 그대로 남습니다', kind: TeamActivityKind.note);
    // 팀을 해산하면 팀장 자리가 비어 팀 미소속 화면(팀 만들기/받은 초대)이 바로 열립니다.
    ref.read(cachedTeamLeaderIdProvider.notifier).leaveTeam();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('팀을 해산했습니다 · 팀원에게 알렸습니다')));
  }

  Future<void> _createTeam(BuildContext context, WidgetRef ref) async {
    final name = await showTeamCreateDialog(context);
    if (name == null || name.isEmpty || !context.mounted) return;
    final ok = ref.read(teamInfoProvider.notifier).createTeam(name);
    if (!ok) return;
    // 팀을 만들면 내가 팀장 — user_id == team_leader_id (내 닉네임).
    ref.read(cachedTeamLeaderIdProvider.notifier).becomeLeader();
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$name 팀을 만들었습니다')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final info = ref.watch(teamInfoProvider);
    final calendar = ref.watch(teamCalendarProvider);
    final ongoing = leaderLeaveBlockers(calendar.contracts);

    if (info.disbanded) {
      return Container(
        key: const Key('team-disbanded-note'),
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.navySurface,
          borderRadius: AppRadii.borderMd,
          border: Border.all(color: AppColors.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '팀이 해산되었습니다',
              style: textTheme.titleSmall!.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '계약·정산 기록은 그대로 남아 있습니다. 새 팀을 만들어 다시 시작할 수 있습니다.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              height: AppSpacing.xxl - AppSpacing.xs,
              child: ElevatedButton.icon(
                key: const Key('team-create-button'),
                onPressed: () => _createTeam(context, ref),
                icon: const Icon(Icons.group_add_outlined, size: 18),
                label: const Text(
                  '팀 만들기',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '팀장 탈퇴 · 해산',
          style: textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          '진행 중인 팀 계약이 있으면 팀장 탈퇴·팀 해산은 할 수 없습니다. '
          '계약이 종료된 뒤에 팀장을 위임하거나 팀을 해산할 수 있습니다.',
          style: textTheme.bodySmall,
        ),
        if (ongoing.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Container(
            key: const Key('team-leave-blockers'),
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.12),
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: AppColors.warning),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '진행 중인 팀 계약 ${ongoing.length}건 — 계약이 끝나기 전에는 탈퇴·해산할 수 없습니다',
                  style: textTheme.bodySmall!.copyWith(
                    color: AppColors.warning,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                for (final c in ongoing)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                    child: Text(
                      '• ${c.siteName} (${_md(c.startDate)}–${_md(c.endDate)}) · '
                      '${c.employerName}',
                      style: textTheme.bodySmall,
                    ),
                  ),
                Text(
                  '계약이 끝난 뒤 [팀장 탈퇴 · 해산]에서 위임 또는 해산을 고를 수 있습니다.',
                  style: textTheme.labelSmall!.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.xs),
        SizedBox(
          height: AppSpacing.xxl - AppSpacing.xs,
          child: OutlinedButton.icon(
            key: const Key('team-leave-button'),
            onPressed: () {
              if (ongoing.isNotEmpty) {
                _showOngoingDialog(context, ongoing);
              } else {
                _openLeaveOptions(context, ref);
              }
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: ongoing.isEmpty
                  ? AppColors.error
                  : AppColors.textSecondary,
            ),
            icon: const Icon(Icons.exit_to_app_rounded, size: 18),
            label: const Text(
              '팀장 탈퇴 · 해산',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

/// 팀 만들기 이름 입력 다이얼로그 — 컨트롤러를 자기 State에서 정리합니다.
class _TeamCreateDialog extends StatefulWidget {
  const _TeamCreateDialog();

  @override
  State<_TeamCreateDialog> createState() => _TeamCreateDialogState();
}

class _TeamCreateDialogState extends State<_TeamCreateDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('팀 만들기'),
      content: TextField(
        key: const Key('team-name-field'),
        controller: _controller,
        decoration: const InputDecoration(
          labelText: '팀 이름',
          hintText: '예) 봉담 목수팀',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        TextButton(
          key: const Key('team-create-save'),
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('만들기'),
        ),
      ],
    );
  }
}
