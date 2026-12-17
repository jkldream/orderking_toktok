import 'package:flutter/material.dart';

/// 현장·공종 UI 색상의 **단일 수정 지점**.
///
/// 팔레트 HEX를 바꿀 때는 이 파일의 [colors]만 수정하면
/// 캘린더 막대, 현장 카드, 공종 간트, 색상 선택 모달에 즉시 반영됩니다.
/// 미리보기: [assets/color_palette_20_preview.html]
abstract final class SiteColorPalette {
  SiteColorPalette._();

  static const paletteLength = 20;

  /// 어두운 화면인지 — [AppColors.use]가 화면 색을 바꿀 때 함께 세팅합니다.
  static bool darkMode = false;

  /// 1~20번 최종 팔레트 (0-based index 0~19)
  ///
  /// 2026-12-17 구름이 추가 검수: **파스텔 톤 20색**. 예전에는 진한 원색
  /// (#2979FF·#4CAF50·#00897B 등)이 섞기어 어두운 화면에서 현장 색이 눈에 거슬렸습니다.
  /// 색 순번은 스펙 4.2.2 그대로 **0~19(20색)**이고, 값만 파스텔로 바꿨습니다.
  static const colors = <Color>[
    Color(0xFFA5B4FC), // 1 연보라파랑
    Color(0xFFB39DDB), // 2 보라
    Color(0xFFCE93D8), // 3 연보라
    Color(0xFFF48FB1), // 4 분홍
    Color(0xFFFFAB91), // 5 코랄
    Color(0xFFFFCC80), // 6 살구
    Color(0xFFFFE082), // 7 겨자
    Color(0xFFFFF59D), // 8 레몬
    Color(0xFFE6EE9C), // 9 라임
    Color(0xFFC5E1A5), // 10 연두
    Color(0xFFA5D6A7), // 11 녹색
    Color(0xFF80CBC4), // 12 청록
    Color(0xFF80DEEA), // 13 하늘청록
    Color(0xFF90CAF9), // 14 하늘
    Color(0xFF9FA8DA), // 15 남색
    Color(0xFFB0BEC5), // 16 회청
    Color(0xFFBCAAA4), // 17 모래회색
    Color(0xFFE9C46A), // 18 샌드골드
    Color(0xFFC8B6E2), // 19 라벤더
    Color(0xFFD4A373), // 20 탠
  ];

  /// 어두운 화면용 팔레트 (0-based index 0~19).
  ///
  /// [colors]를 다크 네이비(#1A1F36) 쪽으로 28% 섞어 채도·밝기를 낮춘 값입니다.
  /// 파스텔을 어두운 배경에 그대로 쓰면 눈부시므로, 색상은 유지하고 톤만 가라앉혔습니다.
  static const colorsDark = <Color>[
    Color(0xFF7E8AC5), // 1
    Color(0xFF887AAD), // 2
    Color(0xFF9C73AB), // 3
    Color(0xFFB7708F), // 4
    Color(0xFFBF8478), // 5
    Color(0xFFBF9C6B), // 6
    Color(0xFFBFAA6D), // 7
    Color(0xFFBFB980), // 8
    Color(0xFFADB47F), // 9
    Color(0xFF95AB86), // 10
    Color(0xFF7EA387), // 11
    Color(0xFF639B9C), // 12
    Color(0xFF63A9B8), // 13
    Color(0xFF6F9AC2), // 14
    Color(0xFF7A82AC), // 15
    Color(0xFF86919D), // 16
    Color(0xFF8F8385), // 17
    Color(0xFFAF965B), // 18
    Color(0xFF978CB2), // 19
    Color(0xFFA07E62), // 20
  ];

  /// 공종명 → 팔레트 인덱스(0-based, 1~20번 순번 기준).
  /// (파스텔 팔레트로 바꾸면서 공종별 색도 색상환 순서대로 다시 맞췄습니다)
  static const processPreferredIndex = <String, int>{
    '철거': 16, // 17 모래회색
    '샷시': 13, // 14 하늘
    '설비': 14, // 15 남색
    '금속': 15, // 16 회청
    '유리': 12, // 13 하늘청록
    '목공': 18, // 19 라벤더
    '전기': 7, // 8 레몬
    '에어컨': 13, // 14 하늘
    '소방': 4, // 5 코랄
    '타일': 17, // 18 샌드골드
    '필름': 2, // 3 연보라
    '도장': 11, // 12 청록
    '도배': 9, // 10 연두
    '바닥재': 19, // 20 탠
    '싱크대': 5, // 6 살구
    '간판': 3, // 4 분홍
    '준공청소': 15, // 16 회청
  };

  static List<Color> get activeColors => darkMode ? colorsDark : colors;

  static Color at(int index) => activeColors[normalizeIndex(index)];

  static int normalizeIndex(int index) => index % paletteLength;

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

  /// HEX 문자열 (미리보기·디버그용)
  static String hexAt(int index) {
    final value = at(index).toARGB32();
    return '#${(value & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  /// 파스텔 톤인가 — 밝고(명도 0.65 이상) 채도가 과하지 않은 색 (구름이 추가 검수 14).
  /// 색상 선택 모달과 테스트가 같은 기준을 쓰도록 여기서만 판단합니다.
  static bool isPastelTone(Color color) {
    final hsl = HSLColor.fromColor(color);
    return hsl.lightness >= 0.65 && hsl.saturation <= 0.9;
  }

  /// 팔레트 안의 파스텔 색 개수
  static int get pastelCount => colors.where(isPastelTone).length;
}
