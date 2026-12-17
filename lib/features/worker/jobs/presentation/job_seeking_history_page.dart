import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/worker/jobs/presentation/widgets/worker_job_status_panel.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/providers/nav_provider.dart';

/// 기술자 — **내 일감 현황** 전체 화면.
///
/// 일감 탭 맨 위의 같은 4단계 패널([WorkerJobStatusPanel])을 화면 가득 폅니다.
/// 알림('체결 요청'·'채용 확정')에서 깊이 들어올 때 이 화면이 열리고,
/// `?jobId=…`로 온 공고의 줄이 금색으로 강조됩니다.
class JobSeekingHistoryPage extends ConsumerWidget {
  const JobSeekingHistoryPage({super.key, this.highlightJobId = ''});

  /// 알림에서 들어올 때 강조할 공고 — 그 '체결 요청' 줄을 금색으로 폅니다.
  final String highlightJobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.darkNavy,
      appBar: AppBar(
        backgroundColor: AppColors.navySurface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: '뒤로',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('내 일감 현황'),
        actions: [
          TextButton(
            onPressed: () {
              // 일감 탭으로 돌아갑니다. (모드에 따라 자리 번호가 다름)
              final menus = homeMenusFor(ref.read(modeProvider));
              final index = menus.indexWhere((m) => m.id == 'jobs');
              ref
                  .read(navIndexProvider.notifier)
                  .select(index < 0 ? 0 : index);
              Navigator.of(context).maybePop();
            },
            child: const Text('일감 둘러보기'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                0,
              ),
              child: Text(
                '지원·체결·입금 확인이 모두 여기 한 곳에 모입니다. '
                '입금 확인은 내 스케줄 달력과 같은 계약을 바꿉니다.',
                style: textTheme.bodySmall,
              ),
            ),
            Expanded(
              child: WorkerJobStatusPanel(
                fullPage: true,
                highlightJobId: highlightJobId,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
