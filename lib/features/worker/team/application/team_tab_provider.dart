import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 기술자 `팀` 탭 안의 하위 탭 — 스펙 3.3.
///
/// 예전에는 한 페이지에 정산·초대·달력·단가 수정·공고·나가기·해산이 모두 쌓여
/// 스크롤이 길었습니다 (2026-12-17 구름이 1차 검수 3.4-1).
/// 지금은 네 탭으로 나눠 스크롤 없이 각 기능에 바로 닿습니다.
enum TeamTab {
  settlement('정산'),
  members('팀원'),
  schedule('일정'),
  jobs('공고·초대');

  const TeamTab(this.label);

  final String label;
}

/// 지금 보고 있는 하위 탭. 화면을 떠났다 와도 보던 탭으로 돌아옵니다.
final teamTabProvider = StateProvider<TeamTab>((ref) => TeamTab.settlement);
