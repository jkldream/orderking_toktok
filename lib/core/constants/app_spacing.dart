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
}
