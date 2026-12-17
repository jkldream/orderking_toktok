import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';

/// 업체가 보는 **팀 계약 카드** — 노출 범위는 스펙 3.4·1.5(확정)를 그대로 따릅니다.
///
/// - 체결 직후: **팀(팀장·인원수)만** 보입니다.
/// - 팀장 배치 확정 후: 실제 팀원의 **이름·등급·투입 날짜만** 보입니다.
/// - **팀원 연락처와 받는 (내부) 일당은 업체에 비공개** — 이 카드에는 그 값이 없습니다.
class TeamContractExposureCard extends ConsumerWidget {
  const TeamContractExposureCard({super.key, required this.jobId});

  final String jobId;

  static String _md(DateTime d) => '${d.month}/${d.day}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final calendar = ref.watch(teamCalendarProvider);
    final contracts = calendar.contracts.where((c) => c.id == jobId).toList();
    final team = ref.watch(teamSettlementProvider);
    final memberById = {
      for (final m in team.where((m) => m.membership.isMember)) m.id: m,
    };

    if (contracts.isEmpty) {
      return const SizedBox.shrink();
    }
    final contract = contracts.first;
    final dates = <String, Set<DateTime>>{};
    for (final a in calendar.assignments) {
      if (a.jobId != jobId || a.memberId.isEmpty) continue;
      dates.putIfAbsent(a.memberId, () => <DateTime>{}).add(a.day);
    }

    return Container(
      key: const Key('employer-team-contract-card'),
      margin: const EdgeInsets.only(top: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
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
              Icon(
                Icons.groups_outlined,
                size: AppSpacing.iconMd,
                color: AppColors.gold,
              ),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: Text(
                  '팀 계약 · ${contract.siteName}',
                  style: textTheme.titleSmall!.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          if (!contract.placementConfirmed)
            Text(
              '배치 전 — 지금은 팀(팀장·인원수)만 보입니다. '
              '팀장이 달력에 팀원을 배치하면 이름·등급·투입 날짜가 표시됩니다.',
              key: const Key('employer-team-before-placement'),
              style: textTheme.bodySmall,
            )
          else
            for (final entry in dates.entries) ...[
              Text(
                '${memberById[entry.key]?.name ?? '팀원'} · '
                '${memberById[entry.key]?.techTier ?? ''} · '
                '${(entry.value.toList()..sort()).map(_md).join(', ')}',
                key: Key('employer-team-member-${entry.key}'),
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.hairline),
            ],
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '팀원 연락처와 받는 일당은 업체에 표시되지 않습니다. 소통은 팀장 한 창구로 합니다.',
            style: textTheme.labelSmall!.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
