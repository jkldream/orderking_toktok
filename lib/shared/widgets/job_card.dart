import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/common/applications/application/application_models.dart'
    show filledNamesLabel;
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/nickname_bundle.dart';
import 'package:order_king/shared/widgets/ok_chip.dart';

/// 구인공고 카드 + 아코디언 상세
class JobCard extends ConsumerWidget {
  const JobCard({
    super.key,
    required this.job,
    required this.expanded,
    required this.onToggle,
    this.onApply,
    this.afterApply,
    this.showApply = true,
    this.applied = false,
    this.supportCountOverride,
    this.applicantCount,
    this.onOpenApplicants,
    this.onReport,
    this.onCloseJob,
    this.onEditJob,
    this.onDuplicateJob,
    this.isMyJob = false,
    this.dimmed = false,
    this.filled = false,
    this.filledNames = const [],
  });

  final JobPostingMock job;
  final bool expanded;
  final VoidCallback onToggle;

  /// 지원하기 버튼을 그릴지 (관리자 읽기 전용에서는 숨김)
  final bool showApply;

  /// 이미 지원한 공고 — 버튼이 '지원함'으로 바뀌고 다시 눌리지 않습니다.
  final bool applied;

  /// '지원 N'에 찍을 실제 지원 건수 (없으면 공고 목업값)
  final int? supportCountOverride;

  /// 업체 모드 — 이 공고에 들어온 지원자 수. 있으면 '지원자 N명' 버튼을 그립니다.
  final int? applicantCount;

  /// 업체 모드 — '지원자 N명'을 눌렀을 때 (지원자 관리 화면)
  final VoidCallback? onOpenApplicants;

  /// `⋯ > 신고` — 허위/스팸/금전요구 3종 (스펙 1.1). null이면 메뉴를 숨깁니다.
  final ValueChanged<String>? onReport;

  /// `⋯ > 공고 마감` — 업체가 자기 공고의 모집을 끝냅니다 (스펙 1.1).
  /// null이면 메뉴를 그리지 않습니다.
  final VoidCallback? onCloseJob;

  /// `⋯ > 공고 수정` — 내 업체가 올린 모집 중 공고에만 넘깁니다
  /// (2026-12-19 팀장 확정: 지원자 0명이면 수정, 1명 이상이면 마감 후 재게시).
  final VoidCallback? onEditJob;

  /// `⋯ > 공고 복제` — 기존 공고 조건을 그대로 불러와 새 공고로 바로 올립니다
  /// (2026-12-19 v1 기능). null이면 메뉴를 그리지 않습니다.
  final VoidCallback? onDuplicateJob;

  /// 업체가 자기 공고를 보는 카드인가 — `내 공고` 배지로 구분합니다.
  final bool isMyJob;

  /// 마감·지난 공고 묶음에서 흐리게 보이기
  final bool dimmed;

  /// 정원 충족으로 **완전히 체결 완료된 공고** — 카드 위에 큰 도장형
  /// `체결 마감` 워터마크를 찍고, 아래에 체결자 공개 닉네임 줄을 둡니다
  /// (2026-12-19 찬우 님 확정).
  final bool filled;

  /// 체결된 사람 공개 닉네임 — 최대 3명 표시, 4명 이상이면 `외 N명`으로 축약.
  final List<String> filledNames;

  /// 지원하기 — presentation/application이 처리 (카드 UI는 콜백만 호출)
  final VoidCallback? onApply;

  /// 지원하기 버튼 아래 추가 영역 (예: 현장 한마디)
  final Widget? afterApply;

  static final _wageFormat = NumberFormat('#,###');
  static final _dateFormat = DateFormat('M/d');
  static final _countFormat = NumberFormat('#,###');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.7);

    final filledNow = filled || job.status == JobPostStatus.filled;
    return Stack(
      children: [
        Card(
          child: InkWell(
            borderRadius: AppRadii.borderMd,
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.cardPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.hairline,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (isMyJob)
                                  const OkChip(label: '내 공고', selected: true),
                                if (job.isUrgent)
                                  const OkChip(label: '긴급', selected: true),
                                OkChip(label: job.tradeName),
                                OkChip(
                                  label: job.recruitGradeLabel,
                                  color: Theme.of(context).colorScheme.tertiary,
                                ),
                                if (job.round > 1)
                                  OkChip(label: '${job.round}차 구인'),
                                // 상태는 **오늘**을 기준으로 — 근무일이 지난 공고는 '마감'입니다.
                                if (job.statusLabelOn(DateTime.now()) !=
                                    JobPostStatus.open.label)
                                  OkChip(
                                    label: job.statusLabelOn(DateTime.now()),
                                    color: AppColors.error,
                                  ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(job.siteName, style: textTheme.titleMedium),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              '${job.region} · ${job.recruitHeadcountLabel} · '
                              '${_dateFormat.format(job.workStartDate)}'
                              '–${_dateFormat.format(job.workEndDate)}',
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${_wageFormat.format(job.dailyWage)}원',
                            style: textTheme.titleSmall!.copyWith(
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          Text('일당', style: textTheme.labelSmall),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (onReport != null ||
                                  onCloseJob != null ||
                                  onEditJob != null ||
                                  onDuplicateJob != null)
                                PopupMenuButton<String>(
                                  tooltip: '더보기',
                                  padding: EdgeInsets.zero,
                                  iconSize: 20,
                                  icon: Icon(Icons.more_horiz, color: muted),
                                  onSelected: (value) {
                                    if (value == '공고 수정') {
                                      onEditJob?.call();
                                    } else if (value == '공고 마감') {
                                      onCloseJob?.call();
                                    } else if (value == '공고 복제') {
                                      onDuplicateJob?.call();
                                    } else {
                                      onReport?.call(value);
                                    }
                                  },
                                  itemBuilder: (context) => [
                                    if (onEditJob != null && job.isOpen)
                                      const PopupMenuItem(
                                        value: '공고 수정',
                                        child: Text('공고 수정'),
                                      ),
                                    if (onCloseJob != null && job.isOpen)
                                      const PopupMenuItem(
                                        value: '공고 마감',
                                        child: Text('공고 마감'),
                                      ),
                                    if (onDuplicateJob != null)
                                      const PopupMenuItem(
                                        value: '공고 복제',
                                        child: Text('공고 복제'),
                                      ),
                                    if (onReport != null) ...const [
                                      PopupMenuItem(
                                        value: '허위 공고',
                                        child: Text('허위 공고 신고'),
                                      ),
                                      PopupMenuItem(
                                        value: '스팸 공고',
                                        child: Text('스팸 공고 신고'),
                                      ),
                                      PopupMenuItem(
                                        value: '금전요구',
                                        child: Text('금전요구 신고'),
                                      ),
                                    ],
                                  ],
                                ),
                              Icon(
                                expanded
                                    ? Icons.expand_less
                                    : Icons.expand_more,
                                color: muted,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(child: NicknameBundle(data: job.employer)),
                      const SizedBox(width: AppSpacing.xs),
                      // 업체 모드 — 누르면 지원자 관리로. (카드 높이를 늘리지 않게
                      // 오른쪽 조회·지원 수 자리에 그대로 들어갑니다)
                      if (onOpenApplicants != null)
                        TextButton.icon(
                          onPressed: onOpenApplicants,
                          icon: const Icon(
                            Icons.people_alt_outlined,
                            size: AppSpacing.iconMd,
                          ),
                          label: Text('지원자 ${applicantCount ?? 0}명'),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 32),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xxs,
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        )
                      else
                        _VitalityCounts(
                          viewCount: job.viewCount,
                          supportCount:
                              supportCountOverride ?? job.supportCount,
                          format: _countFormat,
                        ),
                    ],
                  ),
                  if (filledNow && filledNames.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Container(
                      key: Key('job-filled-names-${job.id}'),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: AppSpacing.xxs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.12),
                        borderRadius: AppRadii.borderSm,
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.55),
                        ),
                      ),
                      child: LayoutBuilder(
                        builder: (context, box) {
                          // 360px 폰에서는 도장을 체결자 줄의 빈 오른쪽에 작게 넣어
                          // 메타 줄(지역·등급·기간)과 일당을 가리지 않게 합니다
                          // (2026-12-19 재검수 1). 카드 폭 480 미만 = 줄 폭 448 미만.
                          final compact = box.maxWidth < 448;
                          return Row(
                            children: [
                              Expanded(
                                child: Text(
                                  filledNamesLabel(filledNames),
                                  key: Key('job-filled-names-text-${job.id}'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelMedium!.copyWith(
                                    color: AppColors.error,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (compact) ...[
                                const SizedBox(width: AppSpacing.xs),
                                _FilledStamp(jobId: job.id, compact: true),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.fastOutSlowIn,
                    alignment: Alignment.topCenter,
                    clipBehavior: Clip.hardEdge,
                    child: expanded
                        ? _ExpandedDetail(
                            job: job,
                            onApply: onApply,
                            showApply: showApply,
                            applied: applied,
                            afterApply: afterApply,
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        ),
        // 도장형 `체결 마감` 워터마크 — 카드 위에 반투명으로 찍습니다.
        // 폰 폭(480 미만)에서는 도장이 체결자 줄 안에 들어가므로 겹쳐 찍지 않습니다.
        // (체결자 줄이 없을 때만 예외로 우측 상단에 작게 찍습니다)
        if (filledNow)
          Positioned.fill(
            child: IgnorePointer(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 480) {
                    if (filledNames.isNotEmpty) return const SizedBox.shrink();
                    return Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: const EdgeInsets.only(
                          top: AppSpacing.xs,
                          right: AppSpacing.xs + AppSpacing.hairline,
                        ),
                        child: _FilledStamp(jobId: job.id, compact: true),
                      ),
                    );
                  }
                  return Align(
                    alignment: const Alignment(0.45, -0.1),
                    child: _FilledStamp(jobId: job.id),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// 카드 위에 찍는 도장형 `체결 마감` 워터마크 (반투명).
///
/// [compact] — 360px 폰 카드용. 작은 글자·옅은 기울기로 줄여 우측 상단
/// 모서리에 붙여도 카드 메타 줄(지역·등급·기간)을 덮지 않습니다.
class _FilledStamp extends StatelessWidget {
  const _FilledStamp({required this.jobId, this.compact = false});

  final String jobId;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = AppColors.error.withValues(alpha: 0.55);
    if (compact) {
      return Transform.rotate(
        angle: -0.08,
        child: Container(
          key: Key('job-filled-stamp-$jobId'),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.n7,
            vertical: AppSpacing.hairline,
          ),
          decoration: BoxDecoration(
            border: Border.all(color: color, width: 2),
            borderRadius: AppRadii.borderSm,
          ),
          child: Text(
            '체결 마감',
            style: textTheme.labelLarge!.copyWith(
              color: color,
              fontWeight: FontWeight.w900,
              letterSpacing: AppSpacing.hairline,
              height: 1.1,
            ),
          ),
        ),
      );
    }
    return Transform.rotate(
      angle: -0.16,
      child: Container(
        key: Key('job-filled-stamp-$jobId'),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs,
        ),
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 3),
          borderRadius: AppRadii.borderSm,
        ),
        child: Text(
          '체결 마감',
          style: textTheme.headlineSmall!.copyWith(
            color: color,
            fontWeight: FontWeight.w900,
            letterSpacing: 6,
          ),
        ),
      ),
    );
  }
}

/// 접힌 카드 우측 하단 — 조회수 · 지원자 수
class _VitalityCounts extends StatelessWidget {
  const _VitalityCounts({
    required this.viewCount,
    required this.supportCount,
    required this.format,
  });

  final int viewCount;
  final int supportCount;
  final NumberFormat format;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = AppColors.textSecondary;
    final style = textTheme.labelSmall!.copyWith(color: color);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.visibility_outlined, size: AppSpacing.iconSm, color: color),
        const SizedBox(width: AppSpacing.hairline),
        Text(format.format(viewCount), style: style),
        const SizedBox(width: AppSpacing.xs),
        Icon(Icons.person_outline, size: AppSpacing.iconSm, color: color),
        const SizedBox(width: AppSpacing.hairline),
        Text('지원 ${format.format(supportCount)}', style: style),
      ],
    );
  }
}

class _ExpandedDetail extends ConsumerWidget {
  const _ExpandedDetail({
    required this.job,
    this.onApply,
    this.afterApply,
    this.showApply = true,
    this.applied = false,
  });

  final JobPostingMock job;
  final VoidCallback? onApply;
  final Widget? afterApply;

  /// false면 '지원하기' 버튼을 그리지 않습니다. (관리자 읽기 전용)
  final bool showApply;

  /// 이미 지원한 공고 — '지원함'으로 잠깁니다.
  final bool applied;

  static final _dateFormat = DateFormat('yyyy.MM.dd');
  static final _wonFormat = NumberFormat('#,###');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          const SizedBox(height: AppSpacing.sm),
          Text('현장 설명 / 조건', style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            job.description.isEmpty ? '등록된 현장 설명이 없습니다.' : job.description,
            style: textTheme.bodyMedium,
          ),
          if (job.parkingAvailable != null || job.mealProvided != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                if (job.parkingAvailable != null)
                  OkChip(label: job.parkingAvailable! ? '주차 가능' : '주차 불가'),
                if (job.mealProvided != null)
                  OkChip(label: job.mealProvided! ? '식사 제공' : '식사 없음'),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            '근무기간  ${_dateFormat.format(job.workStartDate)}'
            ' ~ ${_dateFormat.format(job.workEndDate)}',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '근무시간  ${job.workStartTime} ~ ${job.workEndTime}',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text('모집 등급', style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xxs),
          if (job.recruitAsTeam) ...[
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: const [OkChip(label: '팀으로 구함')],
            ),
            const SizedBox(height: AppSpacing.xxs),
          ],
          if (job.isOpenGradePool) ...[
            // 복수 등급 공개 모집 — `기공·준공 · 1명` + 등급별 일당
            Text(
              job.recruitHeadcountLabel,
              key: const Key('job-recruit-grade-headcount'),
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              [
                for (final r in job.effectiveGradeRequirements)
                  '${r.skillLevel.label} 일당 '
                      '${_wonFormat.format(r.dailyWageWon)}원',
              ].join(' · '),
              style: textTheme.labelSmall,
            ),
          ] else
            ...job.effectiveGradeRequirements
                .where((r) => r.headcount > 0)
                .map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                    child: Text(
                      '${r.skillLevel.label} ${r.headcount}명 · '
                      '일당 ${_wonFormat.format(r.dailyWageWon)}원',
                      style: textTheme.bodySmall,
                    ),
                  ),
                ),
          if (job.paymentMethods.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            const Divider(),
            const SizedBox(height: AppSpacing.sm),
            Text('지급 방식', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: job.paymentMethods
                  .map((p) => OkChip(label: p))
                  .toList(),
            ),
          ],
          if (job.equipmentNeeded.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            const Divider(),
            const SizedBox(height: AppSpacing.sm),
            Text('준비물', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: job.equipmentNeeded
                  .map((e) => OkChip(label: e))
                  .toList(),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (showApply)
            SizedBox(
              width: double.infinity,
              child: job.isRecruitActiveOn(DateTime.now())
                  ? (applied
                        ? OutlinedButton.icon(
                            onPressed: null,
                            icon: const Icon(Icons.check_rounded),
                            label: const Text('지원함'),
                          )
                        : ElevatedButton(
                            onPressed: onApply,
                            child: const Text('지원하기'),
                          ))
                  // 근무일이 지난 공고는 지원할 수 없습니다 (스펙 1.1 자동 마감).
                  // 정원을 다 채워 체결 마감된 공고는 `체결 마감`으로 보여 줍니다
                  // (2026-12-19 찬우 님 확정 — 누르기 전에 이미 막힌 것을 알 수 있게).
                  : OutlinedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.lock_clock_rounded),
                      label: Text(
                        job.status == JobPostStatus.filled
                            ? '체결 마감'
                            : '모집이 끝난 공고',
                      ),
                    ),
            ),
          // 지원함 아래 한 줄 — 취소 경로 안내 (2026-12-19 다현 참고 3).
          if (showApply && applied && job.isRecruitActiveOn(DateTime.now()))
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Text(
                '취소는 개인 > 구인·구직 현황에서',
                key: const Key('job-applied-cancel-hint'),
                style: textTheme.labelSmall!.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ),
          if (afterApply != null) ...[
            const SizedBox(height: AppSpacing.md),
            // 카드 전체 InkWell이 입력·등록 탭을 가로채지 않도록 흡수
            GestureDetector(
              onTap: () {},
              behavior: HitTestBehavior.opaque,
              child: afterApply!,
            ),
          ],
          if (job.employerName.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              '구인자 ${job.employerName} · 연락처는 체결 확정 후 공개됩니다.',
              style: textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
