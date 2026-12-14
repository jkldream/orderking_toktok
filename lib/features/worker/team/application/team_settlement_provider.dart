import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';

export 'package:order_king/features/worker/team/application/team_models.dart';

/// 팀 정산 상태. 데모 팀원 목록은 [Mocks.teamMembers] 한 곳에서 옵니다.
///
/// 정산 손대는 일(팀장 확인·팀원 확인)은 **수락해서 팀원이 된 사람에게만**
/// 적용됩니다. 초대 대기·나감·내보냄은 정산에서 빠집니다.
final teamSettlementProvider =
    StateNotifierProvider<TeamSettlementNotifier, List<TeamMember>>((ref) {
  return TeamSettlementNotifier();
});

class TeamSettlementNotifier extends StateNotifier<List<TeamMember>> {
  TeamSettlementNotifier() : super(List<TeamMember>.from(Mocks.teamMembers));

  bool _isPayable(TeamMember m) =>
      m.membership.isMember && m.stage == PayStage.before;

  /// 팀장 '정산 확인' — 정산 전인 팀원을 모두 '팀원 확인 대기'로.
  void confirmAllLeader() {
    state = [
      for (final m in state)
        _isPayable(m) ? m.copyWith(stage: PayStage.leaderOk) : m,
    ];
  }

  /// 팀장 한 사람 확인
  void confirmLeader(String id) {
    state = [
      for (final m in state)
        (m.id == id && _isPayable(m))
            ? m.copyWith(stage: PayStage.leaderOk)
            : m,
    ];
  }

  /// 팀원 확인 — '팀원 확인 대기'일 때만 완료로.
  void confirmMember(String id) {
    state = [
      for (final m in state)
        (m.id == id && m.membership.isMember && m.stage == PayStage.leaderOk)
            ? m.copyWith(stage: PayStage.memberOk)
            : m,
    ];
  }

  /// 팀장이 내보내기 — 팀원일 때만.
  void removeMember(String id) {
    state = [
      for (final m in state)
        (m.id == id && m.membership.canBeRemoved)
            ? m.copyWith(membership: TeamMembership.removed)
            : m,
    ];
  }

  /// 팀원 본인이 나가기 — 팀원일 때만. (팀원 화면의 '팀 나가기'가 부를 자리)
  void leaveTeam(String id) {
    state = [
      for (final m in state)
        (m.id == id && m.membership.canLeave)
            ? m.copyWith(membership: TeamMembership.left)
            : m,
    ];
  }

  void reset() => state = List<TeamMember>.from(Mocks.teamMembers);
}
