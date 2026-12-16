// UI에 보이는 필드 = 이후 DB 스키마 후보.
// 지금은 목업 전용 DTO이며 Supabase와 연결하지 않습니다.

/// 닉네임 덩어리 (랭킹/공고/인맥 공통)
class NicknameBundleData {
  const NicknameBundleData({
    required this.profileId,
    required this.nickname,
    required this.totalContracts,
    required this.totalHiredCount,
    required this.rating,
    this.representativeBadge = '',
    this.topPartnerships = const [],
  });

  /// 프로필 ID (스키마 후보: profiles.id)
  final String profileId;

  /// 닉네임 (스키마 후보: profiles.nickname)
  final String nickname;

  /// 대표 칭호 배지 — My 페이지용. 구인공고 카드 한 줄에는 노출하지 않음.
  final String representativeBadge;

  /// 체결: 구인공고를 올려 성사된 공고 건수
  final int totalContracts;

  /// 총 구인: 체결을 통해 고용한 누적 인원수
  final int totalHiredCount;

  /// 평점 10점 만점 (스키마 후보: ranking_snapshot.rating)
  final double rating;

  /// 재고용 우수 상위 파트너 (팝오버용)
  final List<PartnershipSnapshot> topPartnerships;
}

class PartnershipSnapshot {
  const PartnershipSnapshot({
    required this.companyName,
    required this.contractCount,
    required this.ratingByCompany,
  });

  /// 업체명 (스키마 후보: companies.name 또는 스냅샷)
  final String companyName;

  /// 해당 업체와의 체결 수
  final int contractCount;

  /// 해당 업체가 준 평점
  final double ratingByCompany;
}

/// 기술 등급 (초공 / 준공 / 기공)
enum SkillLevel {
  junior('초공'),
  mid('준공'),
  senior('기공');

  const SkillLevel(this.label);
  final String label;
}

/// 현장 한마디 (스키마 후보: site_comments)
class SiteCommentMock {
  const SiteCommentMock({
    required this.id,
    required this.authorNickname,
    required this.content,
    this.parentId,
    this.isAuthorReply = false,
  });

  /// 댓글 ID (스키마 후보: site_comments.comment_id)
  final String id;

  /// 작성자 닉네임 표시용
  final String authorNickname;

  /// 본문 — 최대 20자 (스키마 후보: site_comments.content)
  final String content;

  /// 대댓글 부모 ID (스키마 후보: site_comments.parent_comment_id)
  final String? parentId;

  /// 공고 게시자 답글 여부 (스키마 후보: site_comments.is_author_reply)
  final bool isAuthorReply;
}

/// 등급별 모집 요건 (등록 02 → 카드 펼침)
class GradeRequirement {
  const GradeRequirement({
    required this.skillLevel,
    required this.headcount,
    required this.dailyWageWon,
  });

  final SkillLevel skillLevel;
  final int headcount;
  final int dailyWageWon;
}

/// 공고 상태 — 정원이 차면 자동 마감(`filled`), 근무일이 지나면 마감(`closed`).
/// (스키마 후보: job_posts.status)
enum JobPostStatus {
  open('공고 중'),
  closed('마감'),
  filled('정원 충족');

  const JobPostStatus(this.label);

  final String label;
}

/// 구인공고 카드에 쓰는 목업
class JobPostingMock {
  const JobPostingMock({
    required this.id,
    required this.siteName,
    required this.tradeName,
    required this.region,
    required this.skillLevel,
    required this.headcount,
    required this.dailyWage,
    required this.workStartDate,
    required this.workEndDate,
    required this.description,
    required this.equipmentNeeded,
    required this.employer,
    this.isUrgent = false,
    this.viewCount = 0,
    this.supportCount = 0,
    this.comments = const [],
    this.addressDetail = '',
    this.gradeRequirements = const [],
    this.recruitAsTeam = false,
    this.offerDailyWage = true,
    this.workStartTime = '08:00',
    this.workEndTime = '17:00',
    this.paymentMethods = const [],
    this.employerName = '',
    this.employerPhone = '',
    this.siteId = '',
    this.round = 1,
    this.status = JobPostStatus.open,
    this.parkingAvailable,
    this.mealProvided,
    this.latitude,
    this.longitude,
  });

  /// 공고 ID (스키마 후보: job_postings.id)
  final String id;

  /// 현장명 (스키마 후보: job_postings.site_name / sites.name)
  final String siteName;

  /// 공정명 (스키마 후보: trades.name / job_postings.trade_code)
  final String tradeName;

  /// 지역 (스키마 후보: job_postings.region) — 구/동 공개
  final String region;

  /// 상세 주소 — 카드 미노출, 체결 후 공개
  final String addressDetail;

  /// 기술 등급 (스키마 후보: job_postings.skill_level) — 접힌 카드 대표 칩
  final SkillLevel skillLevel;

  /// 모집 인원 합계 (스키마 후보: job_postings.headcount)
  final int headcount;

  /// 최고 일당 원 (정렬·접힌 카드 표시)
  final int dailyWage;

  /// 등급별 모집 상세
  final List<GradeRequirement> gradeRequirements;

  final bool recruitAsTeam;
  final bool offerDailyWage;

  /// 공사 시작일 (스키마 후보: job_postings.work_start_date)
  final DateTime workStartDate;

  /// 공사 종료일 (스키마 후보: job_postings.work_end_date)
  final DateTime workEndDate;

  /// HH:mm
  final String workStartTime;
  final String workEndTime;

  /// 상세 설명 (스키마 후보: job_postings.description)
  final String description;

  /// 준비물 목록 (스키마 후보: job_postings.equipment_needed[])
  final List<String> equipmentNeeded;

  /// 지급 일정
  final List<String> paymentMethods;

  /// 구인자 — 펼침 안내용 (연락처는 정책상 미노출)
  final String employerName;
  final String employerPhone;

  /// 어느 현장의 공고인가 (급구 공고는 비어 있을 수 있습니다 — 스펙 1.1)
  final String siteId;

  /// 구인 차수 — 1차·2차·3차… (스펙 2.1.3)
  final int round;

  /// 공고 상태 (스펙 1.1: 정원 충족 시 자동 마감)
  final JobPostStatus status;

  /// 주차 가능 여부 — 선택 입력 (null = 안 고름)
  final bool? parkingAvailable;

  /// 식사 제공 여부 — 선택 입력 (null = 안 고름)
  final bool? mealProvided;

  /// 주소 입력 시 함께 저장하는 좌표 (스펙 2.1.4, 지금은 목업)
  final double? latitude;
  final double? longitude;

  bool get isOpen => status == JobPostStatus.open;

  JobPostingMock copyWith({
    String? id,
    String? siteName,
    String? tradeName,
    String? region,
    String? addressDetail,
    SkillLevel? skillLevel,
    int? headcount,
    int? dailyWage,
    List<GradeRequirement>? gradeRequirements,
    bool? recruitAsTeam,
    DateTime? workStartDate,
    DateTime? workEndDate,
    String? workStartTime,
    String? workEndTime,
    String? description,
    List<String>? equipmentNeeded,
    List<String>? paymentMethods,
    String? employerName,
    String? employerPhone,
    String? siteId,
    int? round,
    JobPostStatus? status,
    bool? parkingAvailable,
    bool? mealProvided,
    bool clearParking = false,
    bool clearMeal = false,
    double? latitude,
    double? longitude,
  }) {
    return JobPostingMock(
      id: id ?? this.id,
      siteName: siteName ?? this.siteName,
      tradeName: tradeName ?? this.tradeName,
      region: region ?? this.region,
      addressDetail: addressDetail ?? this.addressDetail,
      skillLevel: skillLevel ?? this.skillLevel,
      headcount: headcount ?? this.headcount,
      dailyWage: dailyWage ?? this.dailyWage,
      gradeRequirements: gradeRequirements ?? this.gradeRequirements,
      recruitAsTeam: recruitAsTeam ?? this.recruitAsTeam,
      offerDailyWage: offerDailyWage,
      workStartDate: workStartDate ?? this.workStartDate,
      workEndDate: workEndDate ?? this.workEndDate,
      workStartTime: workStartTime ?? this.workStartTime,
      workEndTime: workEndTime ?? this.workEndTime,
      description: description ?? this.description,
      equipmentNeeded: equipmentNeeded ?? this.equipmentNeeded,
      paymentMethods: paymentMethods ?? this.paymentMethods,
      employerName: employerName ?? this.employerName,
      employerPhone: employerPhone ?? this.employerPhone,
      employer: employer,
      isUrgent: isUrgent,
      viewCount: viewCount,
      supportCount: supportCount,
      comments: comments,
      siteId: siteId ?? this.siteId,
      round: round ?? this.round,
      status: status ?? this.status,
      parkingAvailable: clearParking
          ? null
          : (parkingAvailable ?? this.parkingAvailable),
      mealProvided: clearMeal ? null : (mealProvided ?? this.mealProvided),
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }

  /// 등록 업체 닉네임 덩어리
  final NicknameBundleData employer;

  /// 긴급 여부 (스키마 후보: job_postings.is_urgent)
  final bool isUrgent;

  /// 조회수 (스키마 후보: job_posts.view_count)
  final int viewCount;

  /// 지원자 수 (스키마 후보: job_posts.support_count)
  final int supportCount;

  /// 현장 한마디 목록 (스키마 후보: site_comments)
  final List<SiteCommentMock> comments;

  /// 펼침 카드용 — gradeRequirements 없으면 단일 등급으로 표시
  List<GradeRequirement> get effectiveGradeRequirements {
    if (gradeRequirements.isNotEmpty) return gradeRequirements;
    if (headcount <= 0) return const [];
    return [
      GradeRequirement(
        skillLevel: skillLevel,
        headcount: headcount,
        dailyWageWon: dailyWage,
      ),
    ];
  }
}

/// 필터바 상태
class JobBoardFilter {
  const JobBoardFilter({this.trade, this.region, this.skillLevel});

  final String? trade;
  final String? region;

  /// 기술 등급 필터 (초공/준공/기공). null이면 전체.
  final SkillLevel? skillLevel;

  JobBoardFilter copyWith({
    String? trade,
    String? region,
    SkillLevel? skillLevel,
    bool clearTrade = false,
    bool clearRegion = false,
    bool clearSkillLevel = false,
  }) {
    return JobBoardFilter(
      trade: clearTrade ? null : (trade ?? this.trade),
      region: clearRegion ? null : (region ?? this.region),
      skillLevel: clearSkillLevel ? null : (skillLevel ?? this.skillLevel),
    );
  }
}

/// 인맥 장부 등급 (스키마 후보: directory_entries.grade A/B/C)
enum DirectoryGrade {
  ace('에이스', 'A'),
  reserve('예비', 'B'),
  normal('일반', 'C');

  const DirectoryGrade(this.label, this.code);

  final String label;
  final String code;
}

/// 인맥 장부 한 줄 (스키마 후보: directory_entries + users + worker_profiles)
class DirectoryContactMock {
  const DirectoryContactMock({
    required this.workerId,
    required this.nickname,
    required this.tradeCode,
    required this.techTier,
    required this.phone,
    required this.grade,
    this.memo = '',
    this.lastWorked,
    this.contractCount = 0,
  });

  final String workerId;
  final String nickname;

  /// 공종 (스키마 후보: worker_profiles.trade_code)
  final String tradeCode;

  /// 기술 등급 (초공/준공/기공)
  final String techTier;

  final String phone;
  final DirectoryGrade grade;

  /// 장부 메모 (스키마 후보: directory_entries.memo)
  final String memo;

  /// 마지막으로 함께 일한 날 (스키마 후보: directory_entries.last_worked)
  final DateTime? lastWorked;

  /// 함께한 체결 건수 (스키마 후보: contracts 집계)
  final int contractCount;
}

/// 캘린더 팝오버용 가용/배정 날짜
class ScheduleDayMark {
  const ScheduleDayMark({required this.date, required this.isAvailable});

  final DateTime date;
  final bool isAvailable;
}

/// 현장 하위 공정 (스키마 후보: order_project_trades)
class SiteProcessMock {
  const SiteProcessMock({
    required this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
    this.colorOverrideArgb,
    this.seniorHeadcount = 0,
    this.midHeadcount = 0,
    this.juniorHeadcount = 0,
    this.seniorWageWon = 250000,
    this.midWageWon = 200000,
    this.juniorWageWon = 150000,
    this.materialCostWon = 0,
    this.plannedDays = 0,
  });

  final String id;
  final String name;

  /// null이면 `AppColors.colorForProcess(name)`, 있으면 사용자 지정 ARGB
  final int? colorOverrideArgb;
  final DateTime startDate;
  final DateTime endDate;
  final int seniorHeadcount;
  final int midHeadcount;
  final int juniorHeadcount;

  /// 등급별 예상 일당 (스펙 2.1.1 — 상세 설정에서 입력)
  final int seniorWageWon;
  final int midWageWon;
  final int juniorWageWon;

  /// 자재비 (스펙 2.1.1 — 총 공사 금액 시뮬레이션에 더함)
  final int materialCostWon;

  /// 팔레트에서 실제로 칠한 날수. 0이면 달력 기간(첫날~마지막 날)을 씁니다.
  final int plannedDays;

  int get totalHeadcount => seniorHeadcount + midHeadcount + juniorHeadcount;

  /// 이 공정의 일수 — 칠한 날수가 있으면 그 값, 없으면 첫날~마지막 날.
  int get days {
    if (plannedDays > 0) return plannedDays;
    return DateTime(endDate.year, endDate.month, endDate.day)
            .difference(
              DateTime(startDate.year, startDate.month, startDate.day),
            )
            .inDays +
        1;
  }

  /// 일당 합계 (기공·준공·초공 인원 × 일당)
  int get dailyLaborWon =>
      seniorHeadcount * seniorWageWon +
      midHeadcount * midWageWon +
      juniorHeadcount * juniorWageWon;

  /// 이 공정 인건비 = 일당 합계 × 일수
  int get laborCostWon => dailyLaborWon * (days < 1 ? 1 : days);

  /// 인건비 + 자재비
  int get totalCostWon => laborCostWon + materialCostWon;

  SiteProcessMock copyWith({
    DateTime? startDate,
    DateTime? endDate,
    int? colorOverrideArgb,
    bool clearColorOverride = false,
    int? seniorHeadcount,
    int? midHeadcount,
    int? juniorHeadcount,
    int? seniorWageWon,
    int? midWageWon,
    int? juniorWageWon,
    int? materialCostWon,
    int? plannedDays,
  }) {
    return SiteProcessMock(
      id: id,
      name: name,
      colorOverrideArgb: clearColorOverride
          ? null
          : (colorOverrideArgb ?? this.colorOverrideArgb),
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      seniorHeadcount: seniorHeadcount ?? this.seniorHeadcount,
      midHeadcount: midHeadcount ?? this.midHeadcount,
      juniorHeadcount: juniorHeadcount ?? this.juniorHeadcount,
      seniorWageWon: seniorWageWon ?? this.seniorWageWon,
      midWageWon: midWageWon ?? this.midWageWon,
      juniorWageWon: juniorWageWon ?? this.juniorWageWon,
      materialCostWon: materialCostWon ?? this.materialCostWon,
      plannedDays: plannedDays ?? this.plannedDays,
    );
  }
}

/// 현장 일지 한 줄 (스펙 2.1.1 — `project_work_logs`, v1은 텍스트만)
class WorkLogMock {
  const WorkLogMock({
    required this.id,
    required this.siteId,
    required this.date,
    required this.memo,
  });

  final String id;
  final String siteId;
  final DateTime date;
  final String memo;
}

/// 공종 프리셋 — 자주 쓰는 공정 구성을 저장·불러오기 (스펙 2.1.1, `trade_presets`)
class TradePreset {
  const TradePreset({
    required this.id,
    required this.name,
    required this.trades,
  });

  final String id;
  final String name;
  final List<String> trades;
}

/// 업체 스케줄 현장 카드·무지개 타임라인 목업 (스키마 후보: order_projects)
class EmployerSiteMock {
  const EmployerSiteMock({
    required this.id,
    required this.siteName,
    required this.startDate,
    required this.endDate,
    required this.rainbowIndex,
    this.address = '',
    this.clientName = '',
    this.clientPhone = '',
    this.processes = const [],
    this.progressPercent = 0,
    this.elapsedDays = 0,
    this.remainingDays = 0,
    this.activeTrade = '',
    this.headcountToday = 0,
    this.seniorActual = 0,
    this.seniorPlanned = 0,
    this.midActual = 0,
    this.midPlanned = 0,
    this.juniorActual = 0,
    this.juniorPlanned = 0,
    this.seniorManDaysActual = 0,
    this.seniorManDaysPlanned = 0,
    this.midManDaysActual = 0,
    this.midManDaysPlanned = 0,
    this.juniorManDaysActual = 0,
    this.juniorManDaysPlanned = 0,
    this.budgetWon = 0,
    this.spentWon = 0,
    this.laborCostsByTrade = const [],
    this.topTradeShares = const [],
    this.confirmedProcessNames = const [],
    this.waitingApplicants = 0,
    this.acceptedContacts = 0,
    this.lifecycleBadge = '🚧 공정진행',
    this.awaitingPayment = false,
    this.jobId = '',
  });

  final String id;
  final String siteName;
  final DateTime startDate;
  final DateTime endDate;

  /// 0~19 → [SiteColorPalette] (DB 컬럼 `rainbow_color_index` 레거시명)
  final int rainbowIndex;

  /// UI용 별칭 — [rainbowIndex]와 동일
  int get colorIndex => rainbowIndex;

  final String address;
  final String clientName;
  final String clientPhone;

  /// 등록된 공정 목록 — 비어 있으면 인력배치 비활성
  final List<SiteProcessMock> processes;

  final int progressPercent;
  final int elapsedDays;
  final int remainingDays;
  final String activeTrade;
  final int headcountToday;
  final int seniorActual;
  final int seniorPlanned;
  final int midActual;
  final int midPlanned;
  final int juniorActual;
  final int juniorPlanned;

  /// 등급별 투입 품수 목업 (실제/계획)
  final int seniorManDaysActual;
  final int seniorManDaysPlanned;
  final int midManDaysActual;
  final int midManDaysPlanned;
  final int juniorManDaysActual;
  final int juniorManDaysPlanned;

  final int budgetWon;
  final int spentWon;

  /// 공정별 노무비 목업 (상세 통계·비중 막대)
  final List<({String trade, int won})> laborCostsByTrade;

  final List<({String trade, int percent})> topTradeShares;

  /// 공정별 인원 투입 확인에 체크된 공정명
  final List<String> confirmedProcessNames;

  final int waitingApplicants;
  final int acceptedContacts;
  final String lifecycleBadge;

  /// 입금 확인을 기다리는 현장인가 — 이 현장 카드에만 '입금 확인 요청' 버튼이 붙습니다.
  /// (스키마 후보: sites.payment_status = 'awaiting_confirm')
  final bool awaitingPayment;

  /// 이 현장으로 낸 구인 공고 id — 현장 카드의 '지원자 N명 대기'가 이 공고의
  /// 지원자 관리 화면으로 가는 열쇠입니다. 비어 있으면 같은 현장 이름의 공고를
  /// 찾습니다(채용으로 현장이 생길 때 공고와 같은 이름으로 만들어집니다).
  /// (스키마 후보: job_postings.site_id)
  final String jobId;

  bool get hasProcesses => processes.isNotEmpty;

  int get totalActualHeadcount => seniorActual + midActual + juniorActual;

  int get totalPlannedHeadcount => seniorPlanned + midPlanned + juniorPlanned;

  int get totalManDaysPlanned =>
      seniorManDaysPlanned + midManDaysPlanned + juniorManDaysPlanned;

  int get totalManDaysActual =>
      seniorManDaysActual + midManDaysActual + juniorManDaysActual;

  int get totalDays => endDate.difference(startDate).inDays + 1;

  int manDaysSharePercent(int planned) {
    final total = totalManDaysPlanned;
    if (total <= 0) return 0;
    return ((planned / total) * 100).round();
  }

  bool coversDay(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final s = DateTime(startDate.year, startDate.month, startDate.day);
    final e = DateTime(endDate.year, endDate.month, endDate.day);
    return !d.isBefore(s) && !d.isAfter(e);
  }

  EmployerSiteMock copyWith({
    String? siteName,
    DateTime? startDate,
    DateTime? endDate,
    String? address,
    String? clientName,
    String? clientPhone,
    List<SiteProcessMock>? processes,
    String? activeTrade,
    int? progressPercent,
    int? elapsedDays,
    int? remainingDays,
    List<String>? confirmedProcessNames,
    int? rainbowIndex,
    String? jobId,
    int? seniorPlanned,
    int? midPlanned,
    int? juniorPlanned,
    int? seniorManDaysPlanned,
    int? midManDaysPlanned,
    int? juniorManDaysPlanned,
    int? budgetWon,
  }) => EmployerSiteMock(
    id: id,
    siteName: siteName ?? this.siteName,
    startDate: startDate ?? this.startDate,
    endDate: endDate ?? this.endDate,
    rainbowIndex: rainbowIndex ?? this.rainbowIndex,
    address: address ?? this.address,
    clientName: clientName ?? this.clientName,
    clientPhone: clientPhone ?? this.clientPhone,
    processes: processes ?? this.processes,
    progressPercent: progressPercent ?? this.progressPercent,
    elapsedDays: elapsedDays ?? this.elapsedDays,
    remainingDays: remainingDays ?? this.remainingDays,
    activeTrade: activeTrade ?? this.activeTrade,
    headcountToday: headcountToday,
    seniorActual: seniorActual,
    seniorPlanned: seniorPlanned ?? this.seniorPlanned,
    midActual: midActual,
    midPlanned: midPlanned ?? this.midPlanned,
    juniorActual: juniorActual,
    juniorPlanned: juniorPlanned ?? this.juniorPlanned,
    seniorManDaysActual: seniorManDaysActual,
    seniorManDaysPlanned: seniorManDaysPlanned ?? this.seniorManDaysPlanned,
    midManDaysActual: midManDaysActual,
    midManDaysPlanned: midManDaysPlanned ?? this.midManDaysPlanned,
    juniorManDaysActual: juniorManDaysActual,
    juniorManDaysPlanned: juniorManDaysPlanned ?? this.juniorManDaysPlanned,
    budgetWon: budgetWon ?? this.budgetWon,
    spentWon: spentWon,
    laborCostsByTrade: laborCostsByTrade,
    topTradeShares: topTradeShares,
    confirmedProcessNames: confirmedProcessNames ?? this.confirmedProcessNames,
    waitingApplicants: waitingApplicants,
    acceptedContacts: acceptedContacts,
    lifecycleBadge: lifecycleBadge,
    awaitingPayment: awaitingPayment,
    jobId: jobId ?? this.jobId,
  );
}

/// 기술자 본인의 출역 한 줄 — "그날 어느 업체·현장에서 얼마나 일했나".
///
/// 업체 달력의 [EmployerSiteMock]이 '현장 계획'이라면, 이쪽은 기술자가 실제로
/// 일한 날의 장부입니다. 화면은 이 목록을 읽기만 하고 고치지 않습니다.
/// (스키마 후보: contracts + contract_days — 업체가 배정한 날짜 그대로)
class WorkerShiftMock {
  const WorkerShiftMock({
    required this.id,
    required this.companyName,
    required this.employerPhone,
    required this.siteName,
    required this.processName,
    required this.date,
    required this.poom,
    required this.dailyWage,
    required this.colorIndex,
    this.paid = false,
    this.contractId = '',
    this.paidConfirmedAt,
    this.paymentRequested = false,
  });

  final String id;

  /// 부른 업체 이름 — 기술자는 현장보다 업체를 먼저 봅니다.
  final String companyName;

  /// 업체 연락처. 비어 있으면 화면에서 전화 버튼을 숨깁니다.
  final String employerPhone;

  final String siteName;

  /// 그날 맡은 공정 (목공·문틀·중문 …)
  final String processName;

  /// 출역한 날 (시각은 버립니다)
  final DateTime date;

  /// 그날 품수 — 하루를 둘로 나눠 두 현장을 뛰면 0.5씩
  final double poom;

  /// 하루(1품) 기준 노임
  final int dailyWage;

  /// 현장 막대 색 — 업체 달력과 같은 [SiteColorPalette] 인덱스
  final int colorIndex;

  /// 입금 확인 완료 여부 (false = 체결 예정)
  final bool paid;

  /// 어느 계약에서 나온 줄인가 — [입금 확인]은 이 계약의 그 날을 바꿉니다.
  /// (계약 없이 만든 목업 줄이면 비어 있습니다)
  final String contractId;

  /// 입금 확인을 누른 시각 (안 눌렀으면 null)
  final DateTime? paidConfirmedAt;

  /// 업체가 이 현장의 입금 확인을 요청했나
  final bool paymentRequested;

  /// 그날 이 현장에서 받을 노임
  int get amount => (poom * dailyWage).round();

  DateTime get day => DateTime(date.year, date.month, date.day);

  bool isOn(DateTime other) =>
      date.year == other.year &&
      date.month == other.month &&
      date.day == other.day;
}
