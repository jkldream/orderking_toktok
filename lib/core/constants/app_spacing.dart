/// 간격·패딩·아이콘 크기 토큰. 위젯마다 임의 숫자를 쓰지 않도록 통일합니다.
abstract final class AppSpacing {
  static const hairline = 2.0;
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const xxl = 48.0;

  /// 칩/모드토글 등 가로·세로 미세 패딩
  static const chipPadH = 10.0;
  static const chipPadV = 6.0;

  static const iconSm = 16.0;
  static const iconMd = 18.0;
  static const iconLg = 48.0;
  static const iconHero = 64.0;
  static const statusDot = 7.0;

  static const pagePadding = md;
  static const cardPadding = md;
  static const sectionGap = lg;

  /// 기존 화면이 쓰던 낱개 값을 이름만 붙여 둔 것 (값은 그대로).
  /// 새 화면은 위의 의미 있는 토큰을 먼저 쓰고, 어쩔 수 없을 때만 이 값을 씁니다.
  static const zero = 0.0;
  static const n3 = 3.0;
  static const n5 = 5.0;
  static const n6 = chipPadV;
  static const n7 = 7.0;
  static const n10 = chipPadH;
  static const n14 = 14.0;
  static const n20 = 20.0;
}
