import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';

/// 업체가 보는 **팀 계약 카드** — 스펙 3.3(확정, 2026-12-18 개정).
///
/// 업체에게 보이는 것은 **팀장 닉네임과 등급별(기공/준공/초공) 인원수뿐**입니다.
/// 팀원 이름·연락처·받는 일당은 비공개입니다. 업체가 알아야 하는 것은
/// '누가 왔는지'가 아니라 '약속한 등급으로 몇 명이 왔는지'이며,
/// 이름 비공개가 팀장이 팀원을 앱에 올리는 신뢰 조건입니다.
/// (배치 전에도 등급별 계획 인원만 보이고, 배치 뒤에도 명단은 열리지 않습니다.)
class TeamContractExposureCard extends ConsumerWidget {
  const TeamContractExposureCard({super.key, required this.jobId});

  final String jobId;

  static const List<String> _grades = ['기공', '준공', '초공'];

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

    // 배치가 끝났으면 **실제 투입된 사람의 등급**으로 세고,
    // 아직이면 계약 때 약속한 등급별 인원수를 그대로 보여 줍니다.
    final counts = <String, int>{for (final g in _grades) g: 0};
    String? gradeOf(String memberId) {
      final tier = memberById[memberId]?.techTier.trim() ?? '';
      return tier.isEmpty ? null : tier;
    }

    if (contract.placementConfirmed) {
      for (final id in calendar.assignments
          .where((a) => a.jobId == jobId && a.memberId.isNotEmpty)
          .map((a) => a.memberId)
          .toSet()) {
        final grade = gradeOf(id);
        if (grade == null) continue;
        counts[grade] = (counts[grade] ?? 0) + 1;
      }
    } else {
      contract.gradeHeadcounts.forEach((grade, value) {
        counts[grade] = value;
      });
    }
    final placedTotal = counts.values.fold<int>(0, (sum, v) => sum + v);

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
          Text(
            '팀장 ${contract.leaderName.isEmpty ? '팀장' : contract.leaderName}',
            key: const Key('employer-team-leader'),
            style: textTheme.bodySmall!.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          // 등급별 인원수만 — 이름 없음 (스펙 3.3)
          Row(
            children: [
              for (final grade in _grades)
                Expanded(
                  child: Container(
                    key: Key('employer-team-grade-$grade'),
                    margin: const EdgeInsets.only(right: AppSpacing.xxs),
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.navyElevated,
                      borderRadius: AppRadii.borderSm,
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Column(
                      children: [
                        Text(
                          grade,
                          style: textTheme.labelSmall!.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          '${counts[grade] ?? 0}명',
                          style: textTheme.titleSmall!.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            contract.placementConfirmed
                ? '배치 완료 · 약속한 등급으로 $placedTotal명이 들어갑니다'
                : '배치 전 · 약속한 등급별 인원수입니다',
            key: const Key('employer-team-placement-state'),
            style: textTheme.labelSmall!.copyWith(
              color: contract.placementConfirmed
                  ? AppColors.success
                  : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '팀원 이름·연락처·받는 일당은 업체에 표시되지 않습니다. '
            '소통은 팀장 한 창구로 합니다.',
            style: textTheme.labelSmall!.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
