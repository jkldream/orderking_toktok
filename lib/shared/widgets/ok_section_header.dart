import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_spacing.dart';

/// 섹션 제목 + 선택적 우측 액션
///
/// [tokenWrap]을 켜면 제목을 ` · ` 로 나눈 **토막(어절 묶음) 단위로만** 줄을
/// 바꿉니다 — 360px 폰에서 `마감 5건`이 `마` / `감 5건`처럼 단어 중간에서
/// 쪼개지지 않게 합니다 (2026-12-19 재검수 2).
class OkSectionHeader extends ConsumerWidget {
  const OkSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.tokenWrap = false,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool tokenWrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: tokenWrap
                ? _TokenWrapTitle(title: title)
                : Text(title, style: textTheme.titleMedium),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

/// ` · ` 로 나눈 토막을 Wrap으로 나열해 토막 안에서는 줄이 바뀌지 않습니다.
class _TokenWrapTitle extends StatelessWidget {
  const _TokenWrapTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final style = textTheme.titleMedium;
    final tokens = title.split(' · ');
    return Wrap(
      key: const Key('ok-section-header-tokens'),
      spacing: AppSpacing.xxs,
      runSpacing: AppSpacing.hairline,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (var i = 0; i < tokens.length; i++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tokens[i],
                key: Key('ok-section-token-$i'),
                maxLines: 1,
                softWrap: false,
                style: style,
              ),
              if (i < tokens.length - 1)
                Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.xxs),
                  child: Text('·', softWrap: false, maxLines: 1, style: style),
                ),
            ],
          ),
      ],
    );
  }
}
