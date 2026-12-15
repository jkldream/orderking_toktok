// 팀 정산 모델 — 데모 데이터는 lib/core/mocks/demo_data.dart 에 있습니다.

/// 팀 정산 2단계 상태
/// before(정산 전) → leaderOk(팀장 확인 · 팀원 확인 대기) → memberOk(확인 완료)
enum PayStage { before, leaderOk, memberOk }

/// 팀 소속 상태 — 정산 상태([PayStage])와는 별개입니다.
///
/// 팀장이 초대장을 보내면 invited(초대 대기)이고,
/// 상대가 수락(오케이)해야 member(팀원)가 됩니다. 초대만으로는 팀원이 아닙니다.
/// 팀원은 언제든 스스로 나갈 수 있고(left), 팀장은 언제든 내보낼 수 있습니다(removed).
enum TeamMembership {
  invited('초대 대기'),
  member('팀원'),
  left('나감'),
  removed('내보냄');

  const TeamMembership(this.label);

  final String label;

  /// 이 사람이 실제 팀원인가 — 정산 합계에 들어가는지는 이 값으로 갈립니다.
  bool get isMember => this == TeamMembership.member;

  /// 팀장이 내보낼 수 있는 상태인가 (초대 대기·나감·내보냄은 대상 아님)
  bool get canBeRemoved => this == TeamMembership.member;

  /// 팀원 본인이 '팀 나가기'를 할 수 있는 상태인가
  bool get canLeave => this == TeamMembership.member;
}

class TeamMember {
  const TeamMember({
    required this.id,
    required this.name,
    required this.trade,
    required this.days,
    required this.poom,
    required this.dailyWage,
    this.stage = PayStage.before,
    this.membership = TeamMembership.member,
    this.leftReason = '',
  });

  final String id;
  final String name;
  final String trade;

  /// 일한 날짜 수
  final int days;

  /// 품수 (1품 = 하루 노임)
  final double poom;

  /// 하루 노임
  final int dailyWage;

  /// 정산 2단계 상태 (팀장 확인 → 팀원 확인)
  final PayStage stage;

  /// 팀 소속 상태 (초대 대기 / 팀원 / 나감 / 내보냄)
  final TeamMembership membership;

  /// 팀을 떠난 까닭 — '본인 탈퇴' / '팀장 내보냄'. (아직 팀에 있으면 빈 값)
  /// (스키마: team_members.left_reason)
  final String leftReason;

  int get amount => (days * poom * dailyWage).round();

  /// 정산 합계에 들어가는 금액 — 수락해서 팀원이 된 사람만.
  int get settledAmount => membership.isMember ? amount : 0;

  TeamMember copyWith({
    PayStage? stage,
    TeamMembership? membership,
    String? leftReason,
  }) =>
      TeamMember(
        id: id,
        name: name,
        trade: trade,
        days: days,
        poom: poom,
        dailyWage: dailyWage,
        stage: stage ?? this.stage,
        membership: membership ?? this.membership,
        leftReason: leftReason ?? this.leftReason,
      );
}

/// 팀장이 '팀원 초대'에서 고를 수 있는 사람.
///
/// 지금은 목업 후보 목록([Mocks.teamInviteCandidates])에서 오고,
/// DB를 붙이면 회원 검색 결과(profiles)가 이 자리에 옵니다.
class TeamInviteCandidate {
  const TeamInviteCandidate({
    required this.id,
    required this.name,
    required this.trade,
    required this.techTier,
    required this.dailyWage,
  });

  final String id;
  final String name;
  final String trade;

  /// 기공 / 준공 / 초공
  final String techTier;

  /// 하루 노임(원) — 팀원이 되면 이 단가로 정산합니다.
  final int dailyWage;
}

/// 나에게 온 팀 초대 — 다른 팀장이 보낸 초대 한 건.
///
/// 팀장 쪽 화면([TeamMember.membership] invited)은 '내가 보낸 초대'이고,
/// 이 모델은 **받는 사람 쪽**입니다. 기술자 모드 '팀' 탭의 [받은 초대]에 뜨고,
/// [수락]하면 그 팀의 팀원이 됩니다. (스키마: team_invitations)
class TeamInvite {
  const TeamInvite({
    required this.id,
    required this.leaderName,
    required this.teamName,
    required this.trade,
    required this.dailyWage,
    required this.sentAt,
    this.status = TeamInviteStatus.waiting,
    this.answeredAt,
    this.leftReason = '',
  });

  final String id;

  /// 초대한 팀장 이름
  final String leaderName;

  /// 그 팀(업체) 이름
  final String teamName;

  final String trade;

  /// 그 팀이 부르는 하루 노임
  final int dailyWage;

  /// 초대장을 받은 시각
  final DateTime sentAt;

  /// 답을 기다리는 중 → 팀원 / 거절함 / 나감
  final TeamInviteStatus status;

  /// 수락·거절한 시각
  final DateTime? answeredAt;

  /// 나간 까닭 — '본인 탈퇴' / '팀장 내보냄'
  final String leftReason;

  bool get isMember => status == TeamInviteStatus.member;

  /// 아직 답하지 않은 초대인가
  bool get isWaiting => status == TeamInviteStatus.waiting;

  TeamInvite copyWith({
    TeamInviteStatus? status,
    DateTime? answeredAt,
    String? leftReason,
  }) =>
      TeamInvite(
        id: id,
        leaderName: leaderName,
        teamName: teamName,
        trade: trade,
        dailyWage: dailyWage,
        sentAt: sentAt,
        status: status ?? this.status,
        answeredAt: answeredAt ?? this.answeredAt,
        leftReason: leftReason ?? this.leftReason,
      );
}

/// 받은 초대의 상태 — [TeamMembership]과 같은 결이지만 받는 사람 쪽 말을 씁니다.
enum TeamInviteStatus {
  waiting('답을 기다리는 중'),
  member('팀원'),
  declined('거절함'),
  left('나감');

  const TeamInviteStatus(this.label);

  final String label;
}
