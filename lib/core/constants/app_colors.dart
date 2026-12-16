import 'package:flutter/material.dart';
import 'package:order_king/core/theme/site_color_palette.dart';

/// 화면 색 한 벌(밝게/어둡게).
///
/// 페이지는 [AppColors]를 통해서만 색을 읽습니다.
/// 앱이 [AppColors.use]로 현재 팔레트를 정해 두면, 화면 코드는 그대로 두고
/// 밝게/어둡게가 함께 바뀝니다.
@immutable
class OkPalette {
  const OkPalette({
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.elevated,
    required this.overlay,
    required this.gold,
    required this.goldMuted,
    required this.goldSoft,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textOnGold,
    required this.success,
    required this.warning,
    required this.error,
    required this.info,
    required this.divider,
    required this.chipBg,
    required this.disabled,
    required this.disabledText,
  });

  final bool isDark;

  // 배경 / 서페이스
  final Color bg;
  final Color surface;
  final Color elevated;
  final Color overlay;

  // 브랜드 (골드)
  final Color gold;
  final Color goldMuted;
  final Color goldSoft;

  // 텍스트
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textOnGold;

  // 상태
  final Color success;
  final Color warning;
  final Color error;
  final Color info;

  // 기타 UI
  final Color divider;
  final Color chipBg;
  final Color disabled;
  final Color disabledText;

  /// 다크 네이비 + 골드 (기본)
  static const dark = OkPalette(
    isDark: true,
    bg: Color(0xFF1A1F36),
    surface: Color(0xFF252B45),
    elevated: Color(0xFF2E3555),
    overlay: Color(0xFF3A4266),
    gold: Color(0xFFE4B114),
    goldMuted: Color(0xFFC79B0E),
    goldSoft: Color(0x33E4B114),
    textPrimary: Color(0xFFF5F5F5),
    textSecondary: Color(0xFFB0B8C8),
    textTertiary: Color(0xFFA8B2C4),
    textOnGold: Color(0xFF1A1F36),
    success: Color(0xFF4CAF50),
    warning: Color(0xFFFF9800),
    error: Color(0xFFE53935),
    info: Color(0xFF2196F3),
    divider: Color(0xFF343B58),
    chipBg: Color(0xFF2E3555),
    disabled: Color(0xFF4A5168),
    disabledText: Color(0xFF6B7388),
  );

  /// 밝은 모드 — 같은 골드 계열을 종이색 위에 올린다.
  /// 글자로 쓰이는 골드는 흰 배경에서 읽히도록 어둡게(#A87B00) 내렸습니다.
  static const light = OkPalette(
    isDark: false,
    bg: Color(0xFFF7F6F1),
    surface: Color(0xFFFFFFFF),
    elevated: Color(0xFFF1F0E9),
    overlay: Color(0xFFE8E7DE),
    gold: Color(0xFFA87B00),
    goldMuted: Color(0xFF8A6400),
    goldSoft: Color(0x1FA87B00),
    textPrimary: Color(0xFF1A1F36),
    textSecondary: Color(0xFF4E5668),
    textTertiary: Color(0xFF767E90),
    textOnGold: Color(0xFFFFFFFF),
    success: Color(0xFF2E7D32),
    warning: Color(0xFFB26A00),
    error: Color(0xFFC62828),
    info: Color(0xFF1565C0),
    divider: Color(0xFFE1E0D6),
    chipBg: Color(0xFFEFEEE6),
    disabled: Color(0xFFD9D8CF),
    disabledText: Color(0xFF9AA0AC),
  );
}

/// 오더킹 공통 색상 토큰.
/// 페이지에서 색을 직접 하드코딩하지 말고 이 값을 사용합니다.
/// 값은 현재 팔레트([OkPalette.light] / [OkPalette.dark])를 따라갑니다.
abstract final class AppColors {
  static OkPalette _palette = OkPalette.dark;

  /// 카카오 로그인 버튼 색 — 팔레트와 무관한 고정 브랜드 색입니다.
  /// (카카오 가이드: 노란 배경 + 검은 글자)
  static const kakaoYellow = Color(0xFFFEE500);
  static const kakaoLabel = Color(0xFF191600);

  static OkPalette get palette => _palette;
  static bool get isDark => _palette.isDark;

  /// 앱이 화면 색을 바꿀 때 한 번 호출합니다.
  static void use(OkPalette p) {
    _palette = p;
    SiteColorPalette.darkMode = p.isDark;
  }

  // 배경 / 서페이스
  static Color get darkNavy => _palette.bg;
  static Color get navySurface => _palette.surface;
  static Color get navyElevated => _palette.elevated;
  static Color get navyOverlay => _palette.overlay;

  // 브랜드
  static Color get gold => _palette.gold;
  static Color get goldMuted => _palette.goldMuted;
  static Color get goldSoft => _palette.goldSoft;

  // 텍스트
  static Color get textPrimary => _palette.textPrimary;
  static Color get textSecondary => _palette.textSecondary;
  static Color get textTertiary => _palette.textTertiary;
  static Color get textOnGold => _palette.textOnGold;

  // 상태
  static Color get success => _palette.success;
  static Color get warning => _palette.warning;
  static Color get error => _palette.error;
  static Color get info => _palette.info;

  // 기타 UI
  static Color get divider => _palette.divider;
  static Color get chipBackground => _palette.chipBg;
  static Color get chipSelected => _palette.gold;
  static Color get disabled => _palette.disabled;
  static Color get disabledText => _palette.disabledText;

  /// @deprecated [SiteColorPalette.colors] 사용. 7색 레거시.
  static const rainbow = [
    Color(0xFFE53935),
    Color(0xFFFF9800),
    Color(0xFFFFC000),
    Color(0xFF4CAF50),
    Color(0xFF2196F3),
    Color(0xFF3F51B5),
    Color(0xFF9C27B0),
  ];

  /// @deprecated [SiteColorPalette.processPreferredIndex] 및 [SiteColorPalette.forProcess] 사용.
  static const Map<String, Color> processTradeColors = {
    '철거': Color(0xFF4A4A4A),
    '샷시': Color(0xFF4682B4),
    '설비': Color(0xFF3B82F6),
    '금속': Color(0xFF708090),
    '유리': Color(0xFF87CEFA),
    '목공': Color(0xFFDEB887),
    '전기': Color(0xFFFBBF24),
    '에어컨': Color(0xFFF97316),
    '소방': Color(0xFFDC2626),
    '타일': Color(0xFFF0E68C),
    '필름': Color(0xFF8B5CF6),
    '도장': Color(0xFFA7F3D0),
    '도배': Color(0xFFFBCFE8),
    '바닥재': Color(0xFFD2B48C),
    '싱크대': Color(0xFF0D9488),
    '간판': Color(0xFFD946EF),
    '준공청소': Color(0xFFE2E8F0),
  };

  /// 공종 색 변경용 일반 스와치 (길게 누르기)
  static const processColorSwatches = [
    Color(0xFFEF4444),
    Color(0xFFF97316),
    Color(0xFFFBBF24),
    Color(0xFFEAB308),
    Color(0xFF84CC16),
    Color(0xFF22C55E),
    Color(0xFF14B8A6),
    Color(0xFF06B6D4),
    Color(0xFF3B82F6),
    Color(0xFF6366F1),
    Color(0xFF8B5CF6),
    Color(0xFFD946EF),
    Color(0xFFEC4899),
    Color(0xFF78716C),
    Color(0xFF4A4A4A),
    Color(0xFFDEB887),
    Color(0xFFD2B48C),
    Color(0xFFF0E68C),
    Color(0xFFE2E8F0),
    Color(0xFFF5F5F5),
    Color(0xFF0D9488),
    Color(0xFF4682B4),
    Color(0xFF708090),
    Color(0xFF1A1F36),
  ];

  /// @deprecated [SiteColorPalette.forProcess] 사용.
  static Color colorForProcess(String name) =>
      SiteColorPalette.forProcess(name, orderIndex: 0);

  /// 표준색 우선, 사용자 ARGB 오버라이드 우선. 공종 순서는 [orderIndex].
  static Color resolveProcessColor(
    String name, [
    int? colorOverrideArgb,
    int orderIndex = 0,
  ]) {
    return SiteColorPalette.forProcess(
      name,
      orderIndex: orderIndex,
      colorOverrideArgb: colorOverrideArgb,
    );
  }
}
