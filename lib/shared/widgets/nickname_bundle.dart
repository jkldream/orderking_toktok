import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 닉네임 덩어리 — 닉네임 + **객관적 사실 숫자** (스펙 1.9, v1 필수).
///
/// 별점·평점·칭호는 없습니다.
/// - 업체: 총 체결 건수 · 총 구인 품수 · 입금 완료 · 미지불
/// - 기술자: 체결 · 취소 · 재고용
/// 평소에는 사실 숫자를 한 줄로 간략히 보여 주고, 터치하면 상세 팝오버
/// (바텀시트)로 항목별 숫자와 한 달 달력(일정 있는 날/빈 날만)을 보여 줍니다.
class NicknameBundle extends StatelessWidget {
  const NicknameBundle({
    super.key,
    required this.data,
    this.compact = false,
    this.showAvatar = true,
  });

  final NicknameBundleData data;

  /// true면 닉네임만 (상세는 터치하면 그대로 열립니다)
  final bool compact;

  final bool showAvatar;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      key: ValueKey<String>('nickname-bundle-${data.profileId}'),
      borderRadius: AppRadii.borderSm,
      onTap: () => showNicknameBundleDetail(context, data),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xxs,
          vertical: AppSpacing.xxs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showAvatar) ...[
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
            ],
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
                    // 사실 숫자는 항목 사이에서만 줄을 바꿉니다 — 좁은 카드에서도
                    // "…품 · 누적"처럼 숫자 묶음 중간이 잘리지 않습니다.
                    // (2026-12-17 구름이 1차 검수: "품·누적"만 다음 줄로 떨어짐)
                    Wrap(
                      key: ValueKey<String>(
                        'nickname-facts-${data.profileId}',
                      ),
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.xxs,
                      runSpacing: 0,
                      children: [
                        for (final (i, fact)
                            in data.headlineFacts.indexed) ...[
                          if (i > 0)
                            Text(
                              '·',
                              style: textTheme.bodySmall!.copyWith(
                                color: AppColors.textTertiary,
                              ),
                            ),
                          Text(
                            fact,
                            maxLines: 1,
                            style: textTheme.bodySmall!.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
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
}

/// 닉네임 덩어리 상세 팝오버 — 터치/호버 시 펼쳐지는 상세.
Future<void> showNicknameBundleDetail(
  BuildContext context,
  NicknameBundleData data,
) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => NicknameBundleDetail(data: data),
  );
}

class NicknameBundleDetail extends StatelessWidget {
  const NicknameBundleDetail({super.key, required this.data});

  final NicknameBundleData data;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(data.nickname, style: textTheme.headlineSmall),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.hairline,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.goldSoft,
                    borderRadius: AppRadii.borderPill,
                  ),
                  child: Text(
                    data.role.label,
                    style: textTheme.labelSmall!.copyWith(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '사실 숫자만 보여 줍니다 · 별점 없음',
              style: textTheme.bodySmall!.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              decoration: BoxDecoration(
                color: AppColors.navySurface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                children: [
                  for (final (index, row) in data.factRows.indexed) ...[
                    if (index > 0) Divider(height: 1, color: AppColors.divider),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(row.label, style: textTheme.bodyMedium),
                          ),
                          Text(
                            row.value,
                            style: textTheme.titleSmall!.copyWith(
                              color: AppColors.gold,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (data.internalScoreAvg != null &&
                data.internalScoreCount > 0) ...[
              const SizedBox(height: AppSpacing.xs),
              // 스펙 1.8 v1.12.0 — 점수는 입금 확인 완료 3건 이상일 때만 표시,
              // 미만은 '집계 중'으로 보여 줍니다 (internal_score_count >= 3).
              Text(
                data.internalScoreCount >= 3
                    ? '내부 평가 점수(비공개 장부) · '
                          '${data.internalScoreAvg!.toStringAsFixed(1)} / 10 · '
                          '${data.internalScoreCount}건'
                    : '내부 평가 점수(비공개 장부) · 집계 중 · '
                          '${data.internalScoreCount}건 (입금 확인 완료 3건부터 표시)',
                key: const Key('nickname-internal-score'),
                style: textTheme.bodySmall,
              ),
            ],
            if (data.statsMonth.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '집계 기준 ${data.statsMonth}',
                style: textTheme.labelSmall!.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ],
            if (data.monthAvailability.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              // 어느 달 달력인지 **연월**을 함께 적습니다 (구름이 추가 검수 11).
              Text(_availabilityTitle(data), style: textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '일정 내용은 보이지 않고, 일정이 있는 날과 비어 있는 날만 보여 줍니다.',
                style: textTheme.bodySmall!.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xxs,
                runSpacing: AppSpacing.xxs,
                children: [
                  for (final mark in data.monthAvailability)
                    Container(
                      width: AppSpacing.xl,
                      height: AppSpacing.xl,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: mark.isAvailable
                            ? Colors.transparent
                            : AppColors.gold,
                        border: Border.all(
                          color: mark.isAvailable
                              ? AppColors.divider
                              : AppColors.gold,
                        ),
                      ),
                      child: Text(
                        '${mark.date.day}',
                        style: textTheme.labelSmall!.copyWith(
                          color: mark.isAvailable
                              ? AppColors.textSecondary
                              : AppColors.textOnGold,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxs),
              Row(
                children: [
                  Container(
                    width: AppSpacing.n10,
                    height: AppSpacing.n10,
                    decoration: BoxDecoration(
                      color: AppColors.gold,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.hairline),
                  Text('일정 있음', style: textTheme.labelSmall),
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    width: AppSpacing.n10,
                    height: AppSpacing.n10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.divider),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.hairline),
                  Text('비어 있음', style: textTheme.labelSmall),
                ],
              ),
            ],
            if (data.historyStamps.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text('이력 타임스탬프', style: textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xxs),
              for (final stamp in data.historyStamps)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                  child: Row(
                    children: [
                      Container(
                        width: AppSpacing.n7,
                        height: AppSpacing.n7,
                        decoration: BoxDecoration(
                          color: AppColors.gold,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          '${stamp.at.year}.${stamp.at.month}.${stamp.at.day} · ${stamp.label}',
                          style: textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: AppSpacing.md),
            Text(
              '정상 이력은 영구 유지하고, 실수 기록(취소·노쇼)은 1년이 지나면 '
              '외부에 보이지 않습니다. 취소 유효 집계는 최근 1년입니다.',
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 가용 달력 제목 — 어느 달인지 연월을 함께 적습니다 (구름이 추가 검수 11).
/// 표시할 날짜들의 첫 달을 쓰고, 없으면 이번 달.
String _availabilityTitle(NicknameBundleData data) {
  final first = data.monthAvailability.first.date;
  final now = data.monthAvailability.isEmpty ? DateTime.now() : first;
  return '${now.year}년 ${now.month}월 일정';
}
