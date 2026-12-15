import 'package:flutter/foundation.dart';

/// 지원 상태 — 기술자 '내 지원 현황'과 업체 '지원자 관리'가 **같은 값**을 씁니다.
///
/// 한 기기·한 계정 목업이라 지원 한 건은 양쪽 화면에서 같은 행입니다.
/// 채용하면 이 값이 [hired]로 바뀌고, 정원이 차면 남은 지원이 [expired]로 내려갑니다.
///
/// (스키마 후보: job_applications.status — applied / offered / hired / rejected / expired)
enum ApplicationStatus {
  applied('지원'),
  offered('제안 받음'),
  hired('확정'),
  rejected('거절'),
  expired('만료');

  const ApplicationStatus(this.label);

  /// 배지에 찍는 말 — 목록·카드가 이 글자만 씁니다.
  final String label;

  /// 아직 끝나지 않은 지원 — 취소도, 채용·거절도 이 상태에서만 됩니다.
  bool get isOpen => this == ApplicationStatus.applied || this == ApplicationStatus.offered;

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

  JobApplication copyWith({ApplicationStatus? status}) => JobApplication(
        id: id,
        jobId: jobId,
        workerName: workerName,
        trade: trade,
        techTier: techTier,
        phone: phone,
        intro: intro,
        appliedAt: appliedAt,
        status: status ?? this.status,
      );
}

/// 채용으로 맺어진 목업 계약 한 건.
///
/// 채용을 누르면 지원이 '확정'이 되고, 이 계약이 생겨 **업체 스케줄의 그 현장·날짜**에
/// 그 기술자가 배치됩니다. (스키마 후보: contracts + contract_days)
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
  final int dailyWage;

  bool coversDay(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final s = DateTime(startDate.year, startDate.month, startDate.day);
    final e = DateTime(endDate.year, endDate.month, endDate.day);
    return !d.isBefore(s) && !d.isAfter(e);
  }
}

/// 지원하기 결과 — 화면은 이 값으로 안내 문구만 고릅니다.
enum ApplyOutcome { applied, alreadyApplied, full }

/// 채용 결과
enum HireOutcome { hired, notHireable, full, jobMissing }
