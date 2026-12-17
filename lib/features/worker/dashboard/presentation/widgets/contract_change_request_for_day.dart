import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/applications/application/contract_change_provider.dart';

/// 기술자 쪽 **계약 변경 수락 카드** — 스펙 1.3 "늘어나는 변경은 상대 수락".
///
/// 업체·팀장이 기간 연장·인원 증가·등급 상향처럼 **돈이 늘어나는 변경**을 요청하면
/// 계약 값은 그대로 두고 여기 수락 대기 한 줄만 뜹니다.
/// [수락]을 눌러야 계약 기간이 바뀌고, [거절]하면 조건은 그대로입니다.
/// 줄어드는 변경·품수 조정은 통보만 오므로 이 카드에 뜨지 않습니다.
class ContractChangeRequestForDay extends ConsumerWidget {
  const ContractChangeRequestForDay({
    super.key,
    required this.date,
    required this.contractIds,
  });

  final DateTime date;
  final List<String> contractIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final pending = ref
        .watch(contractChangeProvider)
        .where((c) => c.isWaiting && contractIds.contains(c.contractId))
        .toList();
    if (pending.isEmpty) return const SizedBox.shrink();

    return Column(
      key: const Key('contract-change-requests'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final change in pending)
          Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.xs),
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.navySurface,
              borderRadius: AppRadii.borderMd,
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '계약 변경 요청 · ${change.kind.label}',
                  key: Key('change-request-title-${change.id}'),
                  style: textTheme.titleSmall!.copyWith(
                    color: AppColors.warning,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.hairline),
                Text(
                  '${change.scopeLabel} · ${change.before}→${change.after}\n'
                  '돈이 늘어나는 변경이라 수락이 있어야 반영됩니다. '
                  '수락 전에는 계약 조건이 그대로입니다.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: Key('change-decline-${change.id}'),
                        onPressed: () {
                          ref
                              .read(contractsProvider.notifier)
                              .declineChange(change.id);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('변경 요청을 거절했습니다 · 조건은 그대로입니다'),
                            ),
                          );
                        },
                        child: const Text('거절'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: ElevatedButton(
                        key: Key('change-accept-${change.id}'),
                        onPressed: () {
                          final ok = ref
                              .read(contractsProvider.notifier)
                              .acceptChange(change.id);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                ok
                                    ? '변경을 수락했습니다 · 계약 조건에 반영했습니다'
                                    : '이미 처리된 요청입니다',
                              ),
                            ),
                          );
                        },
                        child: const Text('수락'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
