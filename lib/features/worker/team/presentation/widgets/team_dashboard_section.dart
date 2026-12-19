import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/self_identity.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_tab_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';

/// 팀원 단가·스탬프 대시보드 — **팀장 전용** (스펙 3.3).
///
/// - 팀원 색상 변경은 [TeamMonthCalendarSection]의 팀원별 목록 길게 누르기에서 합니다.
/// - 내부 일당 수정 → 팀원에게 알림 + 기록(`team_member_wage_history`)
/// - 스탬프 발자취 타임라인(`team_member_events`)
/// - 팀원 화면에는 자기 일정·자기 일당·노임 장부만 보입니다.
class TeamDashboardSection extends ConsumerWidget {
  const TeamDashboardSection({super.key, this.onRemove});

  /// 팀원 내보내기 — 팀장만 있습니다. null이면 내보내기 자리를 그리지 않습니다.
  final ValueChanged<TeamMember>? onRemove;

  Future<void> _editWage(
    BuildContext context,
    WidgetRef ref,
    TeamMember member,
  ) async {
    final saved = await showDialog<int>(
      context: context,
      builder: (dialogContext) => _TeamWageDialog(member: member),
    );
    if (saved == null || !context.mounted) return;
    if (saved <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('일당은 1원 이상 숫자로 입력해 주세요.')),
      );
      return;
    }
    final before = member.dailyWage;
    final changed = ref
        .read(teamSettlementProvider.notifier)
        .setWage(member.id, saved);
    if (!changed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('바뀐 금액이 없습니다.')),
      );
      return;
    }
    ref
        .read(teamActivityProvider.notifier)
        .log(
          '${member.name} · 내부 일당 ${MoneyFormat.won(before)} → '
          '${MoneyFormat.won(saved)}',
          memberId: member.id,
          kind: TeamActivityKind.wage,
        );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${member.name} 님 일당을 ${MoneyFormat.won(saved)}으로 수정했습니다 · '
          '알림과 기록이 남았습니다',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final team = ref.watch(teamSettlementProvider);
    final members = team
        .where((m) => m.membership.isMember && !isMySelfName(m.name))
        .toList();
    final activities = ref.watch(teamActivityProvider);
    // 일수·금액은 팀 달력 배정에서 — 정산 탭과 같은 값 (2026-12-18 검수 2)
    // 달력에서 달을 넘기면 그 달 기준으로 함께 바뀝니다 (2026-12-19 통일).
    final calendar = ref.watch(teamCalendarProvider);
    final month = ref.watch(teamCalendarMonthProvider);
    final today = DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              '팀원 단가·발자취',
              style: textTheme.titleMedium!.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.n3,
              ),
              decoration: BoxDecoration(
                color: AppColors.goldSoft,
                borderRadius: AppRadii.borderPill,
              ),
              child: Text(
                '팀장 전용',
                style: textTheme.labelSmall!.copyWith(
                  color: AppColors.gold,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          '내부 일당 수정은 팀장만 할 수 있습니다. 팀원 화면에는 자기 일정·자기 일당·노임 장부만 보입니다.',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final m in members)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: AppColors.navySurface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                children: [
                  Container(
                    width: AppSpacing.n14,
                    height: AppSpacing.n14,
                    decoration: BoxDecoration(
                      color: SiteColorPalette.at(m.memberColorIndex),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${m.name} · ${m.techTier.isEmpty ? m.trade : m.techTier}',
                          style: textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.hairline),
                        Text(
                          '내부 일당 ${MoneyFormat.won(m.dailyWage)} · '
                          '${teamMemberFigures(m, calendar, today: today, month: month).days}일 · '
                          '${MoneyFormat.poom(m.poom)}품',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    key: Key('team-wage-edit-${m.id}'),
                    onPressed: () => _editWage(context, ref, m),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('단가 수정'),
                  ),
                  if (onRemove != null)
                    IconButton(
                      key: Key('team-member-remove-${m.id}'),
                      tooltip: '팀에서 내보내기',
                      onPressed: () => onRemove!(m),
                      iconSize: AppSpacing.iconMd,
                      color: AppColors.textTertiary,
                      style: IconButton.styleFrom(
                        minimumSize: const Size(36, 36),
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.person_remove_outlined),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '스탬프 발자취',
          style: textTheme.titleSmall!.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xxs),
        for (final a in activities.take(8))
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: AppSpacing.n10,
                  height: AppSpacing.n10,
                  decoration: BoxDecoration(
                    color: AppColors.goldSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _activityIcon(a.kind),
                    size: AppSpacing.n10,
                    color: AppColors.gold,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.summary, style: textTheme.bodySmall),
                      Text(
                        '${a.at.month}/${a.at.day} '
                        '${a.at.hour.toString().padLeft(2, '0')}:'
                        '${a.at.minute.toString().padLeft(2, '0')} · '
                        '${a.kind.label}',
                        style: textTheme.labelSmall!.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  IconData _activityIcon(TeamActivityKind kind) => switch (kind) {
    TeamActivityKind.join => Icons.person_add_alt_1_rounded,
    TeamActivityKind.wage => Icons.payments_outlined,
    TeamActivityKind.color => Icons.palette_outlined,
    TeamActivityKind.placement => Icons.calendar_month_outlined,
    TeamActivityKind.replacement => Icons.swap_horiz_rounded,
    TeamActivityKind.settlement => Icons.done_all_rounded,
    TeamActivityKind.note => Icons.push_pin_outlined,
  };
}

/// 팀원 내부 일당 입력 다이얼로그 — 컨트롤러를 자기 State에서 안전하게 정리합니다.
class _TeamWageDialog extends StatefulWidget {
  const _TeamWageDialog({required this.member});

  final TeamMember member;

  @override
  State<_TeamWageDialog> createState() => _TeamWageDialogState();
}

class _TeamWageDialogState extends State<_TeamWageDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.member.dailyWage}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text('${widget.member.name} 님 내부 일당'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '배치 시점에 확정된 내부 일당입니다. 수정하면 팀원에게 알림이 가고 '
            '기록이 남습니다(수락 절차 없음). 이 금액은 업체에 보이지 않습니다.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const Key('team-wage-field'),
            controller: _controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: '하루 일당 (원)',
              suffixText: '원',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        TextButton(
          key: const Key('team-wage-save'),
          onPressed: () => Navigator.of(context).pop(
            int.tryParse(_controller.text.replaceAll(',', '').trim()),
          ),
          child: const Text('저장'),
        ),
      ],
    );
  }
}
