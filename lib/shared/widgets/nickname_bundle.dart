import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 닉네임 + 체결/총 구인/별점. 터치 시 평판 팝오버.
class NicknameBundle extends ConsumerWidget {
  const NicknameBundle({
    super.key,
    required this.data,
    this.compact = false,
  });

  final NicknameBundleData data;
  final bool compact;

  String get _statsLine =>
      '체결 ${data.totalContracts}건 · 총 ${data.totalHiredCount}명'
      ' · ★ ${data.rating.toStringAsFixed(1)}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      borderRadius: AppRadii.borderSm,
      onTap: () => _showReputationPopover(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xxs,
          vertical: AppSpacing.xxs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: compact ? 12 : 16,
              backgroundColor: AppColors.navyOverlay,
              child: Text(
                data.nickname.isNotEmpty
                    ? data.nickname.substring(0, 1)
                    : '?',
                style: textTheme.labelMedium!.copyWith(color: AppColors.gold),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    data.nickname,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall,
                  ),
                  if (!compact) ...[
                    const SizedBox(height: AppSpacing.hairline),
                    Text(
                      _statsLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall!.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showReputationPopover(BuildContext context) {
    // 셸 본문 Navigator가 아니라 루트에 열어 FAB에 가려지지 않게 함
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) {
        final textTheme = Theme.of(context).textTheme;

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(data.nickname, style: textTheme.headlineSmall),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '체결 ${data.totalContracts}건 · '
                  '총 ${data.totalHiredCount}명 · '
                  '평점 ${data.rating.toStringAsFixed(1)}/10',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                Text('재고용 우수 상위 파트너', style: textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                if (data.topPartnerships.isEmpty)
                  Text('아직 파트너 기록이 없습니다.', style: textTheme.bodySmall)
                else
                  ...data.topPartnerships.map(
                    (p) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(p.companyName),
                      subtitle: Text('체결 ${p.contractCount}회'),
                      trailing: Text(
                        '★ ${p.ratingByCompany.toStringAsFixed(1)}',
                        style: textTheme.labelLarge!.copyWith(
                          color: AppColors.gold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
