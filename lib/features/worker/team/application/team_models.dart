// 팀 정산 모델 — 데모 데이터는 lib/core/mocks/demo_data.dart 에 있습니다.
import 'package:order_king/features/common/applications/application/application_models.dart'
    show UnpaidClaimState;

/// 팀 정산 2단계 상태
/// before(정산 전) → leaderOk(팀장 확인 · 팀원 확인 대기) → memberOk(확인 완료)
///
/// 한쪽만 확인하고 상대가 **3일 무응답이면 자동 확인 완료**입니다
/// (스펙 1.4·3.3 — 2026-12-18 개정: 기존 7일 폐기, 개인·팀장·팀원 모두 3일 통일).
enum PayStage { before, leaderOk, memberOk }

/// 팀원 확인을 기다리는 기한 — 팀장 확인 시각 + **3일** (스펙 3.3, 2026-12-18 개정)
const Duration kTeamAutoConfirmAfter = Duration(days: 3);

/// 팀원이 팀장에게 받을 돈의 **미입금 이의 제기 유예** — 3일 (스펙 1.4·3.3)
///
/// 이의를 제기해도 바로 `미지불`이 아니라, 팀장에게만 알림이 가고 3일 동안 풀 기회를 줍니다.
const Duration kTeamUnpaidClaimGrace = Duration(days: 3);

/// 팀 초대 유효 기한 — 보낸 시각 + 7일 (스펙 3.3)
const Duration kTeamInviteExpiry = Duration(days: 7);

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
    this.techTier = '',
    this.memberColorIndex = 0,
    this.stage = PayStage.before,
    this.membership = TeamMembership.member,
    this.leftReason = '',
    this.leaderConfirmedAt,
    this.autoConfirmed = false,
    this.unpaidClaimAt,
  });

  final String id;
  final String name;
  final String trade;

  /// 기술 등급 (초공/준공/기공) — 업체에 보이는 팀 카드에 이름·등급만 노출됩니다.
  final String techTier;

  /// 팀 달력에서 쓰는 **고유 색상** 순번 (0~19, 스펙 3.3).
  /// 팀원마다 한 번 정해지면 그 색으로 달력에 칠해집니다 — 바꾸면 기록이 남습니다.
  final int memberColorIndex;

  /// 일한 날짜 수
  final int days;

  /// 품수 (1품 = 하루 노임)
  final double poom;

  /// 하루 노임 — **팀 내부 일당**이라 업체에는 보이지 않습니다.
  final int dailyWage;

  /// 정산 2단계 상태 (팀장 확인 → 팀원 확인)
  final PayStage stage;

  /// 팀 소속 상태 (초대 대기 / 팀원 / 나감 / 내보냄)
  final TeamMembership membership;

  /// 팀을 떠난 까닭 — '본인 탈퇴' / '팀장 내보냄'. (아직 팀에 있으면 빈 값)
  /// (스키마: team_members.left_reason)
  final String leftReason;

  /// 팀장 '정산 확인'을 누른 시각 — 3일 자동 완료 기한의 시작입니다.
  final DateTime? leaderConfirmedAt;

  /// 3일이 지나 자동으로 확인 완료가 되었는가
  final bool autoConfirmed;

  /// 팀원이 누른 **미입금 이의 제기 시각** — 3일 유예 뒤에도 미해결이면 미지불 (스펙 3.3).
  final DateTime? unpaidClaimAt;

  int get amount => (days * poom * dailyWage).round();

  /// 정산 합계에 들어가는 금액 — 수락해서 팀원이 된 사람만.
  int get settledAmount => membership.isMember ? amount : 0;

  /// 3일 뒤 자동 확인 완료 시각 (팀장 확인 전이면 null)
  DateTime? get autoConfirmAt =>
      leaderConfirmedAt?.add(kTeamAutoConfirmAfter);

  /// 미입금 이의 제기의 세 상태 — 개인 정산과 같은 규칙 (스펙 1.4·3.3)
  ///
  /// 이의 제기 전에는 `none`, 3일 유예 안에는 `grace`(미지불 표시 없음),
  /// 유예가 지나도 풀리지 않으면 `confirmed`(미지불).
  UnpaidClaimState unpaidClaimStateOn(DateTime now) {
    if (stage != PayStage.leaderOk && stage != PayStage.memberOk) {
      return UnpaidClaimState.none;
    }
    final claimAt = unpaidClaimAt;
    if (claimAt == null) return UnpaidClaimState.none;
    return now.isBefore(claimAt.add(kTeamUnpaidClaimGrace))
        ? UnpaidClaimState.grace
        : UnpaidClaimState.confirmed;
  }

  /// 이의를 제기할 수 있나 — 팀장 확인 뒤(팀원 확인 대기)이고 이의가 없을 때
  bool canClaimUnpaid(DateTime now) =>
      membership.isMember &&
      stage == PayStage.leaderOk &&
      unpaidClaimAt == null;

  /// 유예에 남은 날 (올림)
  int unpaidGraceDaysLeft(DateTime now) {
    final claimAt = unpaidClaimAt;
    if (claimAt == null) return 0;
    final end = claimAt.add(kTeamUnpaidClaimGrace);
    if (!end.isAfter(now)) return 0;
    return (end.difference(now).inHours / 24).ceil();
  }

  /// 자동 완료까지 남은 날 (이미 지났거나 확인 전이면 0)
  int daysUntilAutoConfirm(DateTime now) {
    final due = autoConfirmAt;
    if (due == null || !due.isAfter(now)) return 0;
    final hours = due.difference(now).inHours;
    return (hours / 24).ceil();
  }

  TeamMember copyWith({
    String? techTier,
    int? memberColorIndex,
    int? dailyWage,
    PayStage? stage,
    TeamMembership? membership,
    String? leftReason,
    DateTime? leaderConfirmedAt,
    bool clearLeaderConfirmedAt = false,
    bool? autoConfirmed,
    DateTime? unpaidClaimAt,
    bool clearUnpaidClaim = false,
  }) => TeamMember(
    id: id,
    name: name,
    trade: trade,
    techTier: techTier ?? this.techTier,
    memberColorIndex: memberColorIndex ?? this.memberColorIndex,
    days: days,
    poom: poom,
    dailyWage: dailyWage ?? this.dailyWage,
    stage: stage ?? this.stage,
    membership: membership ?? this.membership,
    leftReason: leftReason ?? this.leftReason,
    leaderConfirmedAt: clearLeaderConfirmedAt
        ? null
        : (leaderConfirmedAt ?? this.leaderConfirmedAt),
    autoConfirmed: autoConfirmed ?? this.autoConfirmed,
    unpaidClaimAt: clearUnpaidClaim
        ? null
        : (unpaidClaimAt ?? this.unpaidClaimAt),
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
    this.phone = '',
  });

  final String id;
  final String name;
  final String trade;

  /// 기공 / 준공 / 초공
  final String techTier;

  /// 하루 노임(원) — 팀원이 되면 이 단가로 정산합니다.
  final int dailyWage;

  /// 연락처 — 팀 초대는 이름만 쓰고, 기술자 인맥에서 부를 때 전화에 씁니다.
  final String phone;
}

/// 나에게 온 팀 초대 — 다른 팀장이 보낸 초대 한 건.
///
/// 팀장 쪽 화면([TeamMember.membership] invited)은 '내가 보낸 초대'이고,
/// 이 모델은 **받는 사람 쪽**입니다. 기술자 모드 '팀' 탭의 [받은 초대]에 뜨고,
/// [수락]하면 그 팀의 팀원이 됩니다. (스키마: team_invitations)
///
/// 초대는 **7일 뒤 만료**되고(스펙 3.3), 수락한 팀원은 **한 번에 1팀에만**
/// 소속될 수 있습니다.
class TeamInvite {
  const TeamInvite({
    required this.id,
    required this.leaderName,
    required this.teamName,
    required this.trade,
    required this.dailyWage,
    required this.sentAt,
    this.techTier = '',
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

  /// 기술 등급 — 팀 초대 카드에 함께 보여 줍니다.
  final String techTier;

  /// 그 팀이 부르는 하루 노임
  final int dailyWage;

  /// 초대장을 받은 시각
  final DateTime sentAt;

  /// 답을 기다리는 중 → 팀원 / 거절함 / 나감 / 만료됨
  final TeamInviteStatus status;

  /// 수락·거절한 시각
  final DateTime? answeredAt;

  /// 나간 까닭 — '본인 탈퇴' / '팀장 내보냄'
  final String leftReason;

  bool get isMember => status == TeamInviteStatus.member;

  /// 아직 답하지 않은 초대인가
  bool get isWaiting => status == TeamInviteStatus.waiting;

  /// 초대 만료 시각 — 보낸 시각 + 7일 (스펙 3.3)
  DateTime get expiresAt => sentAt.add(kTeamInviteExpiry);

  /// [now] 기준으로 7일이 지났는가
  bool isExpiredAt(DateTime now) => !now.isBefore(expiresAt);

  /// 만료까지 남은 날 (지났으면 0)
  int daysUntilExpiry(DateTime now) {
    if (isExpiredAt(now)) return 0;
    final hours = expiresAt.difference(now).inHours;
    return (hours / 24).ceil();
  }

  TeamInvite copyWith({
    String? techTier,
    TeamInviteStatus? status,
    DateTime? answeredAt,
    String? leftReason,
  }) => TeamInvite(
    id: id,
    leaderName: leaderName,
    teamName: teamName,
    trade: trade,
    techTier: techTier ?? this.techTier,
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
  left('나감'),
  expired('만료됨');

  const TeamInviteStatus(this.label);

  final String label;
}

/// 팀 자체의 정보 — 팀 이름·팀장·무료 기한·해산/위임 상태.
///
/// 스펙 1.11(확정): 팀 기능 포함 v1 전원 무료. 화면에 **"오픈 이벤트 무료 이용 중"**을
/// 표기하고, 유료 전환에 대비해 기한 필드(`freeUntil` / `premiumExpiresAt`)를
/// 미리 확보해 둡니다 (v1은 값이 비어 있어도 무료).
class TeamInfo {
  const TeamInfo({
    required this.name,
    required this.leaderName,
    required this.createdAt,
    this.freeUntil,
    this.premiumExpiresAt,
    this.disbanded = false,
    this.disbandedAt,
    this.delegatedTo = '',
  });

  final String name;
  final String leaderName;
  final DateTime createdAt;

  /// 유료 전환 대비 기한 필드 (스펙 1.11) — v1은 무료라 비어 있습니다.
  final DateTime? freeUntil;
  final DateTime? premiumExpiresAt;

  /// 팀 해산 여부 (스펙 3.3 `teams.is_active`·`disbanded_at`)
  final bool disbanded;
  final DateTime? disbandedAt;

  /// 팀장 위임으로 새 팀장이 된 팀원 이름 (위임 전이면 빈 값)
  final String delegatedTo;

  bool get isActive => !disbanded;

  String get currentLeader => delegatedTo.isEmpty ? leaderName : delegatedTo;

  TeamInfo copyWith({
    String? name,
    String? leaderName,
    DateTime? createdAt,
    DateTime? freeUntil,
    DateTime? premiumExpiresAt,
    bool? disbanded,
    DateTime? disbandedAt,
    String? delegatedTo,
  }) => TeamInfo(
    name: name ?? this.name,
    leaderName: leaderName ?? this.leaderName,
    createdAt: createdAt ?? this.createdAt,
    freeUntil: freeUntil ?? this.freeUntil,
    premiumExpiresAt: premiumExpiresAt ?? this.premiumExpiresAt,
    disbanded: disbanded ?? this.disbanded,
    disbandedAt: disbandedAt ?? this.disbandedAt,
    delegatedTo: delegatedTo ?? this.delegatedTo,
  );
}

/// 팀장 대시보드의 스탬프 발자취 한 줄 (`team_member_events`, 스펙 3.3)
class TeamActivity {
  const TeamActivity({
    required this.id,
    required this.at,
    required this.summary,
    this.memberId = '',
    this.kind = TeamActivityKind.note,
  });

  final String id;
  final DateTime at;
  final String summary;
  final String memberId;
  final TeamActivityKind kind;
}

enum TeamActivityKind {
  join('합류'),
  wage('일당'),
  color('색상'),
  placement('배치'),
  replacement('교체'),
  settlement('정산'),
  note('기록');

  const TeamActivityKind(this.label);

  final String label;
}

/// 팀장 월 달력의 하루 배정 — 어느 현장에 누가 들어가는가.
///
/// 스키마로 옮기면 `contracts(contract_type=TEAM_MEMBER)` + `contract_days`입니다.
class TeamAssignment {
  const TeamAssignment({
    required this.id,
    required this.jobId,
    required this.siteName,
    required this.date,
    required this.memberId,
    required this.siteColorIndex,
    this.isMercenary = false,
    this.mercenaryName = '',
    this.isDraft = false,
  });

  final String id;
  final String jobId;
  final String siteName;
  final DateTime date;

  /// 배정된 팀원 id — 용병이면 빈 값
  final String memberId;

  /// 현장 색 순번 (현장별 보기에서 씁니다)
  final int siteColorIndex;

  /// 용병(일반 구인)으로 교체·투입된 날인가 — 일반 계약과 같은 로직, 구분 표시만
  final bool isMercenary;
  final String mercenaryName;

  /// 임시 저장된 배치인가 — 알림 없음·기술자 달력에 안 깔립니다
  /// (확정 알림을 눌러야 팀원 달력·팀 정산에 들어갑니다 — 스펙 3.3).
  final bool isDraft;

  DateTime get day => DateTime(date.year, date.month, date.day);

  TeamAssignment copyWith({
    String? memberId,
    bool? isMercenary,
    String? mercenaryName,
    bool? isDraft,
  }) => TeamAssignment(
    id: id,
    jobId: jobId,
    siteName: siteName,
    date: date,
    memberId: memberId ?? this.memberId,
    siteColorIndex: siteColorIndex,
    isMercenary: isMercenary ?? this.isMercenary,
    mercenaryName: mercenaryName ?? this.mercenaryName,
    isDraft: isDraft ?? this.isDraft,
  );
}

/// 팀 계약 — 팀 공고에 체결되어 진행 중인 팀 현장 (스펙 3.3 `contracts.contract_type=TEAM`).
class TeamContract {
  const TeamContract({
    required this.id,
    required this.siteName,
    required this.trade,
    required this.employerName,
    required this.startDate,
    required this.endDate,
    required this.headcount,
    required this.dailyWage,
    this.siteColorIndex = 0,
    this.placementConfirmed = false,
    this.leaderName = '',
    this.gradeHeadcounts = const <String, int>{},
    this.siteId = '',
  });

  final String id;

  /// 업체 화면의 현장 id (`order_projects.id`). 있으면 업체 인력배치·현장 카드가
  /// 이 계약을 찾아 **팀장·등급별 인원수**를 같은 숫자로 보여 줍니다 (스펙 3.3).
  final String siteId;

  final String siteName;
  final String trade;
  final String employerName;
  final DateTime startDate;
  final DateTime endDate;
  final int headcount;
  final int dailyWage;
  final int siteColorIndex;

  /// 팀장이 팀원 배치를 확정했는가 — 확정 전에는 업체에 팀(팀장·인원수)만 보입니다.
  final bool placementConfirmed;

  /// 팀장 닉네임 — 업체에게 보이는 **유일한 이름** (스펙 3.3)
  final String leaderName;

  /// 계약 때 약속한 **등급별 인원수** — `{'기공': 2, '준공': 1, '초공': 1}`.
  /// 업체 카드는 이 값만 보여 주고 팀원 명단은 열지 않습니다.
  final Map<String, int> gradeHeadcounts;

  bool isOngoingOn(DateTime today) {
    final t = DateTime(today.year, today.month, today.day);
    final s = DateTime(startDate.year, startDate.month, startDate.day);
    final e = DateTime(endDate.year, endDate.month, endDate.day);
    return !t.isBefore(s) && !t.isAfter(e);
  }

  TeamContract copyWith({bool? placementConfirmed}) => TeamContract(
    id: id,
    siteName: siteName,
    trade: trade,
    employerName: employerName,
    startDate: startDate,
    endDate: endDate,
    headcount: headcount,
    dailyWage: dailyWage,
    siteColorIndex: siteColorIndex,
    placementConfirmed: placementConfirmed ?? this.placementConfirmed,
    leaderName: leaderName,
    gradeHeadcounts: gradeHeadcounts,
    siteId: siteId,
  );
}

/// 팀원 펑크 교체 기록 (스펙 3.3 — 교체 사실은 기록으로 남습니다)
class TeamReplacement {
  const TeamReplacement({
    required this.id,
    required this.at,
    required this.siteName,
    required this.date,
    required this.fromMemberName,
    required this.toLabel,
    required this.isMercenary,
    this.notifiedEmployer = true,
    this.compositionBefore = '',
    this.compositionAfter = '',
  });

  final String id;
  final DateTime at;
  final String siteName;
  final DateTime date;
  final String fromMemberName;

  /// 새로 들어간 사람 이름 또는 '용병(일반 구인)'
  final String toLabel;
  final bool isMercenary;

  /// 업체에 통보했나 — **인원수·등급 구성이 같으면 무통보(팀장 장부만)**,
  /// 바뀌면 자동 통보합니다 (스펙 3.3, 2026-12-18 개정).
  final bool notifiedEmployer;

  /// 교체 전·후 등급 구성 — '기공 2 · 준공 1 · 초공 0'
  final String compositionBefore;
  final String compositionAfter;
}

/// 팀 공고 지원 단계 — 팀장 단독으로 지원하고, 체결되면 달력 배치로 이어집니다.
enum TeamJobStage {
  open('지원 가능'),
  applied('지원함 · 체결 대기'),
  hired('체결 확정 · 배치 전'),
  placed('배치 완료');

  const TeamJobStage(this.label);

  final String label;
}

/// 팀 공고 한 건 — 팀은 **1인당 일당 × 인원**으로 등록합니다 (스펙 3.3).
class TeamJob {
  const TeamJob({
    required this.id,
    required this.siteName,
    required this.trade,
    required this.region,
    required this.employerName,
    required this.startDate,
    required this.endDate,
    required this.headcount,
    required this.dailyWage,
    this.stage = TeamJobStage.open,
    this.siteColorIndex = 0,
  });

  final String id;
  final String siteName;
  final String trade;
  final String region;
  final String employerName;
  final DateTime startDate;
  final DateTime endDate;
  final int headcount;
  final int dailyWage;
  final TeamJobStage stage;
  final int siteColorIndex;

  int get totalAmount => dailyWage * headcount;

  TeamJob copyWith({TeamJobStage? stage}) => TeamJob(
    id: id,
    siteName: siteName,
    trade: trade,
    region: region,
    employerName: employerName,
    startDate: startDate,
    endDate: endDate,
    headcount: headcount,
    dailyWage: dailyWage,
    stage: stage ?? this.stage,
    siteColorIndex: siteColorIndex,
  );
}
