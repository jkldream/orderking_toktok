import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';

/// 기술자 '내 스케줄' — **품수 변동 기록** (스펙 1.4 `exception_log`).
///
/// 업체·팀장이 그날 품수를 고치면 여기에 `날짜 · 업체 · 사유 · 전→후`로 남습니다.
/// 달력의 `*`와 이 기록이 같은 원본을 봅니다. 기술자는 조회만 합니다.
class WorkerPoomChangeLog extends ConsumerWidget {
  const WorkerPoomChangeLog({
    super.key,
    required this.month,
    this.max = 6,
  });

  /// 보고 있는 달 — 그 달에 바뀐 기록만 보여 줍니다.
  final DateTime month;
  final int max;

  static String _poom(double v) => '${MoneyFormat.poom(v)}품';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final logs = ref.watch(poomLedgerProvider).logs;
    // 내 계약만 — 다른 지원자 채용으로 생긴 계약의 품수 변경은 내 기록이 아닙니다.
    final myName = Mocks.myProfile.nickname.trim();
    final contracts = ref
        .watch(contractsProvider)
        .where(
          (c) => !c.isMockPlacement && c.workerName.trim() == myName,
        )
        .toList();
    final byContract = {for (final c in contracts) c.id: c};

    final mine = logs
        .where(
          (log) =>
              byContract.containsKey(log.contractId) &&
              log.day.year == month.year &&
              log.day.month == month.month,
        )
        .toList();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('품수 변동 기록', style: textTheme.titleSmall),
              const Spacer(),
              Text(
                '업체·팀장만 고칩니다',
                style: textTheme.labelSmall!.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          if (mine.isEmpty)
            Text(
              '이 달에 바뀐 품수가 없습니다. 모든 날이 계약한 그대로입니다.',
              style: textTheme.bodySmall,
            )
          else
            for (final log in mine.take(max))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${log.day.month}/${log.day.day}',
                      style: textTheme.labelSmall!.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        '${byContract[log.contractId]?.employerName ?? ''} · ${log.reason.label}'
                        ' · ${_poom(log.before)} → ${_poom(log.after)}',
                        style: textTheme.labelSmall!.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          if (mine.length > max) ...[
            const SizedBox(height: AppSpacing.hairline),
            Text(
              '외 ${mine.length - max}건 더 있습니다.',
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
