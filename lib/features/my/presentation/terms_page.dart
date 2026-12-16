import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/my/application/tax_export_provider.dart';

/// 약관 · 개인정보 처리방침 · 동의 내역 (스펙 1.14·2.4.1·4.5).
class TermsPage extends ConsumerWidget {
  const TermsPage({super.key});

  static String _two(int n) => n.toString().padLeft(2, '0');
  static String _dateTime(DateTime d) =>
      '${d.year}-${_two(d.month)}-${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final consent = ref.watch(taxExportConsentProvider);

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
        title: const Text('약관 · 개인정보'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.xxl,
        ),
        children: [
          _section(
            context,
            title: '이용약관',
            lines: const [
              '오더킹은 인테리어 업체(소장·팀장)와 기술자를 연결하는 무료 구인구직 '
                  '매칭 플랫폼입니다.',
              'v1은 팀 기능을 포함해 전원 무료(오픈 이벤트 무료 이용 중)입니다. 화면에 '
                  '결제 동선을 두지 않습니다.',
              '별점·리뷰·랭킹·칭호는 v1에서 제공하지 않으며, 업체와 기술자의 평판은 '
                  '자동 기록되는 사실 숫자(닉네임 덩어리)로만 표시합니다.',
              '정산은 당사자끼리 직접 해결합니다. 앱은 계약·정산 기록을 남기는 '
                  '도구이며 정산 분쟁에 개입하지 않습니다.',
              '폭언·허위 공고·금전 요구 등 부적절한 공고는 신고받아 운영자가 처리합니다.',
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _section(
            context,
            title: '개인정보 처리방침',
            lines: const [
              '수집 항목: 이름(실명·닉네임), 전화번호, 공종·등급·지역 등 프로필, '
                  '계약·정산 기록.',
              '안심 서류(이수증·자격증·신분증·통장 사본 등) 이미지는 서버에 저장하지 '
                  '않습니다. 프로필에는 기초안전교육 이수 여부·보유 자격을 체크/텍스트로만 '
                  '표시하고, 서류는 체결 후 당사자끼리 직접 전달합니다.',
              '탈퇴 시 이름·전화번호 원본은 즉시 파기하고, 계약·정산 기록은 "탈퇴한 '
                  '회원"으로 익명 보존합니다.',
              '탈퇴 후 30일 동안 재가입할 수 없습니다. 전화번호는 일방향 해시로만 '
                  '1년 보관하며, 1년 안에 재가입하면 이전 실수 이력(취소·노쇼)을 '
                  '승계합니다. 1년이 지나면 해시는 자동 파기합니다.',
              '세무 내보내기 범위는 정산 장부(날짜·현장·품수·금액·입금 확인 상태)에 '
                  '한하며, 내보내기 전에 동의를 받고 기록합니다.',
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            '동의 내역',
            style: textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.navySurface,
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  consent.agreed
                      ? '세무 내보내기 동의: 동의함'
                            '${consent.agreedAt == null ? '' : ' (${_dateTime(consent.agreedAt!)})'}'
                      : '세무 내보내기 동의: 아직 동의하지 않음',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '동의 기록은 세무 내보내기 화면에서 처음 동의할 때 남습니다. '
                  '(DB 연결 시 user_terms_agreements에 저장)',
                  style: textTheme.labelSmall!.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: AppSpacing.xxl,
            child: OutlinedButton.icon(
              key: const Key('terms-open-withdraw'),
              onPressed: () => context.push('/my/withdraw'),
              icon: const Icon(Icons.person_off_outlined, size: 18),
              label: const Text('회원 탈퇴 화면으로'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(
    BuildContext context, {
    required String title,
    required List<String> lines,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
            child: Text('• $line', style: textTheme.bodySmall),
          ),
      ],
    );
  }
}
