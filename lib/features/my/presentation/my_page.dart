import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/shared/providers/mode_provider.dart';

/// My — 내 정보 + 설정 진입.
/// 화면 색(밝게/어둡게)은 여기 '설정' 안에서 바꿉니다.
class MyPage extends ConsumerWidget {
  const MyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(modeProvider);
    final textTheme = Theme.of(context).textTheme;
    final isWorker = mode == AppMode.worker;
    final profile = Mocks.myProfile;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xxl,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Text(
            'My',
            style: textTheme.headlineSmall!.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.navySurface,
            borderRadius: AppRadii.borderMd,
            border: Border.all(color: AppColors.divider),
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.goldSoft,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  isWorker ? '기' : '업',
                  style: textTheme.titleMedium!.copyWith(
                    color: AppColors.gold,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isWorker ? profile.nickname : profile.companyName,
                      style: textTheme.titleMedium!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isWorker
                          ? '${profile.trade} · ${profile.careerYears}년 · ${profile.region}'
                          : '인테리어 업체 · ${profile.region}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _menuRow(
          context,
          icon: Icons.palette_outlined,
          label: '설정',
          detail: '화면 색 · 알림',
          onTap: () => context.push('/settings'),
        ),
        _menuRow(
          context,
          icon: Icons.description_outlined,
          label: isWorker ? '안심 서류' : '세무 증빙',
          detail: '데모',
        ),
        _menuRow(
          context,
          icon: Icons.star_outline_rounded,
          label: isWorker ? '명예 칭호' : '받은 평가',
          detail: '데모',
        ),
        _menuRow(
          context,
          icon: Icons.help_outline_rounded,
          label: '고객센터',
          detail: '데모',
        ),
        const SizedBox(height: AppSpacing.sm),
        const Divider(height: 1),
        const SizedBox(height: AppSpacing.sm),
        // 관리자는 탭이 아니라 My 맨 아래 행으로 들어갑니다. (숫자 네 자리 잠금)
        _menuRow(
          context,
          icon: Icons.admin_panel_settings_outlined,
          label: '관리자',
          detail: '읽기 전용',
          onTap: () => context.push('/admin'),
        ),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: Text('Order King 0.1 · 데모 화면', style: textTheme.bodySmall),
        ),
      ],
    );
  }

  Widget _menuRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String detail,
    VoidCallback? onTap,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Material(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.borderMd,
          child: Container(
            height: 60,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            decoration: BoxDecoration(
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              children: [
                Icon(icon, size: 21, color: AppColors.textSecondary),
                const SizedBox(width: AppSpacing.sm),
                Text(label, style: textTheme.titleSmall),
                const Spacer(),
                Text(detail, style: textTheme.bodySmall),
                const SizedBox(width: AppSpacing.xxs),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
