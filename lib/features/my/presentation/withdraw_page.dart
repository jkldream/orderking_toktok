import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/company/application/company_profile_provider.dart';
import 'package:order_king/features/my/application/tax_export.dart';
import 'package:order_king/features/my/application/withdrawal_provider.dart';
import 'package:order_king/features/start/application/start_gate_provider.dart';
import 'package:order_king/features/worker/profile/application/worker_profile_provider.dart';
import 'package:order_king/shared/providers/mode_provider.dart';

/// 회원 탈퇴 — 개인정보 파기 (스펙 1.14, 확정).
///
/// - 진행 중인 계약이나 미확인 정산이 있으면 **탈퇴를 보류**합니다.
///   해당 건이 모두 종료·확인된 뒤에만 탈퇴할 수 있습니다.
/// - 탈퇴하면 이름·전화번호 원본은 즉시 파기, 계약·정산 기록은 "탈퇴한 회원"으로
///   익명 보존, 30일 재가입 제한, 전화번호는 일방향 해시로만 1년 보관(1년 안에
///   재가입하면 이전 실수 이력(취소·노쇼) 승계, 1년 뒤 해시 자동 파기).
class WithdrawPage extends ConsumerWidget {
  const WithdrawPage({super.key});

  Future<void> _requestWithdraw(
    BuildContext context,
    WidgetRef ref, {
    required String phone,
    required int mistakeCount,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('정말 탈퇴할까요?'),
        content: const Text(
          '탈퇴하면 이름·전화번호 원본이 즉시 파기되고, 30일 동안 다시 가입할 수 '
          '없습니다.\n계약·정산 기록은 "탈퇴한 회원"으로 익명 보존됩니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            key: const Key('withdraw-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('탈퇴하기'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;

    ref
        .read(withdrawalProvider.notifier)
        .withdraw(phone: phone, mistakeCount: mistakeCount);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('탈퇴가 완료되었습니다. 이름·전화번호 원본을 파기했습니다.'),
      ),
    );
    await ref.read(startGateProvider.notifier).backToStart();
    if (context.mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final workerSide = ref.watch(modeProvider) == AppMode.worker;
    final contracts = ref.watch(contractsProvider);
    final sites = ref.watch(employerSitesProvider).sites;
    final blockers = withdrawalBlockers(
      contracts: contracts,
      sites: sites,
      workerSide: workerSide,
    );
    final phone = workerSide
        ? ref.watch(workerProfileProvider).phone
        : ref.watch(companyProfileProvider).phone;
    final mistakeCount = contracts.where((c) => c.noShow).length;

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
        title: const Text('회원 탈퇴'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.xxl,
        ),
        children: [
          Text(
            '회원 탈퇴 전에 확인해 주세요',
            style: textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.xs),
          _bullet(textTheme, '탈퇴하면 이름·전화번호 원본은 즉시 파기됩니다.'),
          _bullet(textTheme, '계약·정산 기록은 "탈퇴한 회원"으로 익명 보존됩니다.'),
          _bullet(textTheme, '탈퇴 후 30일 동안 다시 가입할 수 없습니다.'),
          _bullet(
            textTheme,
            '전화번호는 일방향 해시로만 1년 동안 보관합니다. 1년 안에 재가입하면 '
            '이전 실수 이력(취소·노쇼)을 승계하고, 1년이 지나면 해시는 자동 '
            '파기됩니다.',
          ),
          const SizedBox(height: AppSpacing.md),

          if (blockers.isNotEmpty) ...[
            Container(
              key: const Key('withdraw-blockers'),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.12),
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: AppColors.error),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.lock_clock_outlined,
                        size: AppSpacing.iconMd,
                        color: AppColors.error,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          '진행 중인 계약이나 미지불 정산이 있어 지금은 탈퇴할 수 없습니다',
                          style: textTheme.titleSmall!.copyWith(
                            color: AppColors.error,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  for (final blocker in blockers)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                      child: Text(
                        '• ${blocker.label} — ${blocker.reason}',
                        style: textTheme.bodySmall,
                      ),
                    ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    '해당 건이 모두 종료·확인된 뒤에 다시 시도해 주세요.',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: AppSpacing.xxl,
              child: ElevatedButton(
                key: const Key('withdraw-submit'),
                onPressed: null,
                child: const Text('회원 탈퇴'),
              ),
            ),
          ] else ...[
            Text(
              '탈퇴할 수 있는 상태입니다. 진행 중인 계약이나 미지불 정산이 없습니다.',
              style: textTheme.bodyMedium!.copyWith(color: AppColors.success),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: AppSpacing.xxl,
              child: ElevatedButton(
                key: const Key('withdraw-submit'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => _requestWithdraw(
                  context,
                  ref,
                  phone: phone,
                  mistakeCount: mistakeCount,
                ),
                child: const Text(
                  '회원 탈퇴',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            '* 정산·계약 기록은 세법상 보존을 위해 "탈퇴한 회원"으로 익명 보존됩니다. '
            '이름·전화번호 원본은 즉시 파기합니다.',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _bullet(TextTheme textTheme, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.n5),
            child: Icon(Icons.circle, size: AppSpacing.n5, color: AppColors.gold),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(child: Text(text, style: textTheme.bodySmall)),
        ],
      ),
    );
  }
}
