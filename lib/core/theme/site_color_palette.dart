import 'package:flutter/material.dart';

/// 현장·공정 UI 색상의 **단일 수정 지점**.
///
/// 팔레트 HEX를 바꿀 때는 이 파일의 [colors]만 수정하면
/// 캘린더 막대, 현장 카드, 공정 간트, 색상 선택 모달에 즉시 반영됩니다.
/// 미리보기: [assets/color_palette_20_preview.html]
abstract final class SiteColorPalette {
  SiteColorPalette._();

  static const paletteLength = 20;

  /// 어두운 화면인지 — [AppColors.use]가 화면 색을 바꿀 때 함께 세팅합니다.
  static bool darkMode = false;

  /// 1~20번 최종 확정 팔레트 (0-based index 0~19)
  static const colors = <Color>[
    Color(0xFF7986CB), // 1
    Color(0xFF4CAF50), // 2
    Color(0xFF83C5BE), // 3
    Color(0xFFE9C46A), // 4
    Color(0xFFC8B6E2), // 5
    Color(0xFF7A9A60), // 6
    Color(0xFFCE93D8), // 7
    Color(0xFF00897B), // 8
    Color(0xFF5C6BC0), // 9
    Color(0xFFB2DFDB), // 10
    Color(0xFFF4A261), // 11
    Color(0xFFB195A7), // 12
    Color(0xFFF4D35E), // 13
    Color(0xFF7A9A60), // 14
    Color(0xFF80CBC4), // 15
    Color(0xFFE06666), // 16
    Color(0xFF2979FF), // 17
    Color(0xFF0097A7), // 18 (#0097B → 6자리 보정)
    Color(0xFFD4A373), // 19
    Color(0xFFFFF176), // 20
  ];

  /// 어두운 화면용 팔레트 (0-based index 0~19).
  ///
  /// [colors]를 다크 네이비(#1A1F36) 쪽으로 45% 섞어 채도·밝기를 낮춘 값입니다.
  /// 어두운 배경에서 눈부시지 않으면서 현장끼리는 구분되게 하려는 것.
  static const colorsDark = <Color>[
    Color(0xFF4E5888), // 1
    Color(0xFF356E44), // 2
    Color(0xFF547A81), // 3
    Color(0xFF8B7A53), // 4
    Color(0xFF7A7295), // 5
    Color(0xFF4F634D), // 6
    Color(0xFF7D5F8F), // 7
    Color(0xFF0C595C), // 8
    Color(0xFF3E4982), // 9
    Color(0xFF6E8991), // 10
    Color(0xFF92674E), // 11
    Color(0xFF6D6074), // 12
    Color(0xFF92824C), // 13
    Color(0xFF4F634D), // 14
    Color(0xFF527E84), // 15
    Color(0xFF874650), // 16
    Color(0xFF2251A5), // 17
    Color(0xFF0C6174), // 18
    Color(0xFF806858), // 19
    Color(0xFF98935A), // 20
  ];

  /// 공종명 → 팔레트 인덱스(0-based, 1~20번 순번 기준).
  static const processPreferredIndex = <String, int>{
    '철거': 5, // 6 #7A9A60
    '샷시': 8, // 9 #5C6BC0
    '설비': 16, // 17 #2979FF
    '금속': 5, // 6 #7A9A60
    '유리': 9, // 10 #B2DFDB
    '목공': 18, // 19 #D4A373
    '전기': 12, // 13 #F4D35E
    '에어컨': 10, // 11 #F4A261
    '소방': 15, // 16 #E06666
    '타일': 12, // 13 #F4D35E
    '필름': 6, // 7 #CE93D8
    '도장': 2, // 3 #83C5BE
    '도배': 4, // 5 #C8B6E2
    '바닥재': 18, // 19 #D4A373
    '싱크대': 7, // 8 #00897B
    '간판': 6, // 7 #CE93D8
    '준공청소': 9, // 10 #B2DFDB
  };

  static List<Color> get activeColors => darkMode ? colorsDark : colors;

  static Color at(int index) =>
      activeColors[normalizeIndex(index)];

  static int normalizeIndex(int index) =>
      index % paletteLength;

  /// 현장 생성: 같은 달 startDate 기준 순차 (랜덤 금지, 매월 0부터)
  static int nextSiteColorIndex(int sitesInSameMonth) =>
      sitesInSameMonth % paletteLength;

  /// 공정: 우선 매칭 → 없으면 orderIndex 순차
  static int processColorIndex(
    String processName, {
    required int orderIndex,
  }) {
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
}
