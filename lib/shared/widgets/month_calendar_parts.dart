import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/theme/site_color_palette.dart';

/// 업체·개인·팀 월 달력이 **같은 막대**로 보이도록 한 곳에 모은 치수 (2026-12-19 통일).
abstract final class MonthCalendarBarMetrics {
  MonthCalendarBarMetrics._();

  /// 막대 높이 — 막대 안에 현장명·팀원 이름이 들어가는 높이 (업체 달력과 같은 16).
  static const barHeight = 16.0;

  /// 레인 사이 틈
  static const barGap = AppSpacing.hairline;

  /// 이 폭보다 좁으면 막대 안에 글자를 넣지 않습니다(Tooltip만).
  static const minLabelWidth = 20.0;
}

/// 막대 안 라벨을 막대 폭에 맞춥니다.
///
/// 전에는 글자가 막대 밖으로 나가 `평택 고`처럼 중간에서 잘렸습니다(구름이 검수 1).
/// 이제 **들어가는 만큼만 앞부분을 쓰고 끝에 `…`**를 붙여, 어느 현장인지 읽을 수 있게 합니다.
/// (전체 이름은 Tooltip에 그대로 남습니다.)
String fitMonthBarLabel(
  String label,
  TextStyle style,
  double maxWidth, {
  required TextDirection textDirection,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  final trimmed = label.trim();
  if (trimmed.isEmpty || maxWidth <= 0) return '';

  double measure(String s) {
    final painter = TextPainter(
      text: TextSpan(text: s, style: style),
      maxLines: 1,
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  if (measure(trimmed) <= maxWidth) return trimmed;

  final chars = trimmed.characters.toList();
  // 끝에 `…`를 붙일 자리를 남겨 두고, 앞에서부터 들어가는 가장 긴 글자를 찾습니다.
  for (var end = chars.length - 1; end >= 1; end--) {
    final candidate = '${chars.take(end).join().trimRight()}…';
    if (measure(candidate) <= maxWidth) return candidate;
  }
  return '';
}

/// 라벨이 막대 폭에 거의 들어갈 때(이 비율 이상)만 글자를 살짝 줄여 **전체 이름**을 보여 주고,
/// 그보다 좁으면 [fitMonthBarLabel]로 앞부분 + `…`를 씁니다.
/// (너무 작게 줄이면 읽을 수 없어서, 이 선을 넘으면 줄임 표기를 씁니다.)
const double kMonthBarMinScale = 0.72;

/// 월 달력 막대 하나 — **막대 안에 이름**(현장명·팀원 이름)이 직접 찍힙니다.
///
/// 업체 달력의 현장 막대, 개인 달력의 현장 막대, 팀 달력의 현장·팀원 막대가
/// 모두 이 위젯을 씁니다 (2026-12-19 통일 — 파스텔 15색 배경 + 같은 계열 진한 글자).
class MonthBar extends StatelessWidget {
  const MonthBar({
    super.key,
    required this.color,
    required this.label,
    this.onTap,
    this.tooltip = true,
  });

  final Color color;
  final String label;
  final VoidCallback? onTap;
  final bool tooltip;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // 파스텔 최종 15색 — 연한 배경 위에는 같은 계열 진한 글자(흰 글자 없음, 스펙 1.15).
    final foreground = SiteColorPalette.inkFor(color);
    final style = textTheme.labelSmall!.copyWith(
      height: 1.1,
      fontWeight: FontWeight.w700,
      color: foreground,
    );

    final body = LayoutBuilder(
      builder: (context, constraints) {
        final maxLabelWidth = constraints.maxWidth - AppSpacing.hairline * 2;
        final trimmed = label.trim();
        final showLabel = trimmed.isNotEmpty &&
            maxLabelWidth >= MonthCalendarBarMetrics.minLabelWidth;
        Widget? textWidget;
        if (showLabel) {
          final direction = Directionality.of(context);
          final scaler = MediaQuery.textScalerOf(context);
          double measure(String s) {
            final painter = TextPainter(
              text: TextSpan(text: s, style: style),
              maxLines: 1,
              textDirection: direction,
              textScaler: scaler,
            )..layout();
            final w = painter.width;
            painter.dispose();
            return w;
          }

          final fullWidth = measure(trimmed);
          if (fullWidth <= maxLabelWidth) {
            textWidget = Text(
              trimmed,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.center,
              style: style,
            );
          } else if (fullWidth * kMonthBarMinScale <= maxLabelWidth) {
            // 거의 들어가는 이름 — 글자를 살짝 줄여 **전체 이름**을 그대로 보여 줍니다.
            textWidget = SizedBox(
              width: maxLabelWidth,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  trimmed,
                  maxLines: 1,
                  softWrap: false,
                  style: style,
                ),
              ),
            );
          } else {
            // 아주 좁은 막대 — 들어가는 만큼 앞부분 + `…` (전체 이름은 Tooltip).
            final fitted = fitMonthBarLabel(
              trimmed,
              style,
              maxLabelWidth,
              textDirection: direction,
              textScaler: scaler,
            );
            if (fitted.isNotEmpty) {
              textWidget = Text(
                fitted,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
                textAlign: TextAlign.center,
                style: style,
              );
            }
          }
        }
        return Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.hairline),
          decoration: BoxDecoration(color: color, borderRadius: AppRadii.borderXs),
          child: textWidget,
        );
      },
    );

    final wrapped = onTap == null
        ? body
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: body,
          );

    return tooltip && label.trim().isNotEmpty
        ? Tooltip(message: label, child: wrapped)
        : wrapped;
  }
}
