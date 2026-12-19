import 'package:flutter/foundation.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 지급 기한표 (스펙 1.1.1 확정) — 작업 종료일 기준으로 기한을 계산합니다.
///
/// | 지급 방식 | 지급 기한 |
/// |---|---|
/// | 당일 | 작업 종료일 |
/// | 익일 | 작업 종료일 + 1일 |
/// | 마감 후 | 공종 마감일 + 3일 (현장·공종이 없는 급구·비공개는 작업 종료일 + 3일) |
/// | 주급 | 작업한 주의 다음 월요일 |
/// | 월말 | 작업한 달의 말일 |
///
/// 기한이 지난 **다음 날부터** 입금 미확인으로 셉니다 (스펙 1.4).
DateTime payDueDateFor({
  required String payMethod,
  required DateTime workEnd,
  DateTime? taskEnd,
}) {
  final end = DateTime(workEnd.year, workEnd.month, workEnd.day);
  switch (payMethod.trim()) {
    case '익일':
      return end.add(const Duration(days: 1));
    case '마감 후':
      final close = taskEnd == null
          ? end
          : DateTime(taskEnd.year, taskEnd.month, taskEnd.day);
      return close.add(const Duration(days: 3));
    case '주급':
      // 그 주(월~일)가 끝난 다음 월요일
      return end.add(Duration(days: 8 - end.weekday));
    case '월말':
      // 그 달의 말일 (다음 달 0일)
      return DateTime(end.year, end.month + 1, 0);
    case '당일':
    default:
      return end;
  }
}

/// 최종 확인 무응답 자동 확정 기한 — **3일** (스펙 1.4, 2026-12-18 개정: 기존 7일 폐기)
///
/// 한쪽만 확인하고 상대가 3일 무응답이면 자동 확정으로 넘어갑니다.
/// 개인·팀장·팀원 정산 모두 3일로 통일합니다(스펙 1.4·3.3).
const Duration kSettlementAutoConfirmAfter = Duration(days: 3);

/// 미입금 이의 제기 유예 — **3일** (스펙 1.4, 2026-12-18 개정)
///
/// 이의를 제기해도 즉시 `미지불`로 표시하지 않고, 업체에게만 알림을 보낸 뒤
/// 3일 동안 전화로 풀 기회를 줍니다. 유예 내 해결·철회면 표시가 없습니다.
const Duration kUnpaidClaimGrace = Duration(days: 3);

/// 미입금 이의 제기의 세 상태 (스펙 1.4)
enum UnpaidClaimState {
  /// 이의 없음 — 기한이 지났어도 아직 이의를 제기하지 않았으면 `미지불`이 아닙니다.
  none('이의 없음'),

  /// 이의 제기함 · **3일 유예 중** — 업체 알림만 갔고 미지불 표시는 아직 없습니다.
  grace('유예 중'),

  /// 유예가 지나도 미해결 — 이때 `미지불`로 표시·카운트합니다.
  confirmed('미지불');

  const UnpaidClaimState(this.label);

  final String label;

  /// 화면에 `미지불`로 보이는가 (유예 중에는 보이지 않습니다).
  bool get showsUnpaid => this == UnpaidClaimState.confirmed;
}

/// 계약 종류 — **`contracts` 한 표가 개인·팀 계약·팀원 배치를 함께 담습니다**
/// (스펙 1.3: 팀원 배치 = 비공개 계약, 같은 일정·품수·정산·확인 로직).
enum ContractType {
  personal('개인 계약'),
  team('팀 계약'),

  /// 팀장의 팀원 현장 배치 — 내부적으로 만들어지는 비공개 계약.
  teamMember('팀원 배치');

  const ContractType(this.label);

  final String label;
}

/// 계약 방식 — 계약 문서 한 장의 첫 칸 (스펙 1.2, v1.10.0 / DB `contracts.contract_method`).
///
/// 일당 / 도급(총 품수) / 도급(총 금액) / 현장 방문 견적 확정 네 가지 중 하나입니다.
/// 견적 방문·견적서 교환은 오프라인에서 하고, 앱에는 최종 확정 문서 한 장만 남깁니다.
/// 전자서명·파일 첨부는 두지 않습니다.
enum ContractMethod {
  daily('일당', 'daily', '일당 × 품수'),
  lumpPoom('도급(총 품수)', 'lump_poom', '총 품수 기준'),
  lumpAmount('도급(총 금액)', 'lump_amount', '총 금액 기준'),
  estimateFixed('현장 방문 견적 확정', 'estimate_fixed', '견적 확정');

  const ContractMethod(this.label, this.dbCode, this.description);

  final String label;

  /// DB `contracts.contract_method` 코드값
  final String dbCode;

  final String description;

  /// 총 품수 입력이 필요한 방식
  bool get needsPoom => this == ContractMethod.lumpPoom;

  /// 총 금액 입력이 필요한 방식
  bool get needsAmount =>
      this == ContractMethod.lumpAmount || this == ContractMethod.estimateFixed;
}

/// 계약 하루의 기록 단계 (스펙 1.4 일별 투입 기록 단계, 2026-12-18)
///
/// ① 예정(전 기간 기본 1품) → ② 당일 기록(자정 자동 전환, 정상은 무알림)
/// → ③ 최종 확정(양쪽 컨펌 시 전체 잠금)
enum InputDayStage {
  planned('예정'),
  recorded('당일 기록'),
  locked('최종 확정');

  const InputDayStage(this.label);

  final String label;
}

/// 체결된 일감의 정산 단계 (스펙 1.4) — 체결 예정 → 입금 대기 → 입금 확인 완료.
enum ContractSettlement {
  /// 작업 종료일 전 — 아직 입금 확인 버튼이 열리지 않습니다.
  scheduled('체결 확정'),

  /// 작업 종료일이 지났는데 아직 확인하지 않은 날이 있다.
  paymentDue('입금 대기'),

  /// 모든 날(0품 제외)을 확인했다.
  done('완료'),

  /// 취소된 계약
  cancelled('취소');

  const ContractSettlement(this.label);

  final String label;

  /// [입금 확인]을 누를 수 있는 단계 — 작업 종료일부터 (스펙 1.4).
  bool get canConfirm => this == ContractSettlement.paymentDue;
}

/// 지원 상태 — 기술자 '내 지원 현황'과 업체 '지원자 관리'가 **같은 값**을 씁니다.
///
/// 한 기기·한 계정 목업이라 지원 한 건은 양쪽 화면에서 같은 행입니다.
/// - 업체가 여러 명에게 **체결 제안**을 보내면 [offered] ('제안 보냄' / 기술자 쪽 '제안 받음').
/// - 제안은 **유효 시간이 없습니다**. 자리가 남아 있는 동안 살아 있고,
///   자리(정원)가 찰 때까지 업체는 몇 차수든 더 보낼 수 있습니다.
/// - 기술자가 '체결하기'를 누른 순간 자리가 있으면 [hired], 이미 찼으면 [expired]
///   (사유 [ApplicationExpireReason.alreadyFilled]) 입니다.
///
/// (스키마 후보: job_applications.status — applied / offered / hired / rejected / expired)
enum ApplicationStatus {
  applied('지원'),
  offered('제안 받음', employerLabel: '제안 보냄'),
  hired('확정'),
  rejected('거절'),
  expired('만료');

  const ApplicationStatus(this.label, {this.employerLabel = ''});

  /// 배지에 찍는 말 — 목록·카드가 이 글자만 씁니다. (기술자 쪽 말)
  final String label;

  /// 업체 쪽에서 같은 상태를 부르는 말 — '제안 받음'은 업체에게 '제안 보냄'입니다.
  /// 비어 있으면 [label]을 그대로 씁니다.
  final String employerLabel;

  String labelFor({bool employerSide = false}) =>
      employerSide && employerLabel.isNotEmpty ? employerLabel : label;

  /// 아직 끝나지 않은 지원 — 취소도, 채용·거절도 이 상태에서만 됩니다.
  bool get isOpen =>
      this == ApplicationStatus.applied || this == ApplicationStatus.offered;

  /// 일감이 잡힌 상태 — 업체 스케줄에 배치됩니다.
  bool get isHired => this == ApplicationStatus.hired;

  /// 목록에서 묶어 보여 줄 때의 차례 (확정이 맨 위).
  int get groupOrder => switch (this) {
    ApplicationStatus.hired => 0,
    ApplicationStatus.offered => 1,
    ApplicationStatus.applied => 2,
    ApplicationStatus.rejected => 3,
    ApplicationStatus.expired => 4,
  };
}

/// '만료'로 내려간 까닭 — 배지 옆 한 줄에 이 말을 붙입니다.
enum ApplicationExpireReason {
  /// 눌렀을 때 이미 자리가 찼다 (다른 지원자가 먼저 체결).
  alreadyFilled('이미 체결된 건'),

  /// 그 공고의 정원이 다 차서 남은 지원·제안을 내렸다.
  headcountFilled('모집 마감');

  const ApplicationExpireReason(this.label);

  final String label;
}

/// 공고에 남긴 지원 한 건.
///
/// 화면은 이 목록을 **읽고**, 상태를 바꾸는 일은 [ApplicationsNotifier]만 합니다.
/// (스키마 후보: job_applications + worker_profiles 조인)
@immutable
class JobApplication {
  const JobApplication({
    required this.id,
    required this.jobId,
    required this.workerName,
    required this.trade,
    required this.techTier,
    required this.phone,
    required this.appliedAt,
    required this.status,
    this.intro = '',
    this.offerSentAt,
    this.expireReason,
    this.fromNetwork = false,
    this.gradeCode,
    this.offerOrder,
    this.snapshot,
    this.proposedGradeMix,
    this.proposalMemo = '',
    this.confirmedGradeMix,
    this.proposalConfirmedAt,
  });

  /// 지원 ID (스키마 후보: job_applications.id)
  final String id;

  /// 어느 공고에 지원했나 (스키마 후보: job_applications.job_id)
  final String jobId;

  /// 지원자 이름 (스키마 후보: worker_profiles.nickname)
  final String workerName;

  /// 지원 당시 공종 (스키마 후보: job_applications.trade_code)
  final String trade;

  /// 기술 등급 — 초공 / 준공 / 기공
  final String techTier;

  /// 연락처. **화면에는 찍지 않고** '전화' 버튼으로만 씁니다.
  final String phone;

  /// 한 줄 소개 (스키마 후보: job_applications.message)
  final String intro;

  /// 지원한 시각 (스키마 후보: job_applications.created_at)
  final DateTime appliedAt;

  final ApplicationStatus status;

  /// 체결 제안을 보낸 시각 (스키마 후보: job_applications.offered_at).
  /// 유효 시간은 두지 않습니다 — 이 값은 '언제 보냈나'만 남깁니다.
  final DateTime? offerSentAt;

  /// [ApplicationStatus.expired]로 내려간 까닭.
  final ApplicationExpireReason? expireReason;

  /// 인맥 순차 제의로 들어온 건인가 (스펙 1.8 — 지원자 목록 최상단 '인맥 제안' 구역)
  final bool fromNetwork;

  /// 인맥 장부 등급 A/B/C — 인맥 제안일 때만 있습니다.
  final String? gradeCode;

  /// 인맥 순차 제의의 순번 (1·2·3…)
  final int? offerOrder;

  /// **지원 당시 공고 조건 스냅샷** — 공고가 마감·종료돼도 내 일감 현황에서
  /// 계속 열어 볼 수 있게 지원 순간에 담아 둡니다 (스펙 3.1).
  final JobConditionSnapshot? snapshot;

  /// **제안 등급 구성** — 팀장이 지원할 때 희망 구성과 다르게 제안한 구성
  /// `{'기공': 1, '준공': 2, '초공': 0}` (스펙 1.2, v1.10.0 `applications.proposed_grade_mix`).
  /// 금액 차이 표시는 두지 않습니다.
  final Map<String, int>? proposedGradeMix;

  /// 제안 메모 — '현재 팀원이 준공 2명이라…' (스펙 1.2 `proposal_memo`)
  final String proposalMemo;

  /// 업체가 제안 구성을 컨펌한 **확정 등급 구성** (`confirmed_grade_mix`).
  /// 컨펌되면 이 구성이 계약 확정 구성이 됩니다.
  final Map<String, int>? confirmedGradeMix;
  final DateTime? proposalConfirmedAt;

  /// 제안 등급 구성이 희망 구성과 다른가
  bool get hasProposedMix => proposedGradeMix != null;

  /// 업체 컨펌이 끝난 제안인가
  bool get proposalConfirmed => confirmedGradeMix != null;

  /// 체결에 쓸 등급 구성 — 컨펌된 제안 → 제안 → 없음
  Map<String, int>? get effectiveGradeMix =>
      confirmedGradeMix ?? proposedGradeMix;

  /// 제안 구성이 아직 업체 컨펌을 기다리는가
  bool get proposalPending =>
      proposedGradeMix != null && confirmedGradeMix == null;

  /// 제안이 아직 답을 기다리는 중인가.
  bool get isOfferPending => status == ApplicationStatus.offered;

  JobApplication copyWith({
    ApplicationStatus? status,
    DateTime? offerSentAt,
    ApplicationExpireReason? expireReason,
    bool clearOfferSentAt = false,
    int? offerOrder,
    Map<String, int>? proposedGradeMix,
    String? proposalMemo,
    Map<String, int>? confirmedGradeMix,
    DateTime? proposalConfirmedAt,
  }) => JobApplication(
    id: id,
    jobId: jobId,
    workerName: workerName,
    trade: trade,
    techTier: techTier,
    phone: phone,
    intro: intro,
    appliedAt: appliedAt,
    status: status ?? this.status,
    offerSentAt: clearOfferSentAt ? null : (offerSentAt ?? this.offerSentAt),
    expireReason: expireReason ?? this.expireReason,
    fromNetwork: fromNetwork,
    gradeCode: gradeCode,
    offerOrder: offerOrder ?? this.offerOrder,
    snapshot: snapshot,
    proposedGradeMix: proposedGradeMix ?? this.proposedGradeMix,
    proposalMemo: proposalMemo ?? this.proposalMemo,
    confirmedGradeMix: confirmedGradeMix ?? this.confirmedGradeMix,
    proposalConfirmedAt: proposalConfirmedAt ?? this.proposalConfirmedAt,
  );
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// 채용으로 맺어진 목업 계약 한 건.
///
/// 채용을 누르면 지원이 '확정'이 되고, 이 계약이 생겨 **업체 스케줄의 그 현장·날짜**에
/// 그 기술자가 배치됩니다. 그리고 이 계약이 기술자 '내 스케줄'의 **유일한 재료**입니다
/// — 출역 한 줄([WorkerShiftMock])은 계약의 날짜·품수·입금 확인에서 만들어집니다.
/// (스키마 후보: contracts + contract_days)
@immutable
class ContractMock {
  const ContractMock({
    required this.id,
    required this.jobId,
    required this.siteId,
    required this.workerName,
    required this.workerPhone,
    required this.trade,
    required this.startDate,
    required this.endDate,
    required this.dailyWage,
    this.employerName = '',
    this.employerPhone = '',
    this.techTier = '',
    this.isMockPlacement = false,
    this.poom = 1.0,
    this.workDays = const <DateTime, double>{},
    this.paidConfirmedAt = const <DateTime, DateTime>{},
    this.paymentRequestedAt,
    this.noShow = false,
    this.paymentSentMethod = '',
    this.paymentSentAt,
    this.payMethod = '',
    this.snapshot,
    this.contractType = ContractType.personal,
    this.teamLeaderName = '',
    this.unpaidClaimAt,
    this.autoConfirmedAt,
    this.teamTaskId = '',
    this.teamGradeHeadcounts = const <String, int>{},
    this.contractMethod,
    this.gradeComposition = const <String, int>{},
    this.contractPoom,
    this.contractAmount,
    this.contractMemo = '',
    this.employerConfirmedAt,
    this.workerConfirmedAt,
    this.isTempSaved = false,
    this.notifiedAt,
    this.isMercenary = false,
    this.parentContractId,
    this.contractRound = 1,
  });

  final String id;
  final String jobId;

  /// 업체 스케줄의 현장 id — 이 현장 카드·인력배치에 배치 명단으로 뜹니다.
  final String siteId;

  final String workerName;
  final String workerPhone;
  final String trade;
  final DateTime startDate;
  final DateTime endDate;

  /// 하루(1품) 기준 노임
  final int dailyWage;

  /// 그 기술자의 등급 (기공/준공/초공) — 정산 기준. 모르면 빈 문자열.
  final String techTier;

  /// 업체 현장 배치 목업인가 — 기술자 '내 스케줄'에는 넣지 않는 데모용 배치.
  final bool isMockPlacement;

  /// 부른 업체 이름·연락처 — 기술자 달력·상세 카드가 이 값을 먼저 봅니다.
  /// (비어 있으면 공고에서 찾습니다 — buildWorkerShifts)
  final String employerName;
  final String employerPhone;

  /// 하루 품수 — 반나절짜리 계약이면 0.5.
  final double poom;

  /// 계약이 잡은 날들 — 날짜 → 그날 품수. (스키마: contract_days)
  /// 비어 있으면 [startDate]~[endDate]를 [poom]으로 채웁니다.
  final Map<DateTime, double> workDays;

  /// 날짜별 입금 확인 시각 — 기술자가 그 날 [입금 확인]을 누른 때.
  /// (스키마: contract_days.paid_confirmed_at — 누르지 않은 날은 비어 있습니다)
  final Map<DateTime, DateTime> paidConfirmedAt;

  /// 업체가 '입금 확인 요청'을 보낸 시각. 아직 요청 전이면 null.
  final DateTime? paymentRequestedAt;

  /// 업체가 누른 [미출역] 기록 (스펙 1.3) — [미출역 정정]으로 되돌립니다.
  final bool noShow;

  /// 업체가 누른 [입금 완료]의 지급 방식 (스펙 1.4 — 당일/익일/마감 후/주급/월말).
  /// 최종 완료는 기술자의 [입금 확인]입니다.
  final String paymentSentMethod;
  final DateTime? paymentSentAt;

  /// 약속한 지급 방식 — 당일/익일/마감 후/주급/월말 (스펙 1.1.1).
  /// 비어 있으면 '당일'로 봐 기한을 작업 종료일로 잡습니다.
  final String payMethod;

  /// **체결 당시 공고 조건 스냅샷** (스펙 4.2 `contracts.job_snapshot`)
  final JobConditionSnapshot? snapshot;

  /// 계약 종류 — 개인 / 팀 / 팀원 배치 (스펙 1.3 `contracts.contract_type`)
  final ContractType contractType;

  /// 팀 계약·팀원 배치일 때 팀장 닉네임 (업체에 보이는 유일한 이름)
  final String teamLeaderName;

  /// 기술자·팀장이 누른 **미입금 이의 제기 시각** (스펙 1.4, null이면 이의 없음).
  /// 이 시각부터 3일 유예가 시작되고, 유예가 지나야 `미지불`로 표시합니다.
  final DateTime? unpaidClaimAt;

  /// 상대 무응답 3일로 **자동 확정**된 시각 (스펙 1.4 — 로그에 표시)
  final DateTime? autoConfirmedAt;

  /// 팀 계약이 연결된 팀 작업 id (`teamCalendarProvider`의 `TeamContract.id`).
  /// 팀 계약일 때만 채워집니다 — 업체 화면이 등급별 인원수·투입일을 여기서 씁니다.
  final String teamTaskId;

  /// 팀 계약의 **약속한 등급별 인원수** — `{'기공': 2, '준공': 1, '초공': 1}`.
  /// 팀 계약이 아니면 비어 있고, 이때는 계약 1건 = 1명으로 셈합니다.
  final Map<String, int> teamGradeHeadcounts;

  /// 계약 방식 — 일당 / 도급(총 품수) / 도급(총 금액) / 현장 방문 견적 확정.
  /// 아직 고르지 않은 목업 계약은 null입니다 (화면은 '일당'으로 보여 줍니다).
  final ContractMethod? contractMethod;

  /// 확정 등급 구성 — 희망 구성 또는 업체가 컨펌한 제안 구성 (스펙 1.2).
  final Map<String, int> gradeComposition;

  /// 도급(총 품수)일 때의 총 품수
  final double? contractPoom;

  /// 도급(총 금액)·현장 방문 견적 확정일 때의 총액(원)
  final int? contractAmount;

  /// 계약 메모 — 별도 사인·도장 계약서는 메모만 남깁니다 (전자서명·첨부 없음).
  final String contractMemo;

  /// 양쪽 확인 시각 — 둘 다 차면 확정 문서가 잠깁니다 (`is_locked`).
  final DateTime? employerConfirmedAt;
  final DateTime? workerConfirmedAt;

  /// 팀원 배치 — 임시 저장(true, 알림 없음·기술자 달력에 안 깔림) / 확정 알림(false)
  final bool isTempSaved;

  /// 확정 알림을 보낸 시각 (`contracts.notified_at`)
  final DateTime? notifiedAt;

  /// 용병(일반 구인)으로 투입한 사람인가 — 일반 계약과 같은 로직, 구분 표시만
  final bool isMercenary;

  /// **추가 계약(2차·3차…)** — 잠긴 원 계약(`is_locked`)을 풀지 않고
  /// 같은 현장·상대방 아래 새 차수 계약으로 얹을 때의 원 계약 id
  /// (DB `contracts.parent_contract_id`). 원 계약 자체는 null입니다.
  final String? parentContractId;

  /// 계약 차수 — 원 계약은 1, 추가 계약은 2·3·4… (DB `contracts.contract_round`).
  final int contractRound;

  /// 추가 계약(2차 이상)인가
  bool get isAdditionalContract =>
      parentContractId != null && parentContractId!.isNotEmpty;

  /// 차수 배지 글자 — 1차(원 계약)면 빈 문자열, 2차 이상이면 `2차`
  String get roundBadge => contractRound > 1 ? '$contractRound차' : '';

  /// 계약 문서가 양쪽 확인으로 잠겼나 (스펙 1.2 — 방식·금액·품수·기간 잠금)
  bool get isDocumentLocked =>
      employerConfirmedAt != null && workerConfirmedAt != null;

  /// 화면에 보여 줄 계약 방식 — 고르지 않았으면 일당
  ContractMethod get effectiveMethod => contractMethod ?? ContractMethod.daily;

  /// 확정 등급 구성 — 계약에 저장된 구성 → 팀 계약 등급 인원 → 없음
  Map<String, int> get effectiveGradeComposition =>
      gradeComposition.isNotEmpty ? gradeComposition : teamGradeHeadcounts;

  /// 도급·견적 확정 금액 (원). 정해진 총액이 있으면 그 값, 없으면 일당×품수 계산.
  int get documentAmount => contractAmount ?? totalAmount;

  /// 도급(총 품수) 기준 총 품수 — 정해진 값이 없으면 계약 기간 품수 합
  double get documentPoom => contractPoom ?? totalPoom;

  /// 등급별 인원수를 쓰는 팀 계약인가 (스펙 3.3 — 업체에는 팀장+등급별 인원수만)
  bool get isTeamContract => contractType == ContractType.team;

  /// 사람 수 — 팀 계약이면 등급별 인원의 합, 개인 계약이면 1명
  int get laborHeadcount {
    if (!isTeamContract || teamGradeHeadcounts.isEmpty) return 1;
    return teamGradeHeadcounts.values.fold<int>(0, (sum, v) => sum + v);
  }

  bool get paymentSent => paymentSentAt != null;

  /// 정산 대상 날이 모두 입금 확인됐나 (0품 제외)
  bool get allPaid => payableDays.isNotEmpty && unpaidDays.isEmpty;

  /// 양쪽 컨펌(또는 무응답 자동 확정)으로 **전체가 잠긴** 계약인가 — 스펙 1.4 ③
  /// 잠긴 뒤에는 품수·입금 확인을 고칠 수 없습니다.
  bool lockedAt(DateTime today) =>
      settlementOn(today) == ContractSettlement.done;

  /// 그날의 기록 단계 (스펙 1.4 일별 투입 기록 단계)
  InputDayStage inputStageOn(DateTime day, DateTime today) {
    if (lockedAt(today)) return InputDayStage.locked;
    final d = _dateOnly(day);
    final t = _dateOnly(today);
    return d.isAfter(t) ? InputDayStage.planned : InputDayStage.recorded;
  }

  /// 한쪽 확인 뒤 상대 무응답 자동 확정 시각 (업체 [입금 완료] 표시 + 3일)
  DateTime? get settlementAutoConfirmAt =>
      paymentSentAt?.add(kSettlementAutoConfirmAfter);

  /// 지금 미입금 이의 제기가 어느 상태인가 (스펙 1.4)
  ///
  /// - 기한 전·확인 완료·이의 없음 → [UnpaidClaimState.none]
  /// - 이의 제기 + 3일 이내 → [UnpaidClaimState.grace] (미지불 표시 없음)
  /// - 유예 경과 후에도 미확인 → [UnpaidClaimState.confirmed] (미지불)
  UnpaidClaimState unpaidClaimStateOn(DateTime today) {
    if (payableDays.isEmpty || unpaidDays.isEmpty) return UnpaidClaimState.none;
    final t = _dateOnly(today);
    if (!t.isAfter(payDueDate)) return UnpaidClaimState.none;
    final claimAt = unpaidClaimAt;
    if (claimAt == null) return UnpaidClaimState.none;
    final graceEnd = claimAt.add(kUnpaidClaimGrace);
    return t.isBefore(graceEnd)
        ? UnpaidClaimState.grace
        : UnpaidClaimState.confirmed;
  }

  /// 유예가 끝나는 시각 (이의 제기 전이면 null)
  DateTime? get unpaidClaimGraceEndAt => unpaidClaimAt?.add(kUnpaidClaimGrace);

  /// 유예에 남은 날 (올림, 이미 끝났으면 0)
  int unpaidGraceDaysLeft(DateTime today) {
    final end = unpaidClaimGraceEndAt;
    if (end == null || !end.isAfter(today)) return 0;
    return (end.difference(today).inHours / 24).ceil();
  }

  /// 이의 제기를 누를 수 있나 — 기한이 지났고, 확인 안 된 날이 있고, 아직 이의가 없을 때
  bool canClaimUnpaidOn(DateTime today) {
    if (payableDays.isEmpty || unpaidDays.isEmpty) return false;
    final t = _dateOnly(today);
    if (!t.isAfter(payDueDate)) return false;
    return unpaidClaimAt == null &&
        unpaidClaimStateOn(today) != UnpaidClaimState.confirmed;
  }

  /// 유예 중이라 이의를 철회할 수 있나
  bool canWithdrawClaimOn(DateTime today) =>
      unpaidClaimStateOn(today) == UnpaidClaimState.grace;

  bool coversDay(DateTime day) {
    final d = _dateOnly(day);
    final s = _dateOnly(startDate);
    final e = _dateOnly(endDate);
    return !d.isBefore(s) && !d.isAfter(e);
  }

  /// 계약이 잡은 날들 (날짜 순) — [workDays]가 비면 기간 전체를 하루 1품씩.
  List<DateTime> get days {
    if (workDays.isEmpty) {
      final days = <DateTime>[];
      var cursor = _dateOnly(startDate);
      final end = _dateOnly(endDate);
      while (!cursor.isAfter(end)) {
        days.add(cursor);
        cursor = cursor.add(const Duration(days: 1));
      }
      return days;
    }
    return workDays.keys.map(_dateOnly).toList()..sort();
  }

  /// 그날 품수 (계약에 날짜별 품수가 있으면 그 값)
  double poomOn(DateTime day) => workDays[_dateOnly(day)] ?? poom;

  /// 그날 입금 확인이 끝났나
  bool isPaidOn(DateTime day) => paidConfirmedAt.containsKey(_dateOnly(day));

  /// 그날 입금 확인을 누른 시각 (안 눌렀으면 null)
  DateTime? confirmedAtOn(DateTime day) => paidConfirmedAt[_dateOnly(day)];

  /// 아직 입금 확인이 안 된 날 (날짜 순) — 업체 요청이 어느 날을 가리킬지 정합니다.
  List<DateTime> get unpaidDays =>
      payableDays.where((day) => !isPaidOn(day)).toList();

  /// 정산 대상 날 — **우천·결근 0품은 빠집니다** (스펙 1.4: 0품은 정산에서 제외).
  List<DateTime> get payableDays =>
      days.where((day) => poomOn(day) > 0).toList();

  /// 정산 대상 날 중 확인이 끝난 날
  List<DateTime> get confirmedPayDays => payableDays.where(isPaidOn).toList();

  /// 계약 전 기간 누적 품수 (0품 날 포함 — 달력 표시용)
  double get totalPoom => days.fold<double>(0, (sum, d) => sum + poomOn(d));

  /// 정산 금액 = 일당 × 품수 합계 (스펙 1.4 산식)
  int get totalAmount =>
      days.fold<int>(0, (sum, d) => sum + (poomOn(d) * dailyWage).round());

  /// 약속한 지급 기한 (스펙 1.1.1)
  DateTime get payDueDate =>
      payDueDateFor(payMethod: payMethod, workEnd: endDate);

  /// 정산 단계 — 오늘 기준 (스펙 1.4)
  ContractSettlement settlementOn(DateTime today) {
    final t = DateTime(today.year, today.month, today.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    if (payableDays.isEmpty) {
      return end.isAfter(t)
          ? ContractSettlement.scheduled
          : ContractSettlement.done;
    }
    if (unpaidDays.isEmpty) return ContractSettlement.done;
    return end.isAfter(t)
        ? ContractSettlement.scheduled
        : ContractSettlement.paymentDue;
  }

  /// 지급 기한이 지난 날 수 — 기한 **다음 날부터** 셉니다 (스펙 1.4).
  ///
  /// 화면의 `미지불 N일`은 [unpaidClaimStateOn]이 confirmed일 때만 이 값을 씁니다.
  int overdueDaysOn(DateTime today) {
    final t = DateTime(today.year, today.month, today.day);
    final due = payDueDate;
    if (!t.isAfter(due)) return 0;
    return t.difference(due).inDays;
  }

  ContractMock copyWith({
    String? employerName,
    String? employerPhone,
    Map<DateTime, DateTime>? paidConfirmedAt,
    DateTime? paymentRequestedAt,
    double? poom,
    Map<DateTime, double>? workDays,
    bool? noShow,
    String? paymentSentMethod,
    DateTime? paymentSentAt,
    String? payMethod,
    JobConditionSnapshot? snapshot,
    DateTime? endDate,
    ContractType? contractType,
    String? teamLeaderName,
    DateTime? unpaidClaimAt,
    bool clearUnpaidClaim = false,
    DateTime? autoConfirmedAt,
    String? teamTaskId,
    Map<String, int>? teamGradeHeadcounts,
    ContractMethod? contractMethod,
    Map<String, int>? gradeComposition,
    double? contractPoom,
    int? contractAmount,
    String? contractMemo,
    DateTime? employerConfirmedAt,
    DateTime? workerConfirmedAt,
    bool? isTempSaved,
    DateTime? notifiedAt,
    bool? isMercenary,
    String? parentContractId,
    int? contractRound,
    bool clearEmployerConfirmed = false,
    bool clearWorkerConfirmed = false,
  }) => ContractMock(
    id: id,
    jobId: jobId,
    siteId: siteId,
    workerName: workerName,
    workerPhone: workerPhone,
    trade: trade,
    startDate: startDate,
    endDate: endDate ?? this.endDate,
    dailyWage: dailyWage,
    employerName: employerName ?? this.employerName,
    employerPhone: employerPhone ?? this.employerPhone,
    techTier: techTier,
    isMockPlacement: isMockPlacement,
    poom: poom ?? this.poom,
    workDays: workDays ?? this.workDays,
    paidConfirmedAt: paidConfirmedAt ?? this.paidConfirmedAt,
    paymentRequestedAt: paymentRequestedAt ?? this.paymentRequestedAt,
    noShow: noShow ?? this.noShow,
    paymentSentMethod: paymentSentMethod ?? this.paymentSentMethod,
    paymentSentAt: paymentSentAt ?? this.paymentSentAt,
    payMethod: payMethod ?? this.payMethod,
    snapshot: snapshot ?? this.snapshot,
    contractType: contractType ?? this.contractType,
    teamLeaderName: teamLeaderName ?? this.teamLeaderName,
    unpaidClaimAt: clearUnpaidClaim
        ? null
        : (unpaidClaimAt ?? this.unpaidClaimAt),
    autoConfirmedAt: autoConfirmedAt ?? this.autoConfirmedAt,
    teamTaskId: teamTaskId ?? this.teamTaskId,
    teamGradeHeadcounts: teamGradeHeadcounts ?? this.teamGradeHeadcounts,
    contractMethod: contractMethod ?? this.contractMethod,
    gradeComposition: gradeComposition ?? this.gradeComposition,
    contractPoom: contractPoom ?? this.contractPoom,
    contractAmount: contractAmount ?? this.contractAmount,
    contractMemo: contractMemo ?? this.contractMemo,
    employerConfirmedAt: clearEmployerConfirmed
        ? null
        : (employerConfirmedAt ?? this.employerConfirmedAt),
    workerConfirmedAt: clearWorkerConfirmed
        ? null
        : (workerConfirmedAt ?? this.workerConfirmedAt),
    isTempSaved: isTempSaved ?? this.isTempSaved,
    notifiedAt: notifiedAt ?? this.notifiedAt,
    isMercenary: isMercenary ?? this.isMercenary,
    parentContractId: parentContractId ?? this.parentContractId,
    contractRound: contractRound ?? this.contractRound,
  );
}

/// 공고 한 건의 지원자 수 — **목록·지원자 관리·홈 현장 카드가 같은 숫자**를 쓰도록
/// 한 곳에서 셉니다 (구름이 검수: 지원자 수 불일치).
///
/// · `total` = 그 공고에 들어온 지원·제안 행 전부 (거절·만료 포함 — 이력은 남깁니다)
/// · `waiting` = 아직 정리되지 않은 행 (지원·제안 보냄)
/// · `hired` = 확정
/// · `closed` = 거절 · 만료
@immutable
class JobApplicantCounts {
  const JobApplicantCounts({
    required this.total,
    required this.waiting,
    required this.hired,
    required this.closed,
  });

  factory JobApplicantCounts.of(
    String jobId,
    Iterable<JobApplication> applications,
  ) {
    var total = 0;
    var waiting = 0;
    var hired = 0;
    var closed = 0;
    for (final application in applications) {
      if (application.jobId != jobId) continue;
      total++;
      if (application.status.isHired) {
        hired++;
      } else if (application.status.isOpen) {
        waiting++;
      } else {
        closed++;
      }
    }
    return JobApplicantCounts(
      total: total,
      waiting: waiting,
      hired: hired,
      closed: closed,
    );
  }

  static const empty = JobApplicantCounts(
    total: 0,
    waiting: 0,
    hired: 0,
    closed: 0,
  );

  final int total;
  final int waiting;
  final int hired;
  final int closed;

  /// 공고 카드의 '지원자 N명'
  String get cardLabel => '지원자 $total명';

  /// 현장 카드의 칩 — 전체와 대기를 함께 보여 숫자가 어긋나 보이지 않게 합니다.
  String get siteChipLabel =>
      waiting > 0 ? '지원자 $total명 · 대기 $waiting' : '지원자 $total명';
}

/// 체결 마감 공고에 찍는 체결자 공개 닉네임 줄 (2026-12-19 찬우 님 확정).
///
/// 최대 3명을 그대로 찍고 4명 이상이면 `외 N명`으로 축약합니다.
/// 예) `체결: 번개목수 · 한강기공 · 돌쇠 외 2명`
String filledNamesLabel(List<String> names) {
  final trimmed = [
    for (final n in names)
      if (n.trim().isNotEmpty) n.trim(),
  ];
  if (trimmed.isEmpty) return '';
  final head = trimmed.take(3).join(' · ');
  final rest = trimmed.length - 3;
  return rest > 0 ? '체결: $head 외 $rest명' : '체결: $head';
}

/// 그 공고로 **체결(확정)된 사람**의 공개 닉네임 — 지원 순서대로.
List<String> hiredWorkerNamesFor(
  String jobId,
  Iterable<JobApplication> applications,
) => [
  for (final a in applications)
    if (a.jobId == jobId && a.status.isHired) a.workerName,
];

/// 지원하기 결과 — 화면은 이 값으로 안내 문구만 고릅니다.
enum ApplyOutcome {
  applied,
  alreadyApplied,
  full,
  closed,
  gradeNotRecruited,

  /// 내 등급보다 높은 등급으로 지원하려 함 — 자기 등급 이하로만 내려서 지원합니다.
  gradeAboveProfile,
}

/// 등급 서열 — **기공 0(가장 높음) · 준공 1 · 초공 2(가장 낮음)**.
/// 모르는 등급은 99 (서열 비교에서 가장 낮게).
int gradeRankOf(String gradeLabel) => switch (gradeLabel.trim()) {
  '기공' => 0,
  '준공' => 1,
  '초공' => 2,
  _ => 99,
};

/// 워커가 그 공고에 **지원할 수 있는 등급** — 공고가 열어 둔 모집 등급 중
/// 내 등급 이하(기공 > 준공 > 초공)만, 높은 순으로 (2026-12-19 팀장 지시).
///
/// 예: 내 등급 기공 · 공고 `기공·준공` → [기공, 준공].
/// 내 등급 초공 · 공고 `기공` → [] (지원할 수 있는 등급 없음).
List<String> applicableApplyGrades(JobPostingMock job, String myTier) {
  const order = ['기공', '준공', '초공'];
  final mine = order.indexOf(myTier.trim());
  final start = mine < 0 ? 0 : mine;
  final open = job.recruitedGradeLevels.map((l) => l.label).toSet();
  return [
    for (var i = start; i < order.length; i++)
      if (open.contains(order[i])) order[i],
  ];
}

/// 지원 등급을 안 골랐을 때 기본값 — 내 등급 이하 모집 등급 중 가장 높은 것.
String defaultApplyGrade(JobPostingMock job, String myTier) {
  final options = applicableApplyGrades(job, myTier);
  if (options.isNotEmpty) return options.first;
  final recruited = job.recruitedGradeLevels;
  return recruited.isEmpty ? job.skillLevel.label : recruited.first.label;
}

/// 채용 결과
enum HireOutcome {
  hired,
  notHireable,

  /// 전체 정원이 찼다
  full,

  /// 그 지원자의 등급 자리가 찼다 (스펙 1.2 — 등급별 정원 체크)
  gradeFull,

  /// 그 공고가 모집하지 않는 등급의 지원자 — 채용하지 않습니다 (검수: 등급 불일치 채용)
  gradeNotRecruited,

  /// 인맥 제안이 아직 기술자 수락을 기다리는 중 — 수락 전에는 채용할 수 없다
  offerPending,

  /// 업체가 모집을 마감한 공고 — 남은 지원은 만료로 정리되고 채용하지 않는다
  /// (2026-12-19 조민2 검수 3).
  jobClosed,

  jobMissing,
}

/// 기술자가 '체결하기'(YES)를 눌렀을 때의 판정 결과.
///
/// 판정은 **누른 그 순간의 남은 자리**로만 합니다 — 보낸 시각·지난 시간은 보지 않습니다.
enum OfferAcceptOutcome {
  /// 자리가 남아 있어 확정 — 계약과 스케줄 배치가 생깁니다.
  confirmed,

  /// 누르는 사이 자리가 먼저 찼다 — 상태는 '만료'(사유 '이미 체결된 건'), 계약은 없습니다.
  alreadyFilled,

  /// 이미 확정·거절·만료된 지원이라 누를 수 없다.
  notOfferable,

  /// 공고를 찾을 수 없다.
  jobMissing,

  /// 그 공고가 모집하지 않는 등급의 제안 — 확정하지 않고 제안도 살려 둡니다.
  gradeNotRecruited,
}

/// 기술자가 제안을 거절했을 때의 결과.
enum OfferDeclineOutcome { declined, notOfferable }
