import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/start/application/start_gate_provider.dart';

/// 시작 화면 — 앱을 켜면 제일 먼저 보이는 입구.
///
/// 지금은 두 갈래뿐입니다.
/// - [카카오로 시작하기] : 카카오 로그인은 Supabase(DB) 연결 뒤에 열리므로 안내만 합니다.
/// - [먼저 둘러보기]    : 데모 데이터로 바로 홈(업체 스케줄)에 들어갑니다.
///
/// 한 번 들어간 뒤에는 이 화면을 건너뛰고 홈으로 갑니다([StartGateNotifier]).
/// 다시 보고 싶으면 My > 로그아웃(둘러보기 처음으로).
class StartPage extends ConsumerWidget {
  const StartPage({super.key});

  Future<void> _showKakaoNotice(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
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
                '카카오 로그인',
                style: textTheme.titleMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '카카오 로그인은 DB 연결 뒤에 열립니다.\n'
                '지금은 [먼저 둘러보기]로 데모 데이터를 볼 수 있습니다.',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                height: AppSpacing.xxl,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('확인'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.darkNavy,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            return Center(
              // 넓은 화면(PC 브라우저)에서도 폰과 같은 한 줄 폭으로 보이게 합니다.
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.xxl * 10,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.lg,
                  ),
                  child: ConstrainedBox(
                    // 화면이 짧아도 버튼이 아래에 붙도록 최소 높이를 화면에 맞춥니다.
                    constraints: BoxConstraints(
                      minHeight: box.maxHeight - AppSpacing.lg * 2,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: AppSpacing.xl),
                            Center(
                              child: Container(
                                width: AppSpacing.iconHero,
                                height: AppSpacing.iconHero,
                                decoration: BoxDecoration(
                                  color: AppColors.gold,
                                  borderRadius: AppRadii.borderLg,
                                ),
                                child: Icon(
                                  Icons.grid_view_rounded,
                                  size: AppSpacing.xl,
                                  color: AppColors.textOnGold,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              '오더킹',
                              textAlign: TextAlign.center,
                              style: textTheme.headlineMedium!.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              '인테리어 현장 구인·구직\n스케줄과 노임 정산까지 한 곳에서',
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium!.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              height: AppSpacing.xxl + AppSpacing.xs,
                              child: ElevatedButton.icon(
                                onPressed: () => _showKakaoNotice(context),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.kakaoYellow,
                                  foregroundColor: AppColors.kakaoLabel,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppRadii.borderMd,
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.chat_bubble_rounded,
                                  size: AppSpacing.iconMd,
                                ),
                                label: const Text(
                                  '카카오로 시작하기',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            SizedBox(
                              height: AppSpacing.xxl + AppSpacing.xs,
                              child: OutlinedButton(
                                onPressed: () => ref
                                    .read(startGateProvider.notifier)
                                    .enterDemo(),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.textPrimary,
                                  side: BorderSide(color: AppColors.divider),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppRadii.borderMd,
                                  ),
                                ),
                                child: const Text(
                                  '먼저 둘러보기',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              '지금은 둘러보기로 데모 데이터를 볼 수 있습니다.\n'
                              '로그인은 DB 연결 뒤에 열립니다.',
                              textAlign: TextAlign.center,
                              style: textTheme.bodySmall!.copyWith(
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
