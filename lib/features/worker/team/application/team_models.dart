// 팀 정산 모델 — 데모 데이터는 lib/core/mocks/demo_data.dart 에 있습니다.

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
