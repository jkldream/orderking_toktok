import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 워커 `팀` 탭 안의 하위 탭 — 스펙 3.3.
///
/// 예전에는 한 페이지에 정산·초대·달력·단가 수정·공고·나가기·해산이 모두 쌓여
/// 스크롤이 길었습니다 (2026-12-17 구름이 1차 검수 3.4-1).
/// 지금은 세 탭으로 나누고, **팀 월 달력은 페이지 맨 위에 항상** 보입니다
/// (2026-12-18 확정 검수안 4 — 하위 `일정` 탭은 없앴습니다).
enum TeamTab {
  settlement('정산'),
  members('팀원'),
  jobs('공고·초대');

  const TeamTab(this.label);

  final String label;
}

/// 지금 보고 있는 하위 탭. 화면을 떠났다 와도 보던 탭으로 돌아옵니다.
final teamTabProvider = StateProvider<TeamTab>((ref) => TeamTab.settlement);

/// 팀 화면의 보기 주인 — false = 팀장 화면, true = **팀원 화면** (스펙 3.3 공유 비대칭).
///
/// 팀원 화면에서는 팀장 오더 일정을 그대로 보되, 업체에서 받는 단가·총액,
/// 다른 팀원 단가, 업체 담당자 연락처는 가립니다.
final teamMemberViewProvider = StateProvider<bool>((ref) => false);
