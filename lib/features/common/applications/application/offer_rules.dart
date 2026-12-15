/// 체결 제안을 몇 명에게 보낼지에 대한 규칙 — 화면과 테스트가 같은 값을 씁니다.
///
/// 형님이 정한 방식: 정원의 **1.5배수**까지 보내 두고, 자리가 남아 있는 동안
/// 먼저 수락한 사람부터 확정합니다. 넘겨도 막지는 않고 한 줄만 알립니다.
library;

/// 정원 [headcount]명일 때 권장하는 제안 인원 (1.5배수, 올림) — 2명이면 3명.
int offerTargetCount(int headcount) {
  if (headcount <= 0) return 0;
  return (headcount * 1.5).ceil();
}

/// 1.5배수를 넘겼을 때 띄우는 한 줄. 넘지 않았으면 null.
///
/// 예) 모집 2명에 3명을 고르면 '모집 2명인데 3명에게 보냅니다 · …'.
/// 막지는 않습니다 — 현장 사정을 아는 것은 업체입니다.
String? offerVolumeWarning({required int headcount, required int selected}) {
  if (headcount <= 0 || selected <= headcount) return null;
  if (selected < offerTargetCount(headcount)) return null;
  return '모집 $headcount명인데 $selected명에게 보냅니다 · 정원이 차면 나머지는 만료됩니다';
}
