import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 팀 정산 2단계 상태
/// before(정산 전) → leaderOk(팀장 확인 · 팀원 확인 대기) → memberOk(확인 완료)
enum PayStage { before, leaderOk, memberOk }

class TeamMember {
  const TeamMember({
    required this.id,
    required this.name,
    required this.trade,
    required this.days,
    required this.poom,
    required this.dailyWage,
    this.stage = PayStage.before,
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

  final PayStage stage;

  int get amount => (days * poom * dailyWage).round();

  TeamMember copyWith({PayStage? stage}) => TeamMember(
        id: id,
        name: name,
        trade: trade,
        days: days,
        poom: poom,
        dailyWage: dailyWage,
        stage: stage ?? this.stage,
      );
}

const _demoTeam = <TeamMember>[
  TeamMember(
    id: 'm1',
    name: '김성호',
    trade: '목공',
    days: 12,
    poom: 1.0,
    dailyWage: 260000,
  ),
  TeamMember(
    id: 'm2',
    name: '박정수',
    trade: '문틀·중문',
    days: 9,
    poom: 1.0,
    dailyWage: 250000,
  ),
  TeamMember(
    id: 'm3',
    name: '이현우',
    trade: '목공',
    days: 7,
    poom: 0.5,
    dailyWage: 260000,
  ),
  TeamMember(
    id: 'm4',
    name: '최민재',
    trade: '집기',
    days: 5,
    poom: 1.0,
    dailyWage: 240000,
  ),
];

final teamSettlementProvider =
    StateNotifierProvider<TeamSettlementNotifier, List<TeamMember>>((ref) {
  return TeamSettlementNotifier();
});

class TeamSettlementNotifier extends StateNotifier<List<TeamMember>> {
  TeamSettlementNotifier() : super(_demoTeam);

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

  void reset() => state = _demoTeam;
}
