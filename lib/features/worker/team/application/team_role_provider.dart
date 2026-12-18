import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';

/// **내 팀 상태(역할)** — 팀 탭은 이 값 하나로 화면을 바로 가릅니다.
///
/// 스펙 0.3 2단 캐싱의 '수첩' 기준 그대로입니다:
/// - `user_id == team_leader_id` → **팀장**
/// - `team_leader_id`가 비어 있음 → **팀 미소속** (팀장 화면을 열지 않음)
/// - `team_leader_id`가 나와 다름 → **팀원**
///
/// 팀 메뉴를 처음 열 때 한 번 읽어 둔 `team_leader_id`만 비교하므로 화면을
/// 그리기 전에 DB를 다시 묻지 않습니다 (2026-12-19 팀장 확정 — 팀장/팀원
/// 수동 전환 토글을 없애고 상태에 따라 자동 분기).
enum WorkerTeamRole {
  none('팀 미소속'),
  leader('팀장'),
  member('팀원');

  const WorkerTeamRole(this.label);

  final String label;
}

/// `user_id == team_leader_id` 비교 한 번 — 스펙 0.3.
WorkerTeamRole resolveWorkerTeamRole({
  required String userId,
  required String? teamLeaderId,
}) {
  if (teamLeaderId == null || teamLeaderId.isEmpty) return WorkerTeamRole.none;
  return userId == teamLeaderId ? WorkerTeamRole.leader : WorkerTeamRole.member;
}

/// 목업 체험용 대표 팀장 이름 — `My` 페이지 '내 팀 상태 바꿔 보기'에서 팀원 화면을 볼 때 씁니다.
const String kMockMemberLeaderName = '한빛소장';

/// **내 팀장 id 캐시(목업)** — 데모에서는 `봉담 목수팀`의 팀장이 나(봉담 목수)라
/// 처음 값이 내 닉네임이고, 그래서 팀 탭에 팀장 화면이 바로 뜹니다.
///
/// 실제 연결 뒤에는 로그인 세션의 `user_id`로 `users.team_leader_id`를 한 번
/// 읽어 여기에 두고, 로그아웃하면 비웁니다 (스펙 0.3 — 메모리 캐시).
/// 팀 만들기 → 내 닉네임, 초대 수락 → 그 팀장 닉네임, 팀 해산·팀 나가기 → null.
class TeamRoleNotifier extends StateNotifier<String?> {
  TeamRoleNotifier(this._ref) : super(Mocks.myProfile.nickname);

  final Ref _ref;

  /// 팀 만들기 — 내가 팀장이 됩니다 (`user_id == team_leader_id`).
  void becomeLeader() => state = Mocks.myProfile.nickname;

  /// 받은 초대 수락 — 그 팀의 팀원이 됩니다 (`user_id != team_leader_id`).
  void becomeMember(String leaderName) => state = leaderName;

  /// 팀 해산·팀 나가기 — 팀 미소속이 됩니다 (`team_leader_id` 비움).
  void leaveTeam() => state = null;

  /// 검수용 — 내 팀 상태를 바꿔 봅니다 (`My` 페이지 맨 아래 자리).
  ///
  /// 팀 탭 자체에는 수동 전환 토글이 없고, 이 한 곳에서만 세 상태를 확인합니다.
  void mockSet(WorkerTeamRole role) {
    switch (role) {
      case WorkerTeamRole.leader:
        state = Mocks.myProfile.nickname;
      case WorkerTeamRole.member:
        state = kMockMemberLeaderName;
      case WorkerTeamRole.none:
        // 미소속을 고르면 받은 초대 중 '팀원'으로 남아 있던 것도 정리합니다 —
        // 한 번에 1팀에만 소속이라 초대를 다시 받을 수 있게.
        final invites = _ref.read(teamInvitesProvider.notifier);
        for (final invite in [..._ref.read(teamInvitesProvider)]) {
          if (invite.isMember) invites.leave(invite.id);
        }
        state = null;
    }
  }
}

final cachedTeamLeaderIdProvider =
    StateNotifierProvider<TeamRoleNotifier, String?>(
      (ref) => TeamRoleNotifier(ref),
    );

/// 지금 나의 팀 상태 — 팀 탭·팀 구인구직이 맨 먼저 보는 값.
final workerTeamRoleProvider = Provider<WorkerTeamRole>((ref) {
  final leaderId = ref.watch(cachedTeamLeaderIdProvider);
  return resolveWorkerTeamRole(
    userId: Mocks.myProfile.nickname,
    teamLeaderId: leaderId,
  );
});
