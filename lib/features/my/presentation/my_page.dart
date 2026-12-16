import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/employer/company/application/company_profile_provider.dart';
import 'package:order_king/features/start/application/start_gate_provider.dart';
import 'package:order_king/features/worker/profile/application/worker_profile_provider.dart';
import 'package:order_king/shared/providers/mode_provider.dart';

/// My — 내 정보 + 설정 진입.
///
/// 맨 위 카드는 **지금 내 이름과 전화번호**를 보여 주고, 누르면
/// 기술자는 '내 프로필', 업체는 '회사 정보'로 들어갑니다.
/// 화면 색(밝게/어둡게)은 '설정' 안에서 바꿉니다.
class MyPage extends ConsumerWidget {
  const MyPage({super.key});

  /// 아직 만들지 않은 자리 — 무엇이 들어갈 자리인지만 한 줄로 알려 줍니다.
  Future<void> _showComingSoon(
    BuildContext context, {
    required String label,
    required String line,
  }) {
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
                '$label · 준비 중입니다',
                style: textTheme.titleMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(line, style: textTheme.bodyMedium),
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

  /// 로그아웃 — 시작 화면(둘러보기 처음)으로 돌아갑니다. 저장한 것은 지우지 않습니다.
  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('로그아웃할까요?'),
        content: const Text(
          '앱을 켤 때 보는 시작 화면으로 돌아갑니다.\n'
          '등록한 현장·프로필은 이 기기에 그대로 남습니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('로그아웃'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(startGateProvider.notifier).backToStart();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(modeProvider);
    final textTheme = Theme.of(context).textTheme;
    final isWorker = mode == AppMode.worker;

    final worker = ref.watch(workerProfileProvider);
    final company = ref.watch(companyProfileProvider);

    final name = isWorker
        ? (worker.name.isEmpty ? '내 프로필을 등록해 주세요' : worker.name)
        : (company.companyName.isEmpty
              ? '회사 정보를 등록해 주세요'
              : company.companyName);

    final detailParts = <String>[
      if (isWorker) ...[
        if (worker.trade.isNotEmpty) worker.trade,
        if (worker.careerYears > 0) '${worker.careerYears}년',
        if (worker.region.isNotEmpty) worker.region,
      ] else ...[
        '인테리어 업체',
        if (company.managerName.isNotEmpty) '담당 ${company.managerName}',
        if (company.region.isNotEmpty) company.region,
      ],
    ];

    final phone = isWorker ? worker.phone : company.phone;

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
        // 내 정보 카드 — 이름·전화번호가 보이고, 누르면 프로필/회사 정보로.
        Material(
          color: AppColors.navySurface,
          borderRadius: AppRadii.borderMd,
          child: InkWell(
            borderRadius: AppRadii.borderMd,
            onTap: () => context.push(
              isWorker ? '/worker/profile' : '/employer/company',
            ),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                children: [
                  Container(
                    width: AppSpacing.iconLg + AppSpacing.xxs,
                    height: AppSpacing.iconLg + AppSpacing.xxs,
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
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium!.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (detailParts.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            detailParts.join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.xxs),
                        Row(
                          children: [
                            Icon(
                              Icons.call_outlined,
                              size: AppSpacing.iconSm,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: AppSpacing.xxs),
                            Expanded(
                              child: Text(
                                phone.isEmpty ? '전화번호 없음' : phone,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: AppSpacing.iconMd,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _menuRow(
          context,
          icon: isWorker ? Icons.badge_outlined : Icons.storefront_outlined,
          label: isWorker ? '내 프로필' : '회사 정보',
          detail: isWorker ? '이름 · 공종 · 지역' : '회사명 · 담당자',
          onTap: () =>
              context.push(isWorker ? '/worker/profile' : '/employer/company'),
        ),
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
          detail: '준비 중',
          onTap: () => _showComingSoon(
            context,
            label: isWorker ? '안심 서류' : '세무 증빙',
            line: isWorker
                ? '실명·자격증·경력 확인 서류를 올려 두는 자리입니다. '
                      '서류가 확인되면 업체가 기술자를 더 쉽게 믿고 부를 수 있습니다.'
                : '노임 지급 내역으로 세금계산서·증빙을 뽑는 자리입니다. '
                      '현장별로 지급한 노임이 그대로 증빙이 됩니다.',
          ),
        ),
        _menuRow(
          context,
          icon: Icons.star_outline_rounded,
          label: isWorker ? '명예 칭호' : '받은 평가',
          detail: '준비 중',
          onTap: () => _showComingSoon(
            context,
            label: isWorker ? '명예 칭호' : '받은 평가',
            line: isWorker
                ? '함께 일한 횟수와 등급이 쌓여 붙는 칭호 자리입니다. '
                      '따로 별점을 매기는 화면은 만들지 않습니다.'
                : '지급 확인·지연 건수 같은 사실만 쌓이는 자리입니다. '
                      '업체에는 별도 평가 화면을 두지 않습니다.',
          ),
        ),
        _menuRow(
          context,
          icon: Icons.help_outline_rounded,
          label: '고객센터',
          detail: '준비 중',
          onTap: () => _showComingSoon(
            context,
            label: '고객센터',
            line: '문의·공지·앱 사용 안내가 들어갈 자리입니다.',
          ),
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
        _menuRow(
          context,
          icon: Icons.logout_rounded,
          label: '로그아웃',
          detail: '둘러보기 처음으로',
          onTap: () => _confirmLogout(context, ref),
        ),
        const SizedBox(height: AppSpacing.md),
        Center(child: Text('오더킹 0.1 · 데모 화면', style: textTheme.bodySmall)),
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
                Icon(
                  icon,
                  size: AppSpacing.iconMd + 3,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(label, style: textTheme.titleSmall),
                const Spacer(),
                Flexible(
                  child: Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: textTheme.bodySmall,
                  ),
                ),
                const SizedBox(width: AppSpacing.xxs),
                Icon(
                  Icons.chevron_right_rounded,
                  size: AppSpacing.iconMd,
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
