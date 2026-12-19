import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_spacing.dart';

/// 인맥 상단 **공종 드롭다운 칩** — 공종 가로 칩 나열을 접은 한 칸 (2026-12-19 확정).
///
/// 저장된 인맥에 실제로 있는 공종만 항목으로 엽니다. `전체 공종`을 고르면 해제.
class ContactTradeDropdown extends StatelessWidget {
  const ContactTradeDropdown({
    super.key,
    required this.trades,
    required this.selected,
    required this.onChanged,
    required this.buttonKey,
    required this.itemKeyPrefix,
  });

  /// 저장된 인맥에 실제로 존재하는 공종 목록
  final List<String> trades;

  /// 지금 고른 공종 (null이면 전체 공종)
  final String? selected;

  final ValueChanged<String?> onChanged;

  /// 드롭다운을 여는 버튼의 key
  final Key buttonKey;

  /// 메뉴 항목 key 접두어 — `contact-trade` → `contact-trade-all`, `contact-trade-목공`
  final String itemKeyPrefix;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final on = selected != null;
    final color = on ? AppColors.gold : AppColors.textSecondary;

    Widget check(bool active) => active
        ? Icon(
            Icons.check_rounded,
            size: AppSpacing.iconSm,
            color: AppColors.gold,
          )
        : const SizedBox(width: AppSpacing.iconSm);

    // PopupMenuButton은 value가 null이면 '취소'로 봐 onSelected를 부르지 않습니다.
    // 그래서 `전체 공종`은 빈 문자열('') 센티널로 두고 null로 되돌립니다.
    return PopupMenuButton<String>(
      key: buttonKey,
      tooltip: '공종 고르기',
      initialValue: selected ?? '',
      position: PopupMenuPosition.under,
      onSelected: (value) => onChanged(value.isEmpty ? null : value),
      itemBuilder: (menuContext) => [
        PopupMenuItem<String>(
          key: Key('$itemKeyPrefix-all'),
          value: '',
          height: 40,
          child: Row(
            children: [
              check(selected == null),
              const SizedBox(width: AppSpacing.xxs),
              Text('전체 공종', style: textTheme.labelMedium),
            ],
          ),
        ),
        for (final trade in trades)
          PopupMenuItem<String>(
            key: Key('$itemKeyPrefix-$trade'),
            value: trade,
            height: 40,
            child: Row(
              children: [
                check(selected == trade),
                const SizedBox(width: AppSpacing.xxs),
                Text(trade, style: textTheme.labelMedium),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.n10,
          vertical: AppSpacing.n5,
        ),
        decoration: BoxDecoration(
          color: on
              ? AppColors.gold.withValues(alpha: 0.18)
              : AppColors.chipBackground,
          borderRadius: BorderRadius.circular(AppSpacing.xxl),
          border: Border.all(color: on ? AppColors.gold : Colors.transparent),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                selected ?? '전체 공종',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.hairline),
            Icon(
              Icons.arrow_drop_down_rounded,
              size: AppSpacing.iconMd,
              color: color,
            ),
          ],
        ),
      ),
    );
  }
}

/// 인맥 목록 맨 위 — **최우선(즐겨찾기) 인맥 N명** 줄 (2026-12-19 v1 기능).
///
/// 최우선 등급이 목록 상단에 모여 보이도록 그 앞에 이 줄을 답니다.
class ContactAceHeader extends StatelessWidget {
  const ContactAceHeader({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
      child: Row(
        children: [
          Icon(
            Icons.star_rounded,
            size: AppSpacing.iconSm,
            color: AppColors.gold,
          ),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            '최우선 인맥 $count명',
            style: textTheme.labelMedium!.copyWith(
              color: AppColors.gold,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              '즐겨찾기처럼 먼저 보여 줍니다',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 인맥 장부 위쪽 **파일 책갈피(인덱스) 탭** 한 칸
class ContactBookmarkTab {
  const ContactBookmarkTab({
    required this.key,
    required this.label,
    this.count,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final Key key;
  final String label;

  /// 라벨 옆에 따로 그리는 숫자 (예: 탭 건수). 라벨과 다른 Text라
  /// 화면·테스트에서 `입금대기` 같은 단계 이름으로 그대로 찾을 수 있습니다.
  final String? count;

  final bool selected;
  final Color color;
  final VoidCallback onTap;
}

/// 인맥 장부 목록 경계선 위쪽, 오른쪽 끝에서 왼쪽으로 쪼르륵 붙는
/// **얇은 수첩 파일 책갈피(인덱스) 탭** 줄 (2026-12-19 확정).
///
/// 선택된 탭은 경계선을 덮고 장부(목록) 쪽 배경과 이어져 보입니다.
/// 360dp 폭에서도 넘치지 않게 각 탭을 Flexible + FittedBox(scaleDown)로 그립니다.
class ContactBookmarkTabs extends StatelessWidget {
  const ContactBookmarkTabs({super.key, required this.tabs});

  final List<ContactBookmarkTab> tabs;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      height: AppSpacing.xxl + AppSpacing.xxs,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // 장부 목록 경계선 — 선택된 책갈피 탭이 이 선을 덮고 아래로 이어집니다.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(height: 1, color: AppColors.divider),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < tabs.length; i++)
                  Flexible(
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: i == 0 ? 0 : AppSpacing.n3,
                      ),
                      child: GestureDetector(
                        key: tabs[i].key,
                        behavior: HitTestBehavior.opaque,
                        onTap: tabs[i].onTap,
                        child: tabs[i].selected
                            ? ClipRRect(
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(AppSpacing.n6),
                                ),
                                // 선택된 탭도 내용 폭만큼만 차지합니다 — 안쪽 막대
                                // Container(width 없음)가 남은 폭을 다 먹어 데스크톱에서
                                // 선택 탭만 꽉 차고 나머지 탭이 찌그러지던 문제 수정
                                // (2026-12-19 다현 참고 1).
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.n7,
                                    vertical: AppSpacing.n5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.darkNavy,
                                    border: Border(
                                      top: BorderSide(
                                        color: tabs[i].color,
                                        width: AppSpacing.hairline,
                                      ),
                                    ),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          tabs[i].label,
                                          maxLines: 1,
                                          softWrap: false,
                                          style: textTheme.labelSmall!.copyWith(
                                            color: tabs[i].color,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        if (tabs[i].count != null) ...[
                                          const SizedBox(width: AppSpacing.n3),
                                          Text(
                                            tabs[i].count!,
                                            maxLines: 1,
                                            softWrap: false,
                                            style: textTheme.labelSmall!
                                                .copyWith(
                                                  color: tabs[i].color,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.n7,
                                  vertical: AppSpacing.n5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.navyElevated,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(AppSpacing.n6),
                                  ),
                                  border: Border.all(color: AppColors.divider),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        tabs[i].label,
                                        maxLines: 1,
                                        softWrap: false,
                                        style: textTheme.labelSmall!.copyWith(
                                          color: AppColors.textSecondary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if (tabs[i].count != null) ...[
                                        const SizedBox(width: AppSpacing.n3),
                                        Text(
                                          tabs[i].count!,
                                          maxLines: 1,
                                          softWrap: false,
                                          style: textTheme.labelSmall!.copyWith(
                                            color: AppColors.textSecondary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
