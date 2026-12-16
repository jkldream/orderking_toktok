import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/phone_guard.dart';
import 'package:order_king/shared/models/ui_models.dart';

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

  GradeSlotState copyWith({
    int? headcount,
    int? dailyWageManwon,
  }) {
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

  int get totalHeadcount =>
      gradeSlots.fold(0, (sum, s) => sum + s.headcount);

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

  /// 등록을 막고 있는 필수 항목 — 화면 아래 단추 옆에 그대로 보여 줍니다.
  /// (단추만 회색으로 두면 무엇을 채워야 하는지 알 수 없습니다)
  List<String> get missingLabels {
    final missing = <String>[];
    if (siteName.trim().isEmpty) missing.add('현장명');
    if (tradeName == null || tradeName!.isEmpty) missing.add('공종');
    if (region.isEmpty) missing.add('현장 위치');
    if (totalHeadcount <= 0) missing.add('모집 인원');
    if (workStartDate == null || workEndDate == null) {
      missing.add('근무 일정');
    } else if (workEndDate!.isBefore(workStartDate!)) {
      missing.add('근무 일정(끝나는 날이 시작일보다 빠릅니다)');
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
    );
  }
}

class JobRegistrationNotifier extends StateNotifier<JobRegistrationState> {
  JobRegistrationNotifier() : super(JobRegistrationState.initial());

  void setSiteName(String value) => state = state.copyWith(siteName: value);

  void setAddress({required String region, required String addressDetail}) {
    state = state.copyWith(region: region, addressDetail: addressDetail);
  }

  void setTrade(String trade) => state = state.copyWith(tradeName: trade);

  void setRecruitAsTeam(bool value) =>
      state = state.copyWith(recruitAsTeam: value);

  void setGradeHeadcount(SkillLevel level, int headcount) {
    state = state.copyWith(
      gradeSlots: _updateSlot(level, (s) => s.copyWith(headcount: headcount)),
    );
  }

  void setGradeWageManwon(SkillLevel level, int manwon) {
    state = state.copyWith(
      gradeSlots: _updateSlot(level, (s) => s.copyWith(dailyWageManwon: manwon)),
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

  void setWorkEndDate(DateTime date) => state = state.copyWith(workEndDate: date);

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

  void togglePayment(String method) {
    final next = Set<String>.from(state.paymentMethods);
    if (next.contains(method)) {
      next.remove(method);
    } else {
      next.add(method);
    }
    state = state.copyWith(paymentMethods: next);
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
      employer: Mocks.employers.first,
      viewCount: 0,
      supportCount: 0,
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

final jobRegistrationProvider = StateNotifierProvider.autoDispose<
    JobRegistrationNotifier, JobRegistrationState>(
  (ref) => JobRegistrationNotifier(),
);
