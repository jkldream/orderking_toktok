import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/phone_guard.dart';
import 'package:order_king/core/utils/phone_number.dart';
import 'package:order_king/features/employer/company/application/company_profile_provider.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 시뮬레이션(팔레트)에서 넘어온 값 — 인원·일당을 등록 폼에 미리 채웁니다.
/// (스펙 2.1.1 ⑥: 버튼 하나로 구인공고 등록, 단가 수정 가능)
class JobPrefillData {
  const JobPrefillData({
    required this.siteName,
    required this.trade,
    required this.startDate,
    required this.endDate,
    this.siteId = '',
    this.senior = 0,
    this.mid = 0,
    this.junior = 0,
    this.seniorWageWon = 250000,
    this.midWageWon = 200000,
    this.juniorWageWon = 150000,
    this.recruitAsTeam = false,
    this.entryPath = JobEntryPath.schedule,
    this.editingJobId = '',
    this.region = '',
    this.addressDetail = '',
    this.latitude,
    this.longitude,
    this.workStartTime,
    this.workEndTime,
    this.description = '',
    this.equipment = const <String>[],
    this.paymentMethods = const <String>[],
    this.employerName = '',
    this.employerPhone = '',
    this.parkingAvailable,
    this.mealProvided,
    this.headcount,
    this.openGrades,
  });

  /// 기존 공고의 조건을 그대로 복사해 폼에 채웁니다 (공고 수정·마감 후 재게시).
  ///
  /// - [editingJobId]를 넘기면 같은 공고를 수정(업데이트)합니다.
  /// - 비워 두면 기존 조건을 복사한 **새 공고**로 올리게 됩니다 (마감 후 재게시).
  factory JobPrefillData.fromJob(
    JobPostingMock job, {
    String editingJobId = '',
    JobEntryPath? entryPath,
  }) {
    final levels = job.isOpenGradePool
        ? job.recruitedGradeLevels
        : job.effectiveGradeRequirements
              .where((r) => r.headcount > 0)
              .map((r) => r.skillLevel)
              .toList();
    final open = levels.isEmpty ? <SkillLevel>{job.skillLevel} : levels.toSet();
    // 2026-12-19 조민2 검수 1 — 상세 주소·지급 방식이 비어 있는 공고(시드 공고·옛 공고)를
    // 수정·복사하면 필수 항목 누락으로 저장 버튼이 바로 막혔습니다. 진입 즉시 저장할 수
    // 있도록 비어 있으면 현장 기본 주소·기본 지급 방식(`마감 후` = 작업 종료 후 3일 이내)으로
    // 안전하게 폴백합니다.
    final hasAddress = job.addressDetail.trim().isNotEmpty;
    final regionOption = hasAddress
        ? null
        : Mocks.addressOptionForRegion(job.region);
    final addressDetail = hasAddress
        ? job.addressDetail
        : (regionOption?.fullAddress ??
              Mocks.defaultAddressDetailForRegion(job.region));
    final paymentMethods = job.paymentMethods.isNotEmpty
        ? job.paymentMethods
        : const <String>[Mocks.defaultJobPayMethod];
    return JobPrefillData(
      siteName: job.siteName,
      trade: job.tradeName,
      startDate: job.workStartDate,
      endDate: job.workEndDate,
      siteId: job.siteId,
      seniorWageWon: job.dailyWageForGrade(SkillLevel.senior.label),
      midWageWon: job.dailyWageForGrade(SkillLevel.mid.label),
      juniorWageWon: job.dailyWageForGrade(SkillLevel.junior.label),
      recruitAsTeam: job.recruitAsTeam,
      entryPath: entryPath ?? job.entryPath,
      editingJobId: editingJobId,
      region: job.region,
      addressDetail: addressDetail,
      latitude: job.latitude ?? regionOption?.latitude,
      longitude: job.longitude ?? regionOption?.longitude,
      workStartTime: job.workStartTime,
      workEndTime: job.workEndTime,
      description: job.description,
      equipment: job.equipmentNeeded,
      paymentMethods: paymentMethods,
      employerName: job.employerName,
      employerPhone: job.employerPhone,
      parkingAvailable: job.parkingAvailable,
      mealProvided: job.mealProvided,
      headcount: job.headcount,
      openGrades: open,
    );
  }

  final String siteId;
  final String siteName;
  final String trade;
  final DateTime startDate;
  final DateTime endDate;
  final int senior;
  final int mid;
  final int junior;
  final int seniorWageWon;
  final int midWageWon;
  final int juniorWageWon;
  final bool recruitAsTeam;

  /// 공고 입구 — 인력배치에서 넘어오면 월 달력(`SCHEDULE`) 입구 (스펙 0.4·1.1)
  final JobEntryPath entryPath;

  /// 비어 있지 않으면 그 공고를 수정합니다 (2026-12-19 재검수 지시 — 공고 수정).
  final String editingJobId;

  final String region;
  final String addressDetail;
  final double? latitude;
  final double? longitude;
  final String? workStartTime;
  final String? workEndTime;
  final String description;
  final List<String> equipment;
  final List<String> paymentMethods;
  final String employerName;
  final String employerPhone;
  final bool? parkingAvailable;
  final bool? mealProvided;

  /// 총 모집 인원 — 없으면 senior+mid+junior.
  final int? headcount;

  /// 열어 둔 모집 등급 — 없으면 인원>0인 등급.
  final Set<SkillLevel>? openGrades;
}

/// 등록 폼을 열기 전에 채워 둘 값 (팔레트·인력배치에서 넘김)
final jobRegistrationPrefillProvider = StateProvider<JobPrefillData?>(
  (ref) => null,
);

/// 등급별 슬롯 (초공 / 준공 / 기공) — **모집 등급 선택 + 그 등급의 일당**
/// (2026-12-19 팀장 지시: 모집 등급을 복수 선택하고 총 인원 N명을 정합니다).
class GradeSlotState {
  const GradeSlotState({
    required this.skillLevel,
    this.selected = false,
    this.dailyWageManwon = 0,
  });

  final SkillLevel skillLevel;

  /// 모집 등급으로 열어 두었나 — 복수 선택 가능
  final bool selected;
  final int dailyWageManwon;

  GradeSlotState copyWith({bool? selected, int? dailyWageManwon}) {
    return GradeSlotState(
      skillLevel: skillLevel,
      selected: selected ?? this.selected,
      dailyWageManwon: dailyWageManwon ?? this.dailyWageManwon,
    );
  }
}

class JobRegistrationState {
  const JobRegistrationState({
    this.siteName = '',
    this.region = '',
    this.addressDetail = '',
    this.tradeName,
    this.offerDailyWage = true,
    this.recruitAsTeam = false,
    this.gradeSlots = const [],
    this.totalHeadcount = 0,
    this.workStartDate,
    this.workEndDate,
    this.workStartTime = '08:00',
    this.workEndTime = '17:00',
    this.equipmentSelected = const {},
    this.description = '',
    this.descriptionHasPhone = false,
    this.paymentMethods = const {},
    this.employerName = '',
    this.employerPhone = '',
    this.parkingAvailable,
    // 2026-12-18 팀장 직접 검수 28: 식사 제공 선택 옵션을 없애고 **무조건 제공**.
    this.mealProvided = true,
    this.latitude,
    this.longitude,
    this.siteId = '',
    this.savedSiteMode = false,
    this.savedSiteFromPicker = false,
    this.entryPath = JobEntryPath.board,
    this.editingJobId = '',
  });

  final String siteName;
  final String region;
  final String addressDetail;
  final String? tradeName;
  final bool offerDailyWage;
  final bool recruitAsTeam;
  final List<GradeSlotState> gradeSlots;

  /// 총 모집 인원 N명 — 모집 등급을 몇 개 열든 **총 인원 하나**로 뽑습니다
  /// (예: `기공·준공 · 1명`).
  final int totalHeadcount;

  final DateTime? workStartDate;
  final DateTime? workEndDate;
  final String workStartTime;
  final String workEndTime;
  final Set<String> equipmentSelected;
  final String description;
  final bool descriptionHasPhone;
  final Set<String> paymentMethods;
  final String employerName;
  final String employerPhone;

  /// 현장 안내 (스펙 1.1 — 선택 입력, 별도 집합 장소 칸 없음)
  final bool? parkingAvailable;

  /// 식사 제공 — 선택 옵션 없이 **항상 제공**(검수 28).
  final bool mealProvided;

  // 공개 / 비공개 선택(검수 34)은 **보류**입니다 — 등록 화면에는 두지 않고,
  // 등록하는 공고는 언제나 공개로 올라갑니다 (2026-12-18 팀장 지시).
  // 비공개 공고는 인맥의 [새 비공개 공고로 보내기]만 만듭니다.

  /// 주소와 함께 저장하는 좌표 (스펙 2.1.4)
  final double? latitude;
  final double? longitude;

  /// 현장 id — 팔레트에서 넘어오면 그 현장의 공고가 됩니다.
  final String siteId;

  /// 01 현장 선택 방식 — `false` = 새 현장 입력, `true` = 기존 현장 불러오기
  /// (2026-12-19 찬우 님 확정: 드롭다운 혼재 대신 두 버튼으로 분리).
  final bool savedSiteMode;

  /// `기존 현장 불러오기` 목록에서 **직접 고른** 현장인가 — 목록에서 고른 현장이면
  /// `[새 현장 입력]`으로 바꿀 때 그 현장이 채웠던 값(현장명·공종·일당·기간·주소)을
  /// 모두 비웁니다. 인력배치·공고 수정처럼 넘어온 초기값은 보존합니다
  /// (2026-12-19 재검수 3).
  final bool savedSiteFromPicker;

  /// 공고 입구 — 게시판에서 쓰면 `BOARD`(무조건 공개), 인력배치에서 넘어오면
  /// `SCHEDULE` (스펙 0.4·1.1, v1.9.0). 어느 쪽이든 공개 공고입니다.
  final JobEntryPath entryPath;

  /// 수정 중인 기존 공고 id — 비어 있으면 새 공고 등록
  /// (2026-12-19 재검수 지시 — 공고 수정·마감 후 재게시).
  final String editingJobId;

  bool get isEditing => editingJobId.isNotEmpty;

  static JobRegistrationState initial({
    String employerName = '',
    String employerPhone = '',
  }) {
    final now = DateTime.now();
    // 구인자 이름·연락처 기본값 — 내 업체 프로필(대표자명·대표 전화)과 연동
    // (2026-12-19 재검수 P3: 고정 목업 `홍길동 / 010-1234-5678` 대신).
    final resolvedEmployerName = employerName.trim().isNotEmpty
        ? employerName.trim()
        : Mocks.registerEmployerPrefill.name;
    final resolvedEmployerPhone = employerPhone.trim().isNotEmpty
        ? employerPhone.trim()
        : Mocks.registerEmployerPrefill.phone;
    return JobRegistrationState(
      // 등급 칩·일당 줄 순서 — 공고 카드의 모집 등급 표기와 같은 `기공 · 준공 · 초공`
      // (2026-12-19 재검수 P3: 폼과 카드의 순서를 일관되게).
      gradeSlots: [
        GradeSlotState(
          skillLevel: SkillLevel.senior,
          selected: true,
          dailyWageManwon: Mocks.defaultDailyWageManwonByLevel['기공']!,
        ),
        GradeSlotState(
          skillLevel: SkillLevel.mid,
          dailyWageManwon: Mocks.defaultDailyWageManwonByLevel['준공']!,
        ),
        GradeSlotState(
          skillLevel: SkillLevel.junior,
          dailyWageManwon: Mocks.defaultDailyWageManwonByLevel['초공']!,
        ),
      ],
      totalHeadcount: 1,
      workStartDate: now.add(const Duration(days: 2)),
      workEndDate: now.add(const Duration(days: 4)),
      employerName: resolvedEmployerName,
      employerPhone: resolvedEmployerPhone,
    );
  }

  /// 모집 등급으로 열어 둔 슬롯 — 기공·준공·초공 순
  List<GradeSlotState> get selectedSlots => [
    for (final level in [SkillLevel.senior, SkillLevel.mid, SkillLevel.junior])
      for (final s in gradeSlots)
        if (s.skillLevel == level && s.selected) s,
  ];

  /// 모집 등급 글자 — `기공·준공` (열어 둔 등급이 없으면 빈 문자열)
  String get recruitGradeLabel =>
      selectedSlots.map((s) => s.skillLevel.label).join('·');

  /// 카드·상세에 찍는 모집 한 줄 — `기공·준공 · 1명`
  String get recruitHeadcountLabel =>
      '${recruitGradeLabel.isEmpty ? '모집 등급' : recruitGradeLabel} · '
      '$totalHeadcount명';

  int get workDays {
    if (workStartDate == null || workEndDate == null) return 0;
    return workEndDate!.difference(workStartDate!).inDays + 1;
  }

  /// 예상 총액 — 총 인원 × (열어 둔 등급 중 가장 높은 일당) × 근무일수.
  /// (여러 등급을 열어 두면 어느 등급으로 채워질지 몰라 최고 일당으로 잡습니다)
  int get estimatedTotalWon {
    if (workDays <= 0) return 0;
    final active = selectedSlots;
    if (active.isEmpty) return 0;
    final topWage = active
        .map((s) => s.dailyWageManwon)
        .fold<int>(0, (a, b) => a > b ? a : b);
    return totalHeadcount * topWage * 10000 * workDays;
  }

  bool get canSubmit => missingLabels.isEmpty;

  /// 등급별 일당 상한 — 만원 단위 1,000만원 (일당 10,000,000원)
  static const maxDailyWageManwon = 1000;

  static int _minutes(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return -1;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return -1;
    return h * 60 + m;
  }

  /// 등록을 막고 있는 필수 항목 — 화면 아래 단추 옆에 그대로 보여 줍니다.
  /// (단추만 회색으로 두면 무엇을 채워야 하는지 알 수 없습니다)
  ///
  /// 스펙 1.1·2.1.4: 현장·공종·위치·인원·일당·근무 일정·근무 시간·
  /// 지급 방식·구인자 이름·연락처까지 하나라도 비거나 잘못되면 막습니다.
  List<String> get missingLabels {
    final missing = <String>[];
    if (siteName.trim().isEmpty) missing.add('현장명');
    if (tradeName == null || tradeName!.isEmpty) missing.add('공종');
    if (region.isEmpty) missing.add('현장 위치');
    // 상세 주소 — 구인공고에는 구/동까지만 보이고, 체결자에게만 전체 주소가 공개됩니다.
    // 비어 있으면 어느 현장인지 알 수 없어 등록하지 않습니다 (검수 1).
    // 입력칸 라벨(`기본 주소`)과 같은 이름으로 안내합니다 (2026-12-19 조민2 검수 2).
    if (addressDetail.trim().isEmpty) missing.add('기본 주소');
    if (totalHeadcount <= 0) missing.add('모집 인원');
    if (selectedSlots.isEmpty) missing.add('모집 등급');
    for (final slot in selectedSlots) {
      if (slot.dailyWageManwon <= 0) {
        missing.add('${slot.skillLevel.label} 일당');
      } else if (slot.dailyWageManwon > maxDailyWageManwon) {
        missing.add('${slot.skillLevel.label} 일당(최대 1,000만원)');
      }
    }
    if (workStartDate == null || workEndDate == null) {
      missing.add('근무 일정');
    } else if (workEndDate!.isBefore(workStartDate!)) {
      missing.add('근무 일정(끝나는 날이 시작일보다 빠릅니다)');
    } else if (workDays > 365) {
      missing.add('근무 일정(365일 이내)');
    }
    final startMin = _minutes(workStartTime);
    final endMin = _minutes(workEndTime);
    if (startMin < 0 || endMin < 0 || startMin >= endMin) {
      missing.add('근무 시간(종료가 시작보다 늦어야 합니다)');
    }
    if (paymentMethods.isEmpty) missing.add('지급 방식');
    if (employerName.trim().isEmpty) missing.add('구인자 이름');
    final phone = employerPhone.trim();
    if (phone.isEmpty) {
      missing.add('구인자 연락처');
    } else if (!PhoneNumber.isValid(phone)) {
      // 한글·영문이 섞이거나 자릿수가 틀린 번호는 저장하지 않습니다.
      missing.add('구인자 연락처(숫자와 하이픈)');
    }
    if (descriptionHasPhone) missing.add('상세 설명의 전화번호');
    return missing;
  }

  String get summaryRecruitLabel {
    if (selectedSlots.isEmpty || totalHeadcount <= 0) return '모집 —';
    return '모집 $recruitHeadcountLabel';
  }

  JobRegistrationState copyWith({
    String? siteName,
    String? region,
    String? addressDetail,
    String? tradeName,
    bool? offerDailyWage,
    bool? recruitAsTeam,
    List<GradeSlotState>? gradeSlots,
    int? totalHeadcount,
    DateTime? workStartDate,
    DateTime? workEndDate,
    String? workStartTime,
    String? workEndTime,
    Set<String>? equipmentSelected,
    String? description,
    bool? descriptionHasPhone,
    Set<String>? paymentMethods,
    String? employerName,
    String? employerPhone,
    bool? parkingAvailable,
    bool? mealProvided,
    double? latitude,
    double? longitude,
    String? siteId,
    bool? savedSiteMode,
    bool? savedSiteFromPicker,
    JobEntryPath? entryPath,
    String? editingJobId,
    bool clearTrade = false,
    bool clearAddress = false,
  }) {
    return JobRegistrationState(
      siteName: siteName ?? this.siteName,
      region: clearAddress ? '' : (region ?? this.region),
      addressDetail: clearAddress ? '' : (addressDetail ?? this.addressDetail),
      tradeName: clearTrade ? null : (tradeName ?? this.tradeName),
      offerDailyWage: offerDailyWage ?? this.offerDailyWage,
      recruitAsTeam: recruitAsTeam ?? this.recruitAsTeam,
      gradeSlots: gradeSlots ?? this.gradeSlots,
      totalHeadcount: totalHeadcount ?? this.totalHeadcount,
      workStartDate: workStartDate ?? this.workStartDate,
      workEndDate: workEndDate ?? this.workEndDate,
      workStartTime: workStartTime ?? this.workStartTime,
      workEndTime: workEndTime ?? this.workEndTime,
      equipmentSelected: equipmentSelected ?? this.equipmentSelected,
      description: description ?? this.description,
      descriptionHasPhone: descriptionHasPhone ?? this.descriptionHasPhone,
      paymentMethods: paymentMethods ?? this.paymentMethods,
      employerName: employerName ?? this.employerName,
      employerPhone: employerPhone ?? this.employerPhone,
      parkingAvailable: parkingAvailable ?? this.parkingAvailable,
      mealProvided: mealProvided ?? this.mealProvided,
      latitude: clearAddress ? null : (latitude ?? this.latitude),
      longitude: clearAddress ? null : (longitude ?? this.longitude),
      siteId: siteId ?? this.siteId,
      savedSiteMode: savedSiteMode ?? this.savedSiteMode,
      savedSiteFromPicker: savedSiteFromPicker ?? this.savedSiteFromPicker,
      entryPath: entryPath ?? this.entryPath,
      editingJobId: editingJobId ?? this.editingJobId,
    );
  }
}

class JobRegistrationNotifier extends StateNotifier<JobRegistrationState> {
  JobRegistrationNotifier({String employerName = '', String employerPhone = ''})
    : super(
        JobRegistrationState.initial(
          employerName: employerName,
          employerPhone: employerPhone,
        ),
      );

  /// 구인자 이름·연락처를 사용자가 직접 고쳤는가 — 업체 프로필의 비동기 로드가
  /// 늦게 끝나도 직접 고친 칸은 덮어쓰지 않습니다 (2026-12-19 다현 검수 1).
  bool _employerNameEdited = false;
  bool _employerPhoneEdited = false;

  /// prefill(인력배치 시뮬레이션·공고 수정·마감 후 재게시)로 폼을 채웠는가 —
  /// 이때는 기존 공고·현장의 값이 우선이라 업체 프로필 기본값으로 덮지 않습니다.
  bool _prefilled = false;

  /// 업체 프로필(`companyProfileProvider`)이 비동기 로드를 마쳤을 때 구인자 기본값을
  /// 폼에 반영합니다. 사용자가 이름/전화 칸을 직접 고치지 않았고 prefill로 채운 폼이
  /// 아닐 때만 채웁니다 (2026-12-19 다현 검수 1 — 콜드 스타트 직후 구인공고 추가).
  void applyCompanyProfile({
    required String managerName,
    required String phone,
  }) {
    if (_prefilled) return;
    final nextName = !_employerNameEdited && managerName.trim().isNotEmpty
        ? managerName.trim()
        : state.employerName;
    final nextPhone = !_employerPhoneEdited && phone.trim().isNotEmpty
        ? phone.trim()
        : state.employerPhone;
    if (nextName == state.employerName && nextPhone == state.employerPhone) {
      return;
    }
    state = state.copyWith(employerName: nextName, employerPhone: nextPhone);
  }

  void setSiteName(String value) => state = state.copyWith(siteName: value);

  void setAddress({
    required String region,
    required String addressDetail,
    double? latitude,
    double? longitude,
  }) {
    state = state.copyWith(
      region: region,
      addressDetail: addressDetail,
      latitude: latitude,
      longitude: longitude,
    );
  }

  /// 팔레트 시뮬레이션에서 넘어온 인원·일당·기간을 채웁니다 (단가는 이후 수정 가능).
  /// 인원이 있는 등급을 모집 등급으로 열고, 그 합을 총 모집 인원으로 둡니다.
  void applyPrefill(JobPrefillData prefill) {
    _prefilled = true;
    final selected =
        prefill.openGrades ??
        {
          if (prefill.senior > 0) SkillLevel.senior,
          if (prefill.mid > 0) SkillLevel.mid,
          if (prefill.junior > 0) SkillLevel.junior,
        };
    state = state.copyWith(
      siteName: prefill.siteName,
      siteId: prefill.siteId,
      // 인력배치·공고 수정처럼 현장 주소까지 들고 들어오면 `기존 현장 불러오기`로
      // 엽니다. 주소 없이 siteId만 넘어온 예전 경로는 `새 현장 입력`으로 두어
      // 주소를 직접 고를 수 있게 합니다.
      savedSiteMode:
          prefill.siteId.isNotEmpty &&
          (prefill.addressDetail.trim().isNotEmpty ||
              prefill.region.trim().isNotEmpty),
      // prefill로 채운 값은 사용자가 목록에서 고른 현장이 아닙니다 — 새 현장 입력으로
      // 바꿔도 초기값을 지우지 않습니다 (2026-12-19 재검수 3).
      savedSiteFromPicker: false,
      entryPath: prefill.entryPath,
      tradeName: prefill.trade,
      region: prefill.region.isEmpty ? state.region : prefill.region,
      addressDetail: prefill.addressDetail,
      latitude: prefill.latitude,
      longitude: prefill.longitude,
      workStartDate: prefill.startDate,
      workEndDate: prefill.endDate,
      workStartTime: prefill.workStartTime,
      workEndTime: prefill.workEndTime,
      recruitAsTeam: prefill.recruitAsTeam,
      totalHeadcount:
          prefill.headcount ?? (prefill.senior + prefill.mid + prefill.junior),
      // 등급 칩·일당 줄 순서 — 공고 카드와 같은 `기공 · 준공 · 초공`.
      gradeSlots: [
        GradeSlotState(
          skillLevel: SkillLevel.senior,
          selected: selected.contains(SkillLevel.senior),
          dailyWageManwon: (prefill.seniorWageWon / 10000).round(),
        ),
        GradeSlotState(
          skillLevel: SkillLevel.mid,
          selected: selected.contains(SkillLevel.mid),
          dailyWageManwon: (prefill.midWageWon / 10000).round(),
        ),
        GradeSlotState(
          skillLevel: SkillLevel.junior,
          selected: selected.contains(SkillLevel.junior),
          dailyWageManwon: (prefill.juniorWageWon / 10000).round(),
        ),
      ],
      equipmentSelected: prefill.equipment.toSet(),
      description: prefill.description,
      descriptionHasPhone: PhoneGuard.containsPhoneNumber(prefill.description),
      paymentMethods: prefill.paymentMethods.toSet(),
      parkingAvailable: prefill.parkingAvailable,
      mealProvided: prefill.mealProvided ?? state.mealProvided,
      employerName: prefill.employerName.trim().isNotEmpty
          ? prefill.employerName.trim()
          : state.employerName,
      employerPhone: prefill.employerPhone.trim().isNotEmpty
          ? prefill.employerPhone.trim()
          : state.employerPhone,
      editingJobId: prefill.editingJobId,
    );
  }

  void setParking(bool? value) =>
      state = state.copyWith(parkingAvailable: value);

  /// 식사 제공은 항상 켜져 있습니다 (검수 28 — 끄는 옵션 없음).
  void setMeal(bool value) => state = state.copyWith(mealProvided: value);

  /// 공종 변경 — 18개 공종별 추천 준비물 칩이 통째로 바뀝니다.
  /// 앞 공종에서 고른 추천 칩 중 새 공종 추천에 없는 것은 함께 걼어냅니다
  /// (`장비일체(장비대 별도)` 공통 칩과 직접 입력한 기존 준비물은 유지).
  void setTrade(String trade) {
    final previous = state.tradeName;
    if (previous == trade) return;
    final previousChips = Mocks.registerEquipmentForTrade(previous).toSet();
    final nextChips = Mocks.registerEquipmentForTrade(trade).toSet();
    final drop = previousChips.difference(nextChips);
    final nextEquipment = drop.isEmpty
        ? null
        : state.equipmentSelected.where((e) => !drop.contains(e)).toSet();
    state = state.copyWith(tradeName: trade, equipmentSelected: nextEquipment);
  }

  /// 현장 목록에서 고른 현장 — 이름·위치·기간을 그 현장 값으로 채웁니다.
  /// (2026-12-18 팀장 직접 검수 26·27)
  void applySite({
    required String siteId,
    required String siteName,
    required String region,
    required String addressDetail,
    required DateTime startDate,
    required DateTime endDate,
  }) {
    state = state.copyWith(
      siteId: siteId,
      savedSiteMode: true,
      savedSiteFromPicker: true,
      siteName: siteName,
      region: region,
      addressDetail: addressDetail,
      workStartDate: startDate,
      workEndDate: endDate,
    );
  }

  /// 공고 복제·최근 공고 불러오기에서 저장된 현장이 확인되면 그 현장에 연결합니다
  /// (2026-12-19 재검수 4 — 중복 현장 생성 방지).
  void linkSavedSite(String siteId) {
    state = state.copyWith(
      siteId: siteId,
      savedSiteMode: true,
      savedSiteFromPicker: false,
    );
  }

  /// prefill의 현장 id가 저장된 현장 목록에 없으면 연결을 끊고 `새 현장 입력`으로 둡니다.
  void unlinkMissingSite() {
    state = state.copyWith(siteId: '', savedSiteMode: false);
  }

  /// `[새 현장 입력]`으로 전환 — 현장 연결을 끊고 현장 주소도 비웁니다.
  ///
  /// 사용자가 `기존 현장 불러오기` 목록에서 고른 현장이었다면 그 현장이 채웠던
  /// 현장명·공종·일당·기간·준비물까지 초기값으로 되돌립니다 (2026-12-19 재검수 3).
  /// (인력배치·공고 수정처럼 넘어온 초기값은 주소만 비우고 보존합니다)
  void useNewSite() {
    if (state.savedSiteFromPicker) {
      final reset = JobRegistrationState.initial(
        employerName: state.employerName,
        employerPhone: state.employerPhone,
      );
      state = state.copyWith(
        siteId: '',
        savedSiteMode: false,
        savedSiteFromPicker: false,
        clearAddress: true,
        siteName: '',
        clearTrade: true,
        gradeSlots: reset.gradeSlots,
        totalHeadcount: reset.totalHeadcount,
        workStartDate: reset.workStartDate,
        workEndDate: reset.workEndDate,
        workStartTime: reset.workStartTime,
        workEndTime: reset.workEndTime,
        equipmentSelected: const {},
      );
      return;
    }
    state = state.copyWith(
      siteId: '',
      savedSiteMode: false,
      clearAddress: true,
    );
  }

  /// `[기존 현장 불러오기]`로 전환 — 목록에서 현장을 고르기 전까지는 지금 값을 둡니다.
  void switchToSavedSiteMode() {
    if (state.savedSiteMode) return;
    state = state.copyWith(savedSiteMode: true);
  }

  void setRecruitAsTeam(bool value) =>
      state = state.copyWith(recruitAsTeam: value);

  /// 모집 등급 켜기/끄기 — 복수 선택 (2026-12-19 팀장 지시)
  void toggleGradeSelected(SkillLevel level) {
    state = state.copyWith(
      gradeSlots: _updateSlot(level, (s) => s.copyWith(selected: !s.selected)),
    );
  }

  /// 모집 등급을 명시적으로 켜기/끄기
  void setGradeSelected(SkillLevel level, bool selected) {
    state = state.copyWith(
      gradeSlots: _updateSlot(level, (s) => s.copyWith(selected: selected)),
    );
  }

  /// 총 모집 인원 N명 — 0~99명
  void setTotalHeadcount(int headcount) {
    state = state.copyWith(totalHeadcount: headcount.clamp(0, 99));
  }

  void setGradeWageManwon(SkillLevel level, int manwon) {
    // 일당은 만원 단위 0~1,000만원 밖이면 받지 않습니다.
    final safe = manwon.clamp(0, JobRegistrationState.maxDailyWageManwon);
    state = state.copyWith(
      gradeSlots: _updateSlot(level, (s) => s.copyWith(dailyWageManwon: safe)),
    );
  }

  List<GradeSlotState> _updateSlot(
    SkillLevel level,
    GradeSlotState Function(GradeSlotState) update,
  ) {
    return state.gradeSlots
        .map((s) => s.skillLevel == level ? update(s) : s)
        .toList();
  }

  void setWorkStartDate(DateTime date) =>
      state = state.copyWith(workStartDate: date);

  void setWorkEndDate(DateTime date) =>
      state = state.copyWith(workEndDate: date);

  void setWorkStartTime(String time) =>
      state = state.copyWith(workStartTime: time);

  void setWorkEndTime(String time) => state = state.copyWith(workEndTime: time);

  void toggleEquipment(String item) {
    final next = Set<String>.from(state.equipmentSelected);
    if (next.contains(item)) {
      next.remove(item);
    } else {
      next.add(item);
    }
    state = state.copyWith(equipmentSelected: next);
  }

  /// 요청 장비 칩에 없는 **준비물 직접 입력** — 기존 공고의 준비물(`실리콘건`,
  /// `도배칼 · 솔` 등)을 그대로 채워 두고 고치고 뺄 수 있게 합니다
  /// (2026-12-19 조민2 검수 2).
  void addEquipment(String item) {
    final trimmed = item.trim();
    if (trimmed.isEmpty) return;
    if (state.equipmentSelected.contains(trimmed)) return;
    state = state.copyWith(
      equipmentSelected: {...state.equipmentSelected, trimmed},
    );
  }

  void removeEquipment(String item) {
    if (!state.equipmentSelected.contains(item)) return;
    final next = Set<String>.from(state.equipmentSelected)..remove(item);
    state = state.copyWith(equipmentSelected: next);
  }

  void setDescription(String value) {
    state = state.copyWith(
      description: value,
      descriptionHasPhone: PhoneGuard.containsPhoneNumber(value),
    );
  }

  /// 지급 방식은 **단일 선택** (스펙 1.1.1 — 당일/익일/마감 후/주급/월말)
  void selectPayment(String method) {
    state = state.copyWith(paymentMethods: {method});
  }

  void setEmployerName(String value) {
    _employerNameEdited = true;
    state = state.copyWith(employerName: value);
  }

  void setEmployerPhone(String value) {
    _employerPhoneEdited = true;
    state = state.copyWith(employerPhone: value);
  }

  /// 등록 폼 → JobPostingMock (application 레이어)
  ///
  /// 열어 둔 모집 등급을 `recruitGrades`로, 총 인원을 `headcount`로 담습니다.
  /// `gradeRequirements`에는 등급별 **일당**만 담습니다(headcount 0 — 정원은
  /// 등급별로 나누지 않고 `headcount` 하나로 셉니다).
  JobPostingMock? buildJobPosting() {
    if (!state.canSubmit) return null;

    final activeSlots = state.selectedSlots;
    if (activeSlots.isEmpty || state.totalHeadcount <= 0) return null;

    final requirements = activeSlots
        .map(
          (s) => GradeRequirement(
            skillLevel: s.skillLevel,
            headcount: 0,
            dailyWageWon: s.dailyWageManwon * 10000,
          ),
        )
        .toList();

    final representative = _representativeSkill(activeSlots);
    final maxWage = requirements
        .map((r) => r.dailyWageWon)
        .fold(0, (a, b) => a > b ? a : b);

    final id = 'job-${DateTime.now().millisecondsSinceEpoch}';

    return JobPostingMock(
      id: id,
      siteName: state.siteName.trim(),
      tradeName: state.tradeName!,
      region: state.region,
      addressDetail: state.addressDetail,
      skillLevel: representative,
      headcount: state.totalHeadcount,
      dailyWage: maxWage > 0 ? maxWage : 0,
      gradeRequirements: requirements,
      recruitGrades: [for (final s in activeSlots) s.skillLevel],
      recruitAsTeam: state.recruitAsTeam,
      offerDailyWage: true,
      workStartDate: state.workStartDate!,
      workEndDate: state.workEndDate!,
      workStartTime: state.workStartTime,
      workEndTime: state.workEndTime,
      description: state.description.trim(),
      equipmentNeeded: state.equipmentSelected.toList()..sort(),
      paymentMethods: state.paymentMethods.toList()..sort(),
      employerName: state.employerName.trim(),
      employerPhone: state.employerPhone.trim(),
      // 새로 올리는 공고도 **내 업체(봉담 인테리어)** 공고입니다 — 게시판 카드의 회사명과
      // My 회사명이 같아야 하고, `내 구인 현황`에도 이 기준으로 들어옵니다 (2026-12-19 확인 1건).
      employer: Mocks.myEmployerBundle,
      viewCount: 0,
      supportCount: 0,
      siteId: state.siteId,
      parkingAvailable: state.parkingAvailable,
      mealProvided: true,
      // 등록 화면은 늘 공개 공고를 만듭니다 (검수 34 보류).
      isPrivate: false,
      entryPath: state.entryPath,
      latitude: state.latitude,
      longitude: state.longitude,
    );
  }

  SkillLevel _representativeSkill(List<GradeSlotState> active) {
    for (final level in [
      SkillLevel.senior,
      SkillLevel.mid,
      SkillLevel.junior,
    ]) {
      if (active.any((s) => s.skillLevel == level)) return level;
    }
    return active.first.skillLevel;
  }
}

final jobRegistrationProvider =
    StateNotifierProvider.autoDispose<
      JobRegistrationNotifier,
      JobRegistrationState
    >((ref) {
      // 구인자 정보 기본값 — 내 업체 프로필(대표자명·대표 전화)과 연동.
      final company = ref.read(companyProfileProvider);
      final notifier = JobRegistrationNotifier(
        employerName: company.managerName,
        employerPhone: company.phone,
      );
      // 콜드 스타트에는 업체 프로필이 데모 값으로 시작해 저장된 값으로 비동기 로드됩니다.
      // 로드가 끝나는 즉시 폼 기본값에 반영합니다 (2026-12-19 다현 검수 1).
      ref.listen<CompanyProfile>(companyProfileProvider, (_, next) {
        notifier.applyCompanyProfile(
          managerName: next.managerName,
          phone: next.phone,
        );
      });
      return notifier;
    });
