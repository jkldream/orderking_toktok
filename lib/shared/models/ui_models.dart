// UI에 보이는 필드 = 이후 DB 스키마 후보.
// 지금은 목업 전용 DTO이며 Supabase와 연결하지 않습니다.
import 'package:flutter/foundation.dart';

/// 닉네임 덩어리의 주체 — 업체는 입금·품수, 기술자는 체결·취소·재고용 (스펙 1.9)
enum BundleRole {
  employer('업체'),
  worker('워커');

  const BundleRole(this.label);

  final String label;
}

/// 닉네임 덩어리 (랭킹/공고/인맥 공통) — **객관적 사실 숫자만** 표시합니다.
///
/// 스펙 1.9(확정, v1 필수): 별점·평점·칭호는 없다.
/// - 업체: 누적 구인 수(명) · 입금 완료(건) · 미지불(건) — 품수 표기는 쓰지 않습니다
///   (스펙 v1.12.1 1.9·2.2: 누적 구인 수 → 입금 완료 → 미지불)
/// - 기술자: 체결 건수 · 취소 건수 · 재고용 건수
/// (스키마 후보: `user_stats_snapshot`)
class NicknameBundleData {
  const NicknameBundleData({
    required this.profileId,
    required this.nickname,
    this.role = BundleRole.employer,
    this.paidCompletedCount = 0,
    this.unpaidCount = 0,
    this.totalRecruitCount = 0,
    this.contractCount = 0,
    this.cancelCount = 0,
    this.rehireCount = 0,
    this.statsMonth = '',
    this.internalScoreAvg,
    this.internalScoreCount = 0,
    this.monthAvailability = const <ScheduleDayMark>[],
    this.historyStamps = const <BundleHistoryStamp>[],
  });

  /// 프로필 ID (스키마 후보: profiles.id)
  final String profileId;

  /// 닉네임 (스키마 후보: profiles.nickname)
  final String nickname;

  /// 표시 주체 — 업체 / 기술자
  final BundleRole role;

  /// 업체 — 입금 완료 건수
  final int paidCompletedCount;

  /// 업체 — **미지불** 건수 (약속한 지급 기한 경과 다음 날부터 카운트, 스펙 1.4)
  final int unpaidCount;

  /// 업체 — **누적 구인 수**(명) = 계약 당시 구한 사람 수 합계
  /// (공사 기간·품수는 곱하지 않습니다 — 스펙 1.9, DB `total_recruit_count`)
  final int totalRecruitCount;

  /// 기술자 — 체결 건수
  final int contractCount;

  /// 기술자 — 취소 건수 (정상 이력은 영구, 실수 기록은 최근 1년만 집계)
  final int cancelCount;

  /// 기술자 — 재고용 건수 (같은 업체와 2회 이상 체결한 횟수)
  final int rehireCount;

  /// 집계 기준 월 (예: '2026-12')
  final String statsMonth;

  /// 비공개 내부 평가 점수 (스펙 1.8, 업체 장부가 만드는 값) — 없으면 null
  final double? internalScoreAvg;
  final int internalScoreCount;

  /// 이번 달 달력 가용 표시 (스펙 1.9) — 일정 내용은 없이, 있는 날/빈 날만
  final List<ScheduleDayMark> monthAvailability;

  /// 이력 타임스탬프 — 공개로 둔 사람만 상세 팝오버에 활동 시각을 보여 줍니다
  /// (스펙 3.5 이력 타임스탬프 공개/비공개 선택)
  final List<BundleHistoryStamp> historyStamps;

  /// 가용 달력만 갈아 끼우기 — 내 달력(내 스케줄)과 같은 출처로 맞춥니다.
  /// (스펙 3.2: 가용일 표시는 업체가 보는 닉네임 덩어리 달력과 일관되게)
  NicknameBundleData withAvailability(List<ScheduleDayMark> marks) =>
      NicknameBundleData(
        profileId: profileId,
        nickname: nickname,
        role: role,
        paidCompletedCount: paidCompletedCount,
        unpaidCount: unpaidCount,
        totalRecruitCount: totalRecruitCount,
        contractCount: contractCount,
        cancelCount: cancelCount,
        rehireCount: rehireCount,
        statsMonth: statsMonth,
        internalScoreAvg: internalScoreAvg,
        internalScoreCount: internalScoreCount,
        monthAvailability: marks,
        historyStamps: historyStamps,
      );

  /// 이력 타임스탬프만 갈아 끼우기 — 공개로 둔 사람에게만 넘깁니다 (스펙 3.5)
  NicknameBundleData withHistory(List<BundleHistoryStamp> stamps) =>
      NicknameBundleData(
        profileId: profileId,
        nickname: nickname,
        role: role,
        paidCompletedCount: paidCompletedCount,
        unpaidCount: unpaidCount,
        totalRecruitCount: totalRecruitCount,
        contractCount: contractCount,
        cancelCount: cancelCount,
        rehireCount: rehireCount,
        statsMonth: statsMonth,
        internalScoreAvg: internalScoreAvg,
        internalScoreCount: internalScoreCount,
        monthAvailability: monthAvailability,
        historyStamps: stamps,
      );

  /// 업체 — **총 누적 체결 건수** = 정산 대상 계약 수(입금 완료 + 미지불).
  int get employerContractCount => paidCompletedCount + unpaidCount;

  /// 평소 표시 — 사실 숫자 한 줄 (스펙 v1.12.1 1.9·2.2 — 품수 표기 없음)
  String get headline => role == BundleRole.employer
      ? '누적 구인 $totalRecruitCount명'
            ' · 입금 완료 $paidCompletedCount건 · 미지불 $unpaidCount건'
      : '체결 $contractCount건 · 취소 $cancelCount건 · 재고용 $rehireCount건';

  /// 평소 표시를 **항목별로 나눈 목록** — 좁은 화면에서도 숫자 묶음 중간이
  /// 잘려 줄이 바뀌지 않게 합니다 (2026-12-17 구름이 1차 검수).
  /// 화면은 항목 사이에서만 줄을 바꿉니다.
  List<String> get headlineFacts => role == BundleRole.employer
      ? [
          '누적 구인 $totalRecruitCount명',
          '입금 완료 $paidCompletedCount건',
          '미지불 $unpaidCount건',
        ]
      : ['체결 $contractCount건', '취소 $cancelCount건', '재고용 $rehireCount건'];

  /// 터치/호버 시 상세 팝오버에 보여 줄 항목
  /// (스펙 v1.12.1 1.9 — 누적 구인 수 → 입금 완료 → 미지불, 품수 제외)
  List<({String label, String value})> get factRows =>
      role == BundleRole.employer
      ? [
          (label: '누적 구인 수', value: '$totalRecruitCount명'),
          (label: '입금 완료', value: '$paidCompletedCount건'),
          (label: '미지불', value: '$unpaidCount건'),
        ]
      : [
          (label: '체결', value: '$contractCount건'),
          (label: '취소 (최근 1년)', value: '$cancelCount건'),
          (label: '재고용', value: '$rehireCount건'),
        ];
}

/// 닉네임 덩어리 상세에 보여 주는 이력 타임스탬프 한 줄 (스펙 3.5)
@immutable
class BundleHistoryStamp {
  const BundleHistoryStamp({required this.at, required this.label});

  final DateTime at;
  final String label;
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

/// 현장 진행 단계 — **오늘**과 공사 기간·마감 기록으로 계산합니다.
///
/// 목업의 고정 숫자(`elapsedDays`)를 쓰지 않고 날짜에서 다시 세우는 이유는,
/// 기간이 지난 현장이 '진행 중'으로 남는 문제(구름이 추가 검수)를 없애기 위해서입니다.
/// (스키마: order_projects.start_date·end_date, 마감은 앱 상태로만 둡니다)
enum SitePhase {
  upcoming('공사 예정'),
  inProgress('진행 중'),
  ended('공사 완료'),
  closed('마감');

  const SitePhase(this.label);

  final String label;
}

/// 공고가 들어온 입구 — 어느 입구로 시작해도 같은 현장·공종 장부로 모입니다
/// (스펙 0.4·1.1, v1.9.0 / DB `job_posts.entry_path`).
///
/// - [board] 게시판 `[구인공고 추가]` — **무조건 공개**
/// - [network] 인맥 다이렉트 `[일 보내기]` — 비공개 공고는 이 입구에서만
/// - [schedule] 월 달력·인력배치 `[구인공고 올리기]` — 공개
enum JobEntryPath {
  board('게시판', 'BOARD'),
  network('인맥 다이렉트', 'NETWORK'),
  schedule('월 달력', 'SCHEDULE');

  const JobEntryPath(this.label, this.dbCode);

  final String label;

  /// DB `job_posts.entry_path` 코드값
  final String dbCode;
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
    this.recruitGrades = const [],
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
    this.isPrivate = false,
    this.isHidden = false,
    this.hiddenAt,
    this.hiddenBy,
    this.entryPath = JobEntryPath.board,
  });

  /// 공고 ID (스키마 후보: job_postings.id)
  final String id;

  /// 현장명 (스키마 후보: job_postings.site_name / sites.name)
  final String siteName;

  /// 공종명 (스키마 후보: trades.name / job_postings.trade_code)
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

  /// **복수 등급 공개 모집** — 모집 등급을 여럿 열어 두고 총 인원([headcount])만
  /// 뽑는 공고의 모집 등급 목록 (2026-12-19 팀장 지시).
  ///
  /// 예: `기공·준공 · 1명` → `[SkillLevel.senior, SkillLevel.mid]`, `headcount: 1`.
  /// 이때 [gradeRequirements]는 등급별 **일당**만 담고 `headcount`는 0입니다
  /// (등급별 정원은 따로 두지 않고 [headcount] 하나로 셉니다).
  /// 비어 있으면 기존 방식(등급별 정원 → 없으면 [skillLevel] 하나)대로 봅니다.
  final List<SkillLevel> recruitGrades;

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

  /// 비공개 공고 — 인맥 바로 제안 시 자동 생성 (스펙 1.1·1.2·1.8)
  final bool isPrivate;

  /// 공고 입구 — 게시판 / 인맥 다이렉트 / 월 달력 (스펙 0.4·1.1, v1.9.0).
  /// 비공개(`isPrivate`)는 [JobEntryPath.network] 입구에서만 허용됩니다.
  final JobEntryPath entryPath;

  /// 운영자 숨김 — 신고 처리 [공고 내리기] (스펙 2.4.2)
  final bool isHidden;
  final DateTime? hiddenAt;
  final String? hiddenBy;

  bool get isOpen => status == JobPostStatus.open;

  /// 근무 시작일이 지났나 — 모집 기간이 끝난 공고 (스펙 1.1 "근무일이 지나면 자동 마감").
  bool isPastOn(DateTime today) {
    final t = DateTime(today.year, today.month, today.day);
    final start = DateTime(
      workStartDate.year,
      workStartDate.month,
      workStartDate.day,
    );
    return start.isBefore(t);
  }

  /// 지금 지원받을 수 있는 공고인가 — 공고 중이고 근무 시작일이 오늘 이후.
  bool isRecruitActiveOn(DateTime today) =>
      status == JobPostStatus.open && !isPastOn(today);

  /// 목록에 찍는 상태 말 — 색과 글자를 함께 씁니다 (스펙 1.15).
  String statusLabelOn(DateTime today) {
    if (isPastOn(today) && status == JobPostStatus.open) return '마감';
    return status.label;
  }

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
    List<SkillLevel>? recruitGrades,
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
    NicknameBundleData? employer,
    String? siteId,
    int? round,
    JobPostStatus? status,
    bool? parkingAvailable,
    bool? mealProvided,
    bool clearParking = false,
    bool clearMeal = false,
    double? latitude,
    double? longitude,
    bool? isPrivate,
    bool? isHidden,
    DateTime? hiddenAt,
    String? hiddenBy,
    JobEntryPath? entryPath,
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
      recruitGrades: recruitGrades ?? this.recruitGrades,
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
      employer: employer ?? this.employer,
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
      isPrivate: isPrivate ?? this.isPrivate,
      isHidden: isHidden ?? this.isHidden,
      hiddenAt: hiddenAt ?? this.hiddenAt,
      hiddenBy: hiddenBy ?? this.hiddenBy,
      entryPath: entryPath ?? this.entryPath,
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

  /// 복수 등급 공개 모집 공고인가 — 모집 등급을 여럿 열어 두고 총 인원만 뽑습니다.
  bool get isOpenGradePool => recruitGrades.isNotEmpty;

  /// 공고가 열어 둔 **모집 등급 목록** (기공·준공·초공 순).
  ///
  /// 복수 등급 공고([recruitGrades]) → 등급별 모집표(`gradeRequirements`) →
  /// 둘 다 없으면 대표 등급([skillLevel]) 하나로 봅니다.
  List<SkillLevel> get recruitedGradeLevels {
    const order = [SkillLevel.senior, SkillLevel.mid, SkillLevel.junior];
    if (recruitGrades.isNotEmpty) {
      return [
        for (final level in order)
          if (recruitGrades.contains(level)) level,
      ];
    }
    final fromReq = <SkillLevel>{
      for (final r in gradeRequirements)
        if (r.headcount > 0) r.skillLevel,
    };
    if (fromReq.isNotEmpty) {
      return [
        for (final level in order)
          if (fromReq.contains(level)) level,
      ];
    }
    return [skillLevel];
  }

  /// 모집 등급 글자 — `기공·준공`
  String get recruitGradeLabel =>
      recruitedGradeLevels.map((l) => l.label).join('·');

  /// 카드·상세에 찍는 모집 한 줄 — `기공·준공 · 1명`
  String get recruitHeadcountLabel => '$recruitGradeLabel · $headcount명';

  /// 그 등급의 일당 — 등급별 일당이 있으면 그것, 없으면 대표 일당([dailyWage])
  int dailyWageForGrade(String gradeLabel) {
    for (final r in effectiveGradeRequirements) {
      if (r.skillLevel.label == gradeLabel && r.dailyWageWon > 0) {
        return r.dailyWageWon;
      }
    }
    return dailyWage;
  }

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

/// **공고 조건 스냅샷** — 지원·체결한 그 순간의 조건 (스펙 3.1·4.2 `contracts.job_snapshot`).
///
/// 공고가 마감되거나 운영자가 내려도(`is_hidden`) **내 일감 현황에서 계속 열어 볼 수**
/// 있도록, 공고를 참조하지 않고 조건만 복사해 둡니다. 화면은 공고가 아직 있으면
/// 최신값을, 없으면 이 스냅샷을 보여 줍니다.
/// (지원 당시 `applications`, 체결 당시 `contracts`에 붙습니다)
class JobConditionSnapshot {
  const JobConditionSnapshot({
    required this.siteName,
    required this.trade,
    required this.region,
    required this.addressDetail,
    required this.grades,
    required this.headcount,
    required this.dailyWage,
    required this.workStartDate,
    required this.workEndDate,
    required this.workStartTime,
    required this.workEndTime,
    required this.payMethod,
    required this.description,
    required this.equipmentNeeded,
    required this.employerName,
    required this.round,
    required this.takenAt,
    this.parkingAvailable,
    this.mealProvided,
    this.isUrgent = false,
    this.isTeam = false,
    this.openGrades = const [],
  });

  /// 공고에서 그 순간의 조건만 그대로 복사합니다.
  factory JobConditionSnapshot.fromJob(
    JobPostingMock job, {
    required String payMethod,
    required DateTime takenAt,
  }) {
    return JobConditionSnapshot(
      siteName: job.siteName,
      trade: job.tradeName,
      region: job.region,
      addressDetail: job.addressDetail,
      grades: List<GradeRequirement>.unmodifiable(
        job.effectiveGradeRequirements,
      ),
      headcount: job.headcount,
      dailyWage: job.dailyWage,
      workStartDate: job.workStartDate,
      workEndDate: job.workEndDate,
      workStartTime: job.workStartTime,
      workEndTime: job.workEndTime,
      payMethod: payMethod,
      description: job.description,
      equipmentNeeded: List<String>.unmodifiable(job.equipmentNeeded),
      employerName: job.employerName.isNotEmpty
          ? job.employerName
          : job.employer.nickname,
      round: job.round,
      takenAt: takenAt,
      parkingAvailable: job.parkingAvailable,
      mealProvided: job.mealProvided,
      isUrgent: job.isUrgent,
      isTeam: job.recruitAsTeam,
      openGrades: job.isOpenGradePool
          ? List<SkillLevel>.unmodifiable(job.recruitedGradeLevels)
          : const [],
    );
  }

  final String siteName;
  final String trade;

  /// 구·동까지만 (상세 주소는 체결자에게만)
  final String region;
  final String addressDetail;
  final List<GradeRequirement> grades;
  final int headcount;
  final int dailyWage;
  final DateTime workStartDate;
  final DateTime workEndDate;
  final String workStartTime;
  final String workEndTime;

  /// 지급 방식 — 당일/익일/마감 후/주급/월말 (스펙 1.1.1)
  final String payMethod;
  final String description;
  final List<String> equipmentNeeded;
  final String employerName;

  /// 구인 차수 (1·2·3…)
  final int round;

  /// 이 조건을 담아 둔 시각
  final DateTime takenAt;
  final bool? parkingAvailable;
  final bool? mealProvided;
  final bool isUrgent;
  final bool isTeam;

  /// 복수 등급 공개 모집이었으면 그 모집 등급 목록 — `기공·준공 · 1명` 표시용
  final List<SkillLevel> openGrades;

  /// 복수 등급 공개 모집 스냅샷인가
  bool get isOpenGradePool => openGrades.isNotEmpty;

  /// 모집 등급 글자 — `기공·준공`
  String get openGradeLabel => openGrades.map((l) => l.label).join('·');
}

/// 필터바 상태
class JobBoardFilter {
  const JobBoardFilter({
    this.trade,
    this.region,
    this.skillLevels = const <SkillLevel>{},
    this.teamOnly = false,
  });

  final String? trade;
  final String? region;

  /// 기술 등급 필터 — **체크박스 복수 선택** (2026-12-18 팀장 직접 검수 17).
  /// 비어 있으면 전체.
  final Set<SkillLevel> skillLevels;

  /// 팀 단위 보기 — 팀으로 구하는 공고만 봅니다 (검수 21).
  final bool teamOnly;

  /// 등급 하나만 고르는 옛 화면 호환 — 첫 값.
  SkillLevel? get skillLevel => skillLevels.isEmpty ? null : skillLevels.first;

  bool get hasAny =>
      trade != null || region != null || skillLevels.isNotEmpty || teamOnly;

  /// 등급 하나만 지정 (옛 호출 호환).
  JobBoardFilter withSkillLevel(SkillLevel? level) =>
      copyWith(skillLevels: level == null ? const <SkillLevel>{} : {level});

  /// 등급 하나를 켜고/끄기 — 체크박스 동작.
  JobBoardFilter toggleSkillLevel(SkillLevel level) {
    final next = Set<SkillLevel>.from(skillLevels);
    if (!next.remove(level)) next.add(level);
    return copyWith(skillLevels: next);
  }

  JobBoardFilter copyWith({
    String? trade,
    String? region,
    Set<SkillLevel>? skillLevels,
    bool? teamOnly,
    bool clearTrade = false,
    bool clearRegion = false,
    bool clearSkillLevels = false,
  }) {
    return JobBoardFilter(
      trade: clearTrade ? null : (trade ?? this.trade),
      region: clearRegion ? null : (region ?? this.region),
      skillLevels: clearSkillLevels
          ? const <SkillLevel>{}
          : (skillLevels ?? this.skillLevels),
      teamOnly: teamOnly ?? this.teamOnly,
    );
  }
}

/// 인맥 장부 등급 (스키마 후보: directory_entries.grade A/B/C)
///
/// 화면 표기는 한글(최우선·예비·제외)만 씁니다 — A/B/C 글자는 노출하지
/// 않습니다 (스펙 2.3, 2026-12-18 검수 32). [code]는 내부 코드·키로만 씁니다.
enum DirectoryGrade {
  ace('최우선', 'A'),
  reserve('예비', 'B'),
  normal('제외', 'C');

  const DirectoryGrade(this.label, this.code);

  final String label;
  final String code;
}

/// 인맥 장부의 팀 / 개인 구분 (스펙 1.8·2.3, v1.9.0 / DB `worker_directory.directory_kind`).
///
/// - [personal] 개인 기술자 — 개인 단위 제안·금액 계산
/// - [team] 팀 — 팀장을 `worker_id`로 두고 등급별 인원 구성을 함께 둡니다.
///   팀 단위 일정·등급별 인원·정산이라 제안 방식과 금액 계산이 다릅니다.
enum DirectoryKind {
  personal('개인'),
  team('팀');

  const DirectoryKind(this.label);

  final String label;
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
    this.cancelCount = 0,
    this.rehireCount = 0,
    this.kind = DirectoryKind.personal,
    this.teamMix = const <String, int>{},
  });

  final String workerId;
  final String nickname;

  /// 팀 / 개인 구분 (스펙 1.8, v1.9.0)
  final DirectoryKind kind;

  /// 팀 항목일 때의 등급별 인원 구성 — `{'기공': 2, '준공': 1, '초공': 1}`
  /// (DB `worker_directory.team_snapshot`). 개인이면 비어 있습니다.
  final Map<String, int> teamMix;

  bool get isTeam => kind == DirectoryKind.team;

  /// 팀 구성을 한 줄로 — '기공 2 · 준공 1 · 초공 1'
  String get teamMixLabel => teamMix.entries
      .where((e) => e.value > 0)
      .map((e) => '${e.key} ${e.value}')
      .join(' · ');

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

  /// 취소 건수 — 최근 1년만 집계 (스펙 1.9)
  final int cancelCount;

  /// 재고용 건수 — 같은 업체와 2회 이상 체결한 횟수 (스펙 1.9)
  final int rehireCount;

  DirectoryContactMock copyWith({
    DirectoryGrade? grade,
    String? memo,
    DateTime? lastWorked,
    int? contractCount,
    int? cancelCount,
    int? rehireCount,
  }) => DirectoryContactMock(
    workerId: workerId,
    nickname: nickname,
    tradeCode: tradeCode,
    techTier: techTier,
    phone: phone,
    grade: grade ?? this.grade,
    memo: memo ?? this.memo,
    lastWorked: lastWorked ?? this.lastWorked,
    contractCount: contractCount ?? this.contractCount,
    cancelCount: cancelCount ?? this.cancelCount,
    rehireCount: rehireCount ?? this.rehireCount,
    kind: kind,
    teamMix: teamMix,
  );

  /// 인맥 카드 · 상세의 닉네임 덩어리 — 기술자 사실 숫자 (체결·취소·재고용)
  NicknameBundleData toBundle({
    List<ScheduleDayMark> monthAvailability = const [],
  }) => NicknameBundleData(
    profileId: workerId,
    nickname: nickname,
    role: BundleRole.worker,
    contractCount: contractCount,
    cancelCount: cancelCount,
    rehireCount: rehireCount,
    monthAvailability: monthAvailability,
  );
}

/// 인맥 장부 정렬 — 1순위 최우선 → 예비 → 제외, 2순위 기공 → 준공 → 초공,
/// 3순위 최근 함께 일한 순 (2026-12-19 찬우 님 확정 — 인맥 `전체` 책갈피).
///
/// 업체 인맥·기술자 인맥이 같은 순서를 쓰도록 한 곳에 둡니다.
int compareDirectoryContacts(DirectoryContactMock a, DirectoryContactMock b) {
  final byGrade = a.grade.code.compareTo(b.grade.code);
  if (byGrade != 0) return byGrade;
  const tierRank = {'기공': 0, '준공': 1, '초공': 2};
  final at = tierRank[a.techTier.trim()] ?? 3;
  final bt = tierRank[b.techTier.trim()] ?? 3;
  if (at != bt) return at.compareTo(bt);
  final ad = a.lastWorked, bd = b.lastWorked;
  if (ad == null && bd == null) return 0;
  if (ad == null) return 1;
  if (bd == null) return -1;
  return bd.compareTo(ad);
}

/// 캘린더 팝오버용 가용/배정 날짜
class ScheduleDayMark {
  const ScheduleDayMark({required this.date, required this.isAvailable});

  final DateTime date;
  final bool isAvailable;
}

/// 현장 하위 공종 (스키마 후보: order_project_trades)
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

  /// 이 공종의 일수 — 칠한 날수가 있으면 그 값, 없으면 첫날~마지막 날.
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

  /// 이 공종 인건비 = 일당 합계 × 일수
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

/// 공종 프리셋 — 자주 쓰는 공종 구성을 저장·불러오기 (스펙 2.1.1, `trade_presets`)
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
    this.latitude,
    this.longitude,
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
    this.lifecycleBadge = '🚧 공종진행',
    this.awaitingPayment = false,
    this.jobId = '',
    this.closedAt,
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

  /// 현장 대표 좌표 — 저장 현장을 불러오거나 복제·최근 공고를 매칭할 때
  /// 주소와 함께 그대로 채웁니다 (2026-12-19 재검수 — 스펙 2.1.4).
  /// (스키마 후보: order_projects.latitude / longitude)
  final double? latitude;
  final double? longitude;

  final String clientName;
  final String clientPhone;

  /// 등록된 공종 목록 — 비어 있으면 인력배치 비활성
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

  /// 공종별 노무비 목업 (상세 통계·비중 막대)
  final List<({String trade, int won})> laborCostsByTrade;

  final List<({String trade, int percent})> topTradeShares;

  /// 공종별 인원 투입 확인에 체크된 공종명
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

  /// 업체가 [현장 마감]을 누른 시각 — 마감한 현장은 '진행 중'이 아니라 '마감'입니다.
  /// (스펙 2.1.1 현장 완료·마감 흐름, 추가 검수: 지난 현장 진행 표시)
  final DateTime? closedAt;

  bool get isClosed => closedAt != null;

  bool get hasProcesses => processes.isNotEmpty;

  /// 공사 기간 일수 (첫날 포함)
  int get durationDays =>
      DateTime(endDate.year, endDate.month, endDate.day)
          .difference(DateTime(startDate.year, startDate.month, startDate.day))
          .inDays +
      1;

  /// 오늘까지 지난 일수 — 공사 시작 전이면 0, 끝난 뒤면 전체 일수
  int elapsedDaysOn(DateTime today) {
    final t = DateTime(today.year, today.month, today.day);
    final s = DateTime(startDate.year, startDate.month, startDate.day);
    if (t.isBefore(s)) return 0;
    final elapsed = t.difference(s).inDays + 1;
    return elapsed > durationDays ? durationDays : elapsed;
  }

  /// 남은 일수 — 끝난 뒤면 0
  int remainingDaysOn(DateTime today) {
    final left = durationDays - elapsedDaysOn(today);
    return left < 0 ? 0 : left;
  }

  /// 진행률(%) — 오늘까지 지난 날 / 전체 공사 일수 (끝났으면 100)
  int progressPercentOn(DateTime today) {
    if (durationDays <= 0) return 0;
    final percent = (elapsedDaysOn(today) / durationDays * 100).round();
    return percent.clamp(0, 100);
  }

  /// 오늘 기준 단계 — 마감했으면 마감, 기간 전이면 예정, 기간 안이면 진행 중.
  SitePhase phaseOn(DateTime today) {
    if (isClosed) return SitePhase.closed;
    final t = DateTime(today.year, today.month, today.day);
    final s = DateTime(startDate.year, startDate.month, startDate.day);
    final e = DateTime(endDate.year, endDate.month, endDate.day);
    if (t.isBefore(s)) return SitePhase.upcoming;
    if (t.isAfter(e)) return SitePhase.ended;
    return SitePhase.inProgress;
  }

  /// 카드 배지 글자 — 색과 글자를 함께 씁니다 (스펙 1.15)
  String statusLabelOn(DateTime today) {
    final phase = phaseOn(today);
    final icon = switch (phase) {
      SitePhase.upcoming => '🕒',
      SitePhase.inProgress => '🚧',
      SitePhase.ended => '✅',
      SitePhase.closed => '🗂',
    };
    return '$icon ${phase.label}';
  }

  /// 공종 목록의 계획 인건비 합 (상세 설정과 같은 식)
  int get plannedLaborWon =>
      processes.fold<int>(0, (sum, p) => sum + p.laborCostWon);

  /// 공종 목록의 계획 자재비 합
  int get plannedMaterialWon =>
      processes.fold<int>(0, (sum, p) => sum + p.materialCostWon);

  /// 계획 총 공사 금액 = 인건비 + 자재비 (= 예산)
  int get plannedBudgetWon => plannedLaborWon + plannedMaterialWon;

  /// 공종 목록의 계획 품수 합 (인원 × 일수)
  int get plannedPoomTotal =>
      processes.fold<int>(0, (sum, p) => sum + p.totalHeadcount * p.days);

  /// 등급별 계획 품수 — 카드와 인력배치가 같은 식을 쓰도록 여기 한 곳에서 셉니다.
  int plannedPoomOf(String gradeLabel) {
    var total = 0;
    for (final p in processes) {
      total += switch (gradeLabel) {
        '기공' => p.seniorHeadcount * p.days,
        '준공' => p.midHeadcount * p.days,
        '초공' => p.juniorHeadcount * p.days,
        _ => 0,
      };
    }
    return total;
  }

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
    double? latitude,
    double? longitude,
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
    List<({String trade, int won})>? laborCostsByTrade,
    List<({String trade, int percent})>? topTradeShares,
    DateTime? closedAt,
    bool clearClosed = false,
  }) => EmployerSiteMock(
    id: id,
    siteName: siteName ?? this.siteName,
    startDate: startDate ?? this.startDate,
    endDate: endDate ?? this.endDate,
    rainbowIndex: rainbowIndex ?? this.rainbowIndex,
    address: address ?? this.address,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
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
    laborCostsByTrade: laborCostsByTrade ?? this.laborCostsByTrade,
    topTradeShares: topTradeShares ?? this.topTradeShares,
    confirmedProcessNames: confirmedProcessNames ?? this.confirmedProcessNames,
    waitingApplicants: waitingApplicants,
    acceptedContacts: acceptedContacts,
    lifecycleBadge: lifecycleBadge,
    awaitingPayment: awaitingPayment,
    jobId: jobId ?? this.jobId,
    closedAt: clearClosed ? null : (closedAt ?? this.closedAt),
  );
}

/// 기술자 본인의 외부 일감(직접 받은 일감) 한 줄 — 세무 장부에 함께 산입합니다.
/// (스펙 3.2: 외부 일감은 세무 장부에 산입한다 · 내 스케줄의 일정 3종 중 하나)
@immutable
class ExternalJobMock {
  const ExternalJobMock({
    required this.id,
    required this.siteName,
    required this.trade,
    required this.date,
    required this.poom,
    required this.dailyWage,
    this.memo = '',
  });

  final String id;
  final String siteName;
  final String trade;
  final DateTime date;
  final double poom;
  final int dailyWage;
  final String memo;

  int get amount => (poom * dailyWage).round();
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
    this.siteId = '',
    this.changed = false,
    this.changeReason = '',
    this.canClaimUnpaid = false,
    this.unpaidClaimPending = false,
    this.unpaidConfirmed = false,
    this.unpaidGraceDaysLeft = 0,
    this.unpaidOverdueDays = 0,
    this.locked = false,
  });

  final String id;

  /// 부른 업체 이름 — 기술자는 현장보다 업체를 먼저 봅니다.
  final String companyName;

  /// 업체 연락처. 비어 있으면 화면에서 전화 버튼을 숨깁니다.
  final String employerPhone;

  final String siteName;

  /// 그날 맡은 공종 (목공·문틀·중문 …)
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

  /// 현장 일지·계약이 가리키는 현장 id (없으면 빈 값)
  final String siteId;

  /// 업체·팀장이 이 날 품수를 고쳤나 — 달력에 `*`로 표시합니다 (스펙 1.4).
  final bool changed;

  /// 고친 사유 (결근·조퇴·우천·추가작업·기타) — `*` 옆 설명
  final String changeReason;

  /// 미입금 이의를 제기할 수 있나 — 지급 기한이 지나고 아직 확인·이의가 없을 때
  /// (스펙 1.4, 2026-12-18: 누르면 바로 미지불이 아니라 3일 유예를 줍니다)
  final bool canClaimUnpaid;

  /// 이의 제기함 · **3일 유예 중** — 업체 알림만 갔고 미지불 표시는 없습니다.
  final bool unpaidClaimPending;

  /// 유예가 지나 **미지불**로 표시되는 건입니다.
  final bool unpaidConfirmed;

  /// 유예에 남은 날 (올림)
  final int unpaidGraceDaysLeft;

  /// 지급 기한이 지난 날 수 — 미지불로 확정된 건의 경과일
  final int unpaidOverdueDays;

  /// 그 계약이 **최종 확정(잠금)** 됐는가 — 이 날 이후로 품수를 고칠 수 없습니다
  /// (스펙 1.4 ③ · 양쪽 확인 또는 3일 무응답 자동 확정).
  final bool locked;

  /// 그날 이 현장에서 받을 노임
  int get amount => (poom * dailyWage).round();

  DateTime get day => DateTime(date.year, date.month, date.day);

  bool isOn(DateTime other) =>
      date.year == other.year &&
      date.month == other.month &&
      date.day == other.day;
}
