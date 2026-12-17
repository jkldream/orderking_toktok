import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_spacing.dart';

/// 현장 삭제 확인 바텀시트 — `true`면 삭제 확정
///
/// · 진행 중인 계약([blockingWorkers])이 있으면 **삭제를 막고** 이유를 보여 줍니다.
///   (일하는 기술자가 있는 현장이 말없이 사라지면 달력·정산이 어긋납니다)
/// · 열려 있는 구인 공고([openJobs])는 함께 지우지 않고 게시판에 그대로 둡니다 —
///   그 사실을 확인창에 적어 둡니다.
class SiteDeleteConfirmSheet extends StatelessWidget {
  const SiteDeleteConfirmSheet({
    super.key,
    required this.siteName,
    this.blockingWorkers = const [],
    this.openJobs = const [],
  });

  final String siteName;

  /// 진행 중인 계약의 기술자 이름 (비어 있지 않으면 삭제 차단)
  final List<String> blockingWorkers;

  /// 이 현장으로 올린 구인 공고 제목 (남는다는 안내)
  final List<String> openJobs;

  bool get _blocked => blockingWorkers.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('현장 삭제', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            if (_blocked) ...[
              Text(
                '"$siteName" 현장은 진행 중인 계약이 있어 삭제할 수 없습니다.',
                key: const Key('site-delete-blocked'),
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '배치된 기술자: ${blockingWorkers.join(', ')}\n'
                '계약을 먼저 취소한 뒤 삭제해 주세요.',
                style: textTheme.bodySmall,
              ),
            ] else ...[
              Text(
                '"$siteName" 현장을 삭제할까요?\n'
                '등록된 공종·현장 일지도 함께 사라집니다.',
                style: textTheme.bodyMedium,
              ),
              if (openJobs.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '구인 공고 ${openJobs.length}건은 게시판에 그대로 남습니다.',
                  key: const Key('site-delete-open-jobs'),
                  style: textTheme.bodySmall!.copyWith(
                    color: AppColors.warning,
                  ),
                ),
              ],
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(_blocked ? '닫기' : '취소'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                if (!_blocked)
                  Expanded(
                    child: ElevatedButton(
                      key: const Key('site-delete-confirm'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.error,
                        foregroundColor: AppColors.textPrimary,
                      ),
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text('삭제'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
