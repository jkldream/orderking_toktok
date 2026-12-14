import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';

export 'package:order_king/features/worker/team/application/team_models.dart';

/// 팀 정산 상태. 데모 팀원 목록은 [Mocks.teamMembers] 한 곳에서 옵니다.
final teamSettlementProvider =
    StateNotifierProvider<TeamSettlementNotifier, List<TeamMember>>((ref) {
  return TeamSettlementNotifier();
});

class TeamSettlementNotifier extends StateNotifier<List<TeamMember>> {
  TeamSettlementNotifier() : super(List<TeamMember>.from(Mocks.teamMembers));

  /// 팀장 '정산 확인' — 정산 전인 팀원을 모두 '팀원 확인 대기'로.
  void confirmAllLeader() {
    state = [
      for (final m in state)
        m.stage == PayStage.before ? m.copyWith(stage: PayStage.leaderOk) : m,
    ];
  }

  /// 팀장 한 사람 확인
  void confirmLeader(String id) {
    state = [
      for (final m in state)
        (m.id == id && m.stage == PayStage.before)
            ? m.copyWith(stage: PayStage.leaderOk)
            : m,
    ];
  }

  /// 팀원 확인 — '팀원 확인 대기'일 때만 완료로.
  void confirmMember(String id) {
    state = [
      for (final m in state)
        (m.id == id && m.stage == PayStage.leaderOk)
            ? m.copyWith(stage: PayStage.memberOk)
            : m,
    ];
  }

  void reset() => state = List<TeamMember>.from(Mocks.teamMembers);
}
