import 'package:flutter/material.dart';

/// 현장·공종 UI 색상의 **단일 수정 지점**.
///
/// 팔레트 HEX를 바꿀 때는 이 파일만 수정하면
/// 캘린더 막대, 현장 카드, 공종 간트, 색상 선택 모달에 즉시 반영됩니다.
/// 미리보기: [assets/color_palette_15_preview.html]
abstract final class SiteColorPalette {
  SiteColorPalette._();

  static const paletteLength = 15;

  /// 어두운 화면인지 — [AppColors.use]가 화면 색을 바꿀 때 함께 세팅합니다.
  /// 최종 15색 팔레트(연한 파스텔 배경 + 진한 글자)는 밝게/어둡게에서 같은 값을 씁니다.
  static bool darkMode = false;

  /// **파스텔 최종 15색 팔레트** (0-based index 0~14, 스펙 1.15 v1.12.1 확정).
  ///
  /// 원칙: 연한 파스텔 **배경** + 같은 계열 **진한 글자**([inks], 흰 글자 없음,
  /// 대비 8.0:1 이상). 2026-12-18 팀장·구름이·피클 확정.
  static const colors = <Color>[
    Color(0xFFFFE4E6), // 01 로즈
    Color(0xFFE0F2FE), // 02 스카이
    Color(0xFFDCFCE7), // 03 민트그린
    Color(0xFFEAE6FF), // 04 라벤더
    Color(0xFFFFEDD5), // 05 코랄
    Color(0xFFCCFBF1), // 06 틸
    Color(0xFFFCE7F3), // 07 핑크
    Color(0xFFECFCCB), // 08 라임
    Color(0xFFFFE8DF), // 09 피치
    Color(0xFFD1FAE5), // 10 에메랄드
    Color(0xFFFEF9C3), // 11 머스타드
    Color(0xFFDBEAFE), // 12 블루
    Color(0xFFF5EFE6), // 13 모래샌드
    Color(0xFFCFFAFE), // 14 시안
    Color(0xFFE2E8F0), // 15 슬레이트
  ];

  /// 같은 계열 **진한 글자**색 (0-based index 0~14) — [colors] 와 짝을 이룹니다.
  static const inks = <Color>[
    Color(0xFF881337), // 01 로즈
    Color(0xFF0C4A6E), // 02 스카이
    Color(0xFF14532D), // 03 민트그린
    Color(0xFF3B277A), // 04 라벤더
    Color(0xFF7C2D12), // 05 코랄
    Color(0xFF134E4A), // 06 틸
    Color(0xFF831843), // 07 핑크
    Color(0xFF365314), // 08 라임
    Color(0xFF7F2315), // 09 피치
    Color(0xFF064E3B), // 10 에메랄드
    Color(0xFF713F12), // 11 머스타드
    Color(0xFF1E3A8A), // 12 블루
    Color(0xFF4A3728), // 13 모래샌드
    Color(0xFF164E63), // 14 시안
    Color(0xFF1E293B), // 15 슬레이트
  ];

  /// 공종명 → 팔레트 인덱스(0-based, 01~15번 순번 기준).
  static const processPreferredIndex = <String, int>{
    '철거': 14, // 15 슬레이트
    '샷시': 11, // 12 블루
    '설비': 13, // 14 시안
    '금속': 12, // 13 모래샌드
    '유리': 1, // 02 스카이
    '목공': 8, // 09 피치
    '전기': 10, // 11 머스타드
    '에어컨': 2, // 03 민트그린
    '소방': 4, // 05 코랄
    '타일': 3, // 04 라벤더
    '필름': 6, // 07 핑크
    '도장': 5, // 06 틸
    '도배': 7, // 08 라임
    '바닥재': 0, // 01 로즈
    '싱크대': 9, // 10 에메랄드
    '간판': 6, // 07 핑크
    '준공청소': 14, // 15 슬레이트
  };

  static List<Color> get activeColors => colors;

  /// 배경색 — 파스텔 [colors] (0~14 순환)
  static Color at(int index) => colors[normalizeIndex(index)];

  /// 같은 계열 진한 글자색 — [inks] (0~14 순환, 흰 글자 없음)
  static Color inkAt(int index) => inks[normalizeIndex(index)];

  /// 팔레트 색 위에 올릴 글자색 — 같은 순번의 진한 [inks].
  /// 팔레트에 없는 사용자 지정 색이면 밝기에 따라 진한/밝은 글자를 고릅니다.
  static Color inkFor(Color color) {
    final argb = color.toARGB32();
    for (var i = 0; i < colors.length; i++) {
      if (colors[i].toARGB32() == argb) return inks[i];
    }
    return color.computeLuminance() > 0.45
        ? const Color(0xFF1A1F36)
        : const Color(0xFFFFFFFF);
  }

  static int normalizeIndex(int index) {
    final n = index % paletteLength;
    return n < 0 ? n + paletteLength : n;
  }

  /// 현장 생성: 같은 달 startDate 기준 순차 (랜덤 금지, 매월 0부터)
  static int nextSiteColorIndex(int sitesInSameMonth) =>
      sitesInSameMonth % paletteLength;

  /// 공종: 우선 매칭 → 없으면 orderIndex 순차
  static int processColorIndex(String processName, {required int orderIndex}) {
    final preferred = processPreferredIndex[processName];
    if (preferred != null) return normalizeIndex(preferred);
    return normalizeIndex(orderIndex);
  }

  static Color forProcess(
    String processName, {
    required int orderIndex,
    int? colorOverrideArgb,
  }) {
    if (colorOverrideArgb != null) {
      return Color(colorOverrideArgb);
    }
    return at(processColorIndex(processName, orderIndex: orderIndex));
  }

  /// HEX 문자열 (미리보기·디버그용) — 배경색
  static String hexAt(int index) {
    final value = at(index).toARGB32();
    return '#${(value & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  /// HEX 문자열 (미리보기·디버그용) — 같은 계열 진한 글자색
  static String inkHexAt(int index) {
    final value = inkAt(index).toARGB32();
    return '#${(value & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  /// 파스텔 톤인가 — 밝고(명도 0.8 이상) 과하게 어둡지 않은 색.
  /// 최종 15색은 모두 이 기준을 만족합니다.
  static bool isPastelTone(Color color) {
    final hsl = HSLColor.fromColor(color);
    return hsl.lightness >= 0.8;
  }

  /// 팔레트 안의 파스텔 색 개수
  static int get pastelCount => colors.where(isPastelTone).length;
}
