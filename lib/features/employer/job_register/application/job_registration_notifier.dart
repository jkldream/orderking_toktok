import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/phone_guard.dart';
import 'package:order_king/core/utils/phone_number.dart';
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
  });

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
}

/// 등록 폼을 열기 전에 채워 둘 값 (팔레트·인력배치에서 넘김)
final jobRegistrationPrefillProvider = StateProvider<JobPrefillData?>(
  (ref) => null,
);

/// 등급별 슬롯 (초공 / 준공 / 기공)
class GradeSlotState {
  const GradeSlotState({
    required this.skillLevel,
    this.headcount = 0,
    this.dailyWageManwon = 0,
  });

  final SkillLevel skillLevel;
  final int headcount;
  final int dailyWageManwon;

  GradeSlotState copyWith({int? headcount, int? dailyWageManwon}) {
    return GradeSlotState(
      skillLevel: skillLevel,
      headcount: headcount ?? this.headcount,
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
    this.entryPath = JobEntryPath.board,
  });

  final String siteName;
  final String region;
  final String addressDetail;
  final String? tradeName;
  final bool offerDailyWage;
  final bool recruitAsTeam;
  final List<GradeSlotState> gradeSlots;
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

  /// 공고 입구 — 게시판에서 쓰면 `BOARD`(무조건 공개), 인력배치에서 넘어오면
  /// `SCHEDULE` (스펙 0.4·1.1, v1.9.0). 어느 쪽이든 공개 공고입니다.
  final JobEntryPath entryPath;

  static JobRegistrationState initial() {
    final now = DateTime.now();
    return JobRegistrationState(
      gradeSlots: [
        GradeSlotState(
          skillLevel: SkillLevel.junior,
          dailyWageManwon: Mocks.defaultDailyWageManwonByLevel['초공']!,
        ),
        GradeSlotState(
          skillLevel: SkillLevel.mid,
          dailyWageManwon: Mocks.defaultDailyWageManwonByLevel['준공']!,
        ),
        GradeSlotState(
          skillLevel: SkillLevel.senior,
          headcount: 1,
          dailyWageManwon: Mocks.defaultDailyWageManwonByLevel['기공']!,
        ),
      ],
      workStartDate: now.add(const Duration(days: 2)),
      workEndDate: now.add(const Duration(days: 4)),
      employerName: Mocks.registerEmployerPrefill.name,
      employerPhone: Mocks.registerEmployerPrefill.phone,
    );
  }

  int get totalHeadcount => gradeSlots.fold(0, (sum, s) => sum + s.headcount);

  int get workDays {
    if (workStartDate == null || workEndDate == null) return 0;
    return workEndDate!.difference(workStartDate!).inDays + 1;
  }

  int get estimatedTotalWon {
    if (workDays <= 0) return 0;
    var total = 0;
    for (final slot in gradeSlots) {
      if (slot.headcount <= 0) continue;
      total += slot.headcount * slot.dailyWageManwon * 10000 * workDays;
    }
    return total;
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
    if (addressDetail.trim().isEmpty) missing.add('상세 주소');
    if (totalHeadcount <= 0) missing.add('모집 인원');
    for (final slot in gradeSlots) {
      if (slot.headcount <= 0) continue;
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
    final parts = gradeSlots
        .where((s) => s.headcount > 0)
        .map((s) => '${s.skillLevel.label} ${s.headcount}명')
        .toList();
    if (parts.isEmpty) return '모집 —';
    return '모집 ${parts.join(', ')}';
  }

  JobRegistrationState copyWith({
    String? siteName,
    String? region,
    String? addressDetail,
    String? tradeName,
    bool? offerDailyWage,
    bool? recruitAsTeam,
    List<GradeSlotState>? gradeSlots,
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
    JobEntryPath? entryPath,
    bool clearTrade = false,
  }) {
    return JobRegistrationState(
      siteName: siteName ?? this.siteName,
      region: region ?? this.region,
      addressDetail: addressDetail ?? this.addressDetail,
      tradeName: clearTrade ? null : (tradeName ?? this.tradeName),
      offerDailyWage: offerDailyWage ?? this.offerDailyWage,
      recruitAsTeam: recruitAsTeam ?? this.recruitAsTeam,
      gradeSlots: gradeSlots ?? this.gradeSlots,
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
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      siteId: siteId ?? this.siteId,
      entryPath: entryPath ?? this.entryPath,
    );
  }
}

class JobRegistrationNotifier extends StateNotifier<JobRegistrationState> {
  JobRegistrationNotifier() : super(JobRegistrationState.initial());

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
  void applyPrefill(JobPrefillData prefill) {
    state = state.copyWith(
      siteName: prefill.siteName,
      siteId: prefill.siteId,
      entryPath: prefill.entryPath,
      tradeName: prefill.trade,
      workStartDate: prefill.startDate,
      workEndDate: prefill.endDate,
      recruitAsTeam: prefill.recruitAsTeam,
      gradeSlots: [
        GradeSlotState(
          skillLevel: SkillLevel.junior,
          headcount: prefill.junior,
          dailyWageManwon: (prefill.juniorWageWon / 10000).round(),
        ),
        GradeSlotState(
          skillLevel: SkillLevel.mid,
          headcount: prefill.mid,
          dailyWageManwon: (prefill.midWageWon / 10000).round(),
        ),
        GradeSlotState(
          skillLevel: SkillLevel.senior,
          headcount: prefill.senior,
          dailyWageManwon: (prefill.seniorWageWon / 10000).round(),
        ),
      ],
    );
  }

  void setParking(bool? value) =>
      state = state.copyWith(parkingAvailable: value);

  /// 식사 제공은 항상 켜져 있습니다 (검수 28 — 끄는 옵션 없음).
  void setMeal(bool value) => state = state.copyWith(mealProvided: value);

  void setTrade(String trade) => state = state.copyWith(tradeName: trade);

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
      siteName: siteName,
      region: region,
      addressDetail: addressDetail,
      workStartDate: startDate,
      workEndDate: endDate,
    );
  }

  /// 새 현장으로 돌리기 — 현장 연결만 끊고 입력한 현장명은 그대로 둡니다.
  void useNewSite() => state = state.copyWith(siteId: '', addressDetail: '');

  void setRecruitAsTeam(bool value) =>
      state = state.copyWith(recruitAsTeam: value);

  void setGradeHeadcount(SkillLevel level, int headcount) {
    // 마릿수(인원)는 정수 0~99명만 허용합니다.
    final safe = headcount.clamp(0, 99);
    state = state.copyWith(
      gradeSlots: _updateSlot(level, (s) => s.copyWith(headcount: safe)),
    );
  }

  void setGradeWageManwon(SkillLevel level, int manwon) {
    // 일당은 만원 단위 0~1,000만원 밖이면 받지 않습니다.
    final safe = manwon.clamp(0, JobRegistrationState.maxDailyWageManwon);
    state = state.copyWith(
      gradeSlots: _updateSlot(
        level,
        (s) => s.copyWith(dailyWageManwon: safe),
      ),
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

  void setEmployerName(String value) =>
      state = state.copyWith(employerName: value);

  void setEmployerPhone(String value) =>
      state = state.copyWith(employerPhone: value);

  /// 등록 폼 → JobPostingMock (application 레이어)
  JobPostingMock? buildJobPosting() {
    if (!state.canSubmit) return null;

    final activeSlots = state.gradeSlots.where((s) => s.headcount > 0).toList();
    if (activeSlots.isEmpty) return null;

    final requirements = activeSlots
        .map(
          (s) => GradeRequirement(
            skillLevel: s.skillLevel,
            headcount: s.headcount,
            dailyWageWon: s.dailyWageManwon * 10000,
          ),
        )
        .toList();

    final representative = _representativeSkill(activeSlots);
    final totalHead = state.totalHeadcount;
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
      headcount: totalHead,
      dailyWage: maxWage > 0 ? maxWage : 0,
      gradeRequirements: requirements,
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
    >((ref) => JobRegistrationNotifier());
