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

/// 팀장 월 달력이 보고 있는 달(1일 기준).
///
/// 팀 달력에서 달을 넘기면 **정산 탭·팀원 탭의 배정 일수·총 지급액도 같은 달 기준**으로
/// 바뀌어야 해서 달을 화면 밖(프로바이더)에 둡니다 (2026-12-19 통일).
final teamCalendarMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month);
});

// 팀장/팀원 수동 전환(`teamMemberViewProvider`)은 2026-12-19 확정으로 없앴습니다 —
// 팀 탭은 내 팀 상태(`workerTeamRoleProvider`, user_id == team_leader_id 비교)에
// 따라 팀장·팀원·미소속 화면을 스스로 가릅니다 (team_role_provider.dart).
