import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';

export 'package:order_king/features/worker/team/application/team_models.dart';

/// 팀 정산 상태. 데모 팀원 목록은 [Mocks.teamMembers] 한 곳에서 옵니다.
///
/// 정산 손대는 일(팀장 확인·팀원 확인)은 **수락해서 팀원이 된 사람에게만**
/// 적용됩니다. 초대 대기·나감·내보냄은 정산에서 빠집니다.
///
/// 팀에서 생기는 일(초대를 보냄 · 정산 확인 요청 · 확인 완료)은 여기서
/// [NotificationCenter.emit]으로 알림을 남깁니다. 화면은 알림을 만들지 않습니다.
final teamSettlementProvider =
    StateNotifierProvider<TeamSettlementNotifier, List<TeamMember>>((ref) {
  return TeamSettlementNotifier(
    notifications: ref.read(notificationCenterProvider.notifier),
  );
});

class TeamSettlementNotifier extends StateNotifier<List<TeamMember>> {
  TeamSettlementNotifier({
    this.notifications,
    List<TeamMember>? initial,
  }) : super(List<TeamMember>.from(initial ?? Mocks.teamMembers));

  /// 알림 창구 — 없으면(테스트 등) 알림 없이 상태만 바꿉니다.
  final NotificationCenter? notifications;

  static String _won(int value) {
    final s = value.abs().toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '${buf.toString()}원';
  }

  bool _isPayable(TeamMember m) =>
      m.membership.isMember && m.stage == PayStage.before;

  /// 팀원 초대 — 상대는 '초대 대기'가 되고, 내 알림에 보낸 사실이 남습니다.
  ///
  /// **상대가 수락하는 것은 흉내내지 않습니다.** (수락은 상대 계정에서 일어나는 일)
  /// 이미 팀에 있는 이름이면 보내지 않고 false를 돌려줍니다.
  bool invite(TeamInviteCandidate candidate) {
    final already = state.any(
      (m) =>
          m.name == candidate.name &&
          (m.membership == TeamMembership.member ||
              m.membership == TeamMembership.invited),
    );
    if (already) return false;

    state = [
      ...state,
      TeamMember(
        id: 'invited-${candidate.id}',
        name: candidate.name,
        trade: candidate.trade,
        days: 0,
        poom: 1.0,
        dailyWage: candidate.dailyWage,
        membership: TeamMembership.invited,
      ),
    ];

    notifications?.emit(
      kind: AlertKind.teamInvite,
      title: '${candidate.name} 님에게 팀 초대를 보냈습니다',
      body: '수락을 기다리는 중 · 팀원이 되면 정산에 들어갑니다',
      targetRoute: 'team',
      actionLabel: '팀 보기',
    );
    return true;
  }

  /// 팀장 '정산 확인' — 정산 전인 팀원을 모두 '팀원 확인 대기'로.
  void confirmAllLeader() {
    final targets = state.where(_isPayable).toList();
    if (targets.isEmpty) return;

    state = [
      for (final m in state)
        _isPayable(m) ? m.copyWith(stage: PayStage.leaderOk) : m,
    ];

    final sum = targets.fold<int>(0, (s, m) => s + m.amount);
    notifications?.emit(
      kind: AlertKind.settlementConfirm,
      title: '팀원 ${targets.length}명 정산 확인 요청',
      body: '합계 ${_won(sum)} · 팀원 확인을 기다립니다',
      targetRoute: 'team',
      actionLabel: '확인하러 가기',
    );
  }

  /// 팀장 한 사람 확인
  void confirmLeader(String id) {
    final index = state.indexWhere((m) => m.id == id);
    if (index < 0 || !_isPayable(state[index])) return;
    final target = state[index];

    state = [
      for (final m in state)
        (m.id == id && _isPayable(m))
            ? m.copyWith(stage: PayStage.leaderOk)
            : m,
    ];

    notifications?.emit(
      kind: AlertKind.settlementConfirm,
      title: '${target.name} 정산 확인 요청',
      body: '${_won(target.amount)} · 팀원 확인을 기다립니다',
      targetRoute: 'team',
      actionLabel: '확인하러 가기',
    );
  }

  /// 팀원 확인 — '팀원 확인 대기'일 때만 완료로.
  void confirmMember(String id) {
    final index = state.indexWhere((m) => m.id == id);
    if (index < 0) return;
    final target = state[index];
    if (!target.membership.isMember || target.stage != PayStage.leaderOk) return;

    state = [
      for (final m in state)
        (m.id == id && m.membership.isMember && m.stage == PayStage.leaderOk)
            ? m.copyWith(stage: PayStage.memberOk)
            : m,
    ];

    notifications?.emit(
      kind: AlertKind.settlementConfirm,
      title: '${target.name} 정산 확인 완료',
      body: '${_won(target.amount)} 확인이 끝났습니다',
      targetRoute: 'team',
      actionLabel: '팀 보기',
    );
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
