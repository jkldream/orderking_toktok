import 'package:flutter/foundation.dart';

/// 계약 중간 변경의 두 갈래 — **스펙 1.3 느슨한 연동 원칙**(확정 2026-12-18 v1.8.0).
///
/// > 기록은 연동하고, 결정은 각자 하고, 확인(컨펌)은 돈·최종 정산에서만 한다.
/// > 줄어드는 변경은 통보, 늘어나는 변경은 수락.
enum ContractChangeEffect {
  /// 줄어드는 변경 — 업체/팀장이 조정하고 **통보만** 합니다(단가 자동 조정).
  notifyOnly('통보만'),

  /// 늘어나는 변경(돈이 늘어남) — 상대의 **확인·수락**이 있어야 반영합니다.
  needsAccept('상대 수락');

  const ContractChangeEffect(this.label);

  final String label;
}

/// 무엇이 바뀌었나 — 방향에 따라 통보/수락이 갈립니다 (스펙 1.3).
///
/// 품수 조정은 같은 문단이 "기간·인원·품수는 상대 승인 없이 각자 장부에 반영하고
/// 알림·표시만 한다"고 못박아 **방향과 무관하게 통보**입니다.
enum ContractChangeKind {
  periodShorten('기간 단축', ContractChangeEffect.notifyOnly),
  periodExtend('기간 연장', ContractChangeEffect.needsAccept),
  headcountDecrease('인원 감소', ContractChangeEffect.notifyOnly),
  headcountIncrease('인원 증가', ContractChangeEffect.needsAccept),
  gradeDown('등급 하향', ContractChangeEffect.notifyOnly),
  gradeUp('등급 상향', ContractChangeEffect.needsAccept),
  poomAdjust('품수 조정', ContractChangeEffect.notifyOnly);

  const ContractChangeKind(this.label, this.effect);

  final String label;
  final ContractChangeEffect effect;

  /// 돈이 줄어드는가 — 화면이 '단가 자동 조정' 안내를 고를 때 씁니다.
  bool get shrinks => effect == ContractChangeEffect.notifyOnly;
}

/// 변경 한 건의 처리 상태.
enum ContractChangeStatus {
  /// 줄어드는 변경 — 상대에게 알림·표시만 남기고 끝났습니다.
  notified('통보함'),

  /// 늘어나는 변경 — 상대의 수락을 기다립니다(아직 반영 전).
  pending('수락 대기'),
  accepted('수락됨'),
  declined('거절됨');

  const ContractChangeStatus(this.label);

  final String label;

  bool get isOpen => this == ContractChangeStatus.pending;
}

/// 계약 중간 변경 한 줄 — `exception_log`·계약 변경 알림의 화면 재료.
///
/// 이 앱은 한 기기 목업이라 양쪽 화면(업체·기술자)이 같은 목록을 봅니다.
/// DB로 옮기면 `contract_events`(또는 `exception_log`) 한 표가 됩니다.
@immutable
class ContractChange {
  const ContractChange({
    required this.id,
    required this.contractId,
    required this.siteId,
    required this.scopeLabel,
    required this.kind,
    required this.before,
    required this.after,
    required this.at,
    required this.status,
    this.byLabel = '업체',
    this.reason = '',
    this.targetDate,
  });

  final String id;
  final String contractId;
  final String siteId;

  /// 무엇에 대한 변경인가 — '김성호 · 12/16 품수', '계약 기간'
  final String scopeLabel;

  final ContractChangeKind kind;

  /// 전 값 / 후 값 (품수면 '1.0', 기간이면 '12/20')
  final String before;
  final String after;

  final DateTime at;
  final ContractChangeStatus status;

  /// 누가 조정했나 — '업체' / '팀장'
  final String byLabel;

  /// 품수 조정 사유 등 한 줄
  final String reason;

  /// 늘어나는 변경이 수락됐을 때 반영할 새 값 (기간 연장이면 새 종료일)
  final DateTime? targetDate;

  ContractChangeEffect get effect => kind.effect;

  /// 아직 반영되지 않은(수락 대기) 변경인가 — 계약 값은 수락 전에 바꾸지 않습니다.
  bool get isWaiting => status == ContractChangeStatus.pending;

  /// 화면 한 줄 — '12/16 · 김성호 · 12/16 품수 · 1.0→0.5 · 통보함'
  String get line {
    final date = '${at.month}/${at.day}';
    final why = reason.isEmpty ? '' : ' · $reason';
    return '$date · $scopeLabel · $before→$after$why · ${status.label}';
  }

  ContractChange copyWith({ContractChangeStatus? status}) => ContractChange(
    id: id,
    contractId: contractId,
    siteId: siteId,
    scopeLabel: scopeLabel,
    kind: kind,
    before: before,
    after: after,
    at: at,
    status: status ?? this.status,
    byLabel: byLabel,
    reason: reason,
    targetDate: targetDate,
  );
}

/// 화면이 그대로 쓰는 규칙 문구 — 스펙 1.3의 문장을 짧게 옮겼습니다.
const String kLooseCouplingRule =
    '기록은 연동하고, 결정은 각자, 확인(컨펌)은 돈·최종 정산에서만 합니다.';

const String kShrinkGrowRule =
    '줄어드는 변경(기간 단축·인원 감소·등급 하향)은 통보만, '
    '늘어나는 변경(기간 연장·인원 증가·등급 상향)은 상대 수락을 받습니다.';

const String kPoomNotifyRule =
    '품수 조정은 각자 장부에 바로 반영하고 상대에게 알림·표시만 합니다 '
    '(기술자 달력 즉시 반영 · exception_log 기록).';

/// 기간 변경이 돈을 늘리나 — [before]보다 [after]가 뒤면 연장(수락 필요).
ContractChangeKind periodChangeKind(DateTime before, DateTime after) {
  final b = DateTime(before.year, before.month, before.day);
  final a = DateTime(after.year, after.month, after.day);
  return a.isAfter(b)
      ? ContractChangeKind.periodExtend
      : ContractChangeKind.periodShorten;
}

/// 인원 변경이 늘어나나 — 늘면 수락, 줄면 통보 (스펙 1.3).
ContractChangeKind headcountChangeKind(int before, int after) =>
    after > before
    ? ContractChangeKind.headcountIncrease
    : ContractChangeKind.headcountDecrease;
