import 'package:flutter/foundation.dart';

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

  /// 제안이 아직 답을 기다리는 중인가.
  bool get isOfferPending => status == ApplicationStatus.offered;

  JobApplication copyWith({
    ApplicationStatus? status,
    DateTime? offerSentAt,
    ApplicationExpireReason? expireReason,
    bool clearOfferSentAt = false,
    int? offerOrder,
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

  bool get paymentSent => paymentSentAt != null;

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
  List<DateTime> get unpaidDays => days.where((day) => !isPaidOn(day)).toList();

  ContractMock copyWith({
    Map<DateTime, DateTime>? paidConfirmedAt,
    DateTime? paymentRequestedAt,
    double? poom,
    Map<DateTime, double>? workDays,
    bool? noShow,
    String? paymentSentMethod,
    DateTime? paymentSentAt,
  }) => ContractMock(
    id: id,
    jobId: jobId,
    siteId: siteId,
    workerName: workerName,
    workerPhone: workerPhone,
    trade: trade,
    startDate: startDate,
    endDate: endDate,
    dailyWage: dailyWage,
    employerName: employerName,
    employerPhone: employerPhone,
    techTier: techTier,
    isMockPlacement: isMockPlacement,
    poom: poom ?? this.poom,
    workDays: workDays ?? this.workDays,
    paidConfirmedAt: paidConfirmedAt ?? this.paidConfirmedAt,
    paymentRequestedAt: paymentRequestedAt ?? this.paymentRequestedAt,
    noShow: noShow ?? this.noShow,
    paymentSentMethod: paymentSentMethod ?? this.paymentSentMethod,
    paymentSentAt: paymentSentAt ?? this.paymentSentAt,
  );
}

/// 지원하기 결과 — 화면은 이 값으로 안내 문구만 고릅니다.
enum ApplyOutcome { applied, alreadyApplied, full }

/// 채용 결과
enum HireOutcome {
  hired,
  notHireable,

  /// 전체 정원이 찼다
  full,

  /// 그 지원자의 등급 자리가 찼다 (스펙 1.2 — 등급별 정원 체크)
  gradeFull,

  /// 인맥 제안이 아직 기술자 수락을 기다리는 중 — 수락 전에는 채용할 수 없다
  offerPending,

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
}

/// 기술자가 제안을 거절했을 때의 결과.
enum OfferDeclineOutcome { declined, notOfferable }
