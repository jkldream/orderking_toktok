import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/theme/app_theme.dart';

/// 테마가 상태를 따라가는지 — 테두리 하나로도 '누를 수 있나'가 보여야 합니다.
///
/// 전에는 외곽선 단추의 테두리가 금색으로 고정돼, 정원이 차서 꺼 둔
/// 지원자 관리의 '제안' 단추가 눌리는 것처럼 보였습니다.
void main() {
  test('누를 수 없는 외곽선 단추는 테두리도 회색이다', () {
    for (final palette in [OkPalette.light, OkPalette.dark]) {
      final side = AppTheme.of(palette).outlinedButtonTheme.style!.side!;

      expect(
        side.resolve(<WidgetState>{WidgetState.disabled})!.color,
        palette.disabled,
        reason: '꺼진 단추 테두리는 회색(disabled)이어야 합니다',
      );
      expect(
        side.resolve(<WidgetState>{})!.color,
        palette.gold,
        reason: '켜진 단추 테두리는 금색이어야 합니다',
      );
      expect(
        side.resolve(<WidgetState>{WidgetState.hovered})!.color,
        palette.gold,
      );
    }
  });
}
