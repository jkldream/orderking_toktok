import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/common/applications/application/contract_change_models.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 목업 모델 ↔ JSON — [OkLocalStore]에 넣고 꺼내는 변환 한 곳.
///
/// 값이 하나 늘어나도 **읽는 쪽이 기본값으로 버티게** 만들었습니다(없으면 0·빈 값).
/// 그래서 예전에 저장한 값이 남아 있어도 새로고침이 깨지지 않습니다.
abstract final class OkLocalCodec {
  OkLocalCodec._();

  // ── 날짜 ────────────────────────────────────────────────────────
  static String day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static String stamp(DateTime d) => d.toIso8601String();

  static DateTime? parseDay(Object? value) {
    if (value is! String || value.isEmpty) return null;
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  static DateTime? parseStamp(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value);
  }

  static int asInt(Object? value, [int fallback = 0]) =>
      value is int ? value : (value is num ? value.toInt() : fallback);

  static double asDouble(Object? value, [double fallback = 0]) =>
      value is num ? value.toDouble() : fallback;

  static String asString(Object? value, [String fallback = '']) =>
      value is String ? value : fallback;

  static bool? asBoolOrNull(Object? value) => value is bool ? value : null;

  static List<String> asStrings(Object? value) =>
      value is List ? value.whereType<String>().toList() : const <String>[];

  /// 등급 구성 같은 `Map<String, int>` (예: `{'기공': 2, '준공': 1}`) ↔ JSON
  static Map<String, int>? intMapFromJson(Object? raw) {
    if (raw is! Map) return null;
    final out = <String, int>{};
    for (final entry in raw.entries) {
      final key = entry.key?.toString() ?? '';
      if (key.isEmpty) continue;
      out[key] = asInt(entry.value);
    }
    return out;
  }

  static JobEntryPath _entryPathFrom(String name) =>
      JobEntryPath.values.firstWhere(
        (p) => p.name == name || p.dbCode == name,
        orElse: () => JobEntryPath.board,
      );

  // ── 현장 ────────────────────────────────────────────────────────
  static Map<String, dynamic> processToJson(SiteProcessMock p) => {
    'id': p.id,
    'name': p.name,
    'start': day(p.startDate),
    'end': day(p.endDate),
    'color': p.colorOverrideArgb,
    'senior': p.seniorHeadcount,
    'mid': p.midHeadcount,
    'junior': p.juniorHeadcount,
    'seniorWage': p.seniorWageWon,
    'midWage': p.midWageWon,
    'juniorWage': p.juniorWageWon,
    'material': p.materialCostWon,
    'plannedDays': p.plannedDays,
  };

  static SiteProcessMock? processFromJson(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.cast<Object?, Object?>();
    final start = parseDay(map['start']);
    final end = parseDay(map['end']);
    if (start == null || end == null) return null;
    return SiteProcessMock(
      id: asString(map['id']),
      name: asString(map['name']),
      startDate: start,
      endDate: end,
      colorOverrideArgb: map['color'] is int ? map['color'] as int : null,
      seniorHeadcount: asInt(map['senior']),
      midHeadcount: asInt(map['mid']),
      juniorHeadcount: asInt(map['junior']),
      seniorWageWon: asInt(map['seniorWage'], 250000),
      midWageWon: asInt(map['midWage'], 200000),
      juniorWageWon: asInt(map['juniorWage'], 150000),
      materialCostWon: asInt(map['material']),
      plannedDays: asInt(map['plannedDays']),
    );
  }

  static Map<String, dynamic> siteToJson(EmployerSiteMock s) => {
    'id': s.id,
    'name': s.siteName,
    'start': day(s.startDate),
    'end': day(s.endDate),
    'color': s.rainbowIndex,
    'address': s.address,
    'lat': s.latitude,
    'lng': s.longitude,
    'clientName': s.clientName,
    'clientPhone': s.clientPhone,
    'processes': s.processes.map(processToJson).toList(),
    'activeTrade': s.activeTrade,
    'budget': s.budgetWon,
    'spent': s.spentWon,
    'laborByTrade': [
      for (final row in s.laborCostsByTrade)
        {'trade': row.trade, 'won': row.won},
    ],
    'shares': [
      for (final row in s.topTradeShares)
        {'trade': row.trade, 'percent': row.percent},
    ],
    'confirmed': s.confirmedProcessNames,
    'waiting': s.waitingApplicants,
    'contacts': s.acceptedContacts,
    'badge': s.lifecycleBadge,
    'awaitingPayment': s.awaitingPayment,
    'jobId': s.jobId,
    'closedAt': s.closedAt == null ? null : stamp(s.closedAt!),
    'seniorPlanned': s.seniorPlanned,
    'midPlanned': s.midPlanned,
    'juniorPlanned': s.juniorPlanned,
    'seniorManDaysPlanned': s.seniorManDaysPlanned,
    'midManDaysPlanned': s.midManDaysPlanned,
    'juniorManDaysPlanned': s.juniorManDaysPlanned,
  };

  static EmployerSiteMock? siteFromJson(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.cast<Object?, Object?>();
    final start = parseDay(map['start']);
    final end = parseDay(map['end']);
    final id = asString(map['id']);
    if (start == null || end == null || id.isEmpty) return null;
    final processes = <SiteProcessMock>[
      for (final p
          in (map['processes'] is List ? map['processes'] as List : []))
        if (processFromJson(p) case final SiteProcessMock process) process,
    ];
    return EmployerSiteMock(
      id: id,
      siteName: asString(map['name']),
      startDate: start,
      endDate: end,
      rainbowIndex: asInt(map['color']),
      address: asString(map['address']),
      latitude: map['lat'] is num ? (map['lat'] as num).toDouble() : null,
      longitude: map['lng'] is num ? (map['lng'] as num).toDouble() : null,
      clientName: asString(map['clientName']),
      clientPhone: asString(map['clientPhone']),
      processes: processes,
      activeTrade: asString(map['activeTrade']),
      budgetWon: asInt(map['budget']),
      spentWon: asInt(map['spent']),
      laborCostsByTrade: [
        for (final row
            in (map['laborByTrade'] is List ? map['laborByTrade'] as List : []))
          if (row is Map)
            (trade: asString(row['trade']), won: asInt(row['won'])),
      ],
      topTradeShares: [
        for (final row in (map['shares'] is List ? map['shares'] as List : []))
          if (row is Map)
            (trade: asString(row['trade']), percent: asInt(row['percent'])),
      ],
      confirmedProcessNames: asStrings(map['confirmed']),
      waitingApplicants: asInt(map['waiting']),
      acceptedContacts: asInt(map['contacts']),
      lifecycleBadge: asString(map['badge'], '🚧 진행 중'),
      awaitingPayment: map['awaitingPayment'] == true,
      jobId: asString(map['jobId']),
      closedAt: parseStamp(map['closedAt']),
      seniorPlanned: asInt(map['seniorPlanned']),
      midPlanned: asInt(map['midPlanned']),
      juniorPlanned: asInt(map['juniorPlanned']),
      seniorManDaysPlanned: asInt(map['seniorManDaysPlanned']),
      midManDaysPlanned: asInt(map['midManDaysPlanned']),
      juniorManDaysPlanned: asInt(map['juniorManDaysPlanned']),
    );
  }

  // ── 구인공고 ───────────────────────────────────────────────────
  static Map<String, dynamic> bundleToJson(NicknameBundleData b) => {
    'profileId': b.profileId,
    'nickname': b.nickname,
    'role': b.role.name,
    'paidCompleted': b.paidCompletedCount,
    'unpaid': b.unpaidCount,
    'totalRecruitCount': b.totalRecruitCount,
    'contractCount': b.contractCount,
    'cancelCount': b.cancelCount,
    'rehireCount': b.rehireCount,
    'statsMonth': b.statsMonth,
  };

  static NicknameBundleData bundleFromJson(Object? raw) {
    if (raw is! Map) {
      return const NicknameBundleData(profileId: 'saved', nickname: '업체');
    }
    final map = raw.cast<Object?, Object?>();
    final paid = asInt(map['paidCompleted']);
    final unpaid = asInt(map['unpaid']);
    // 옛 저장값(월·총 구인 품수)에는 누적 구인이 없습니다 — 이때는 정산 대상
    // 계약 수(입금 완료 + 미지불)를 누적 구인으로 써서 0명이 보이지 않게 합니다.
    final recruit = map.containsKey('totalRecruitCount')
        ? asInt(map['totalRecruitCount'])
        : paid + unpaid;
    return NicknameBundleData(
      profileId: asString(map['profileId'], 'saved'),
      nickname: asString(map['nickname'], '업체'),
      role: asString(map['role']) == BundleRole.worker.name
          ? BundleRole.worker
          : BundleRole.employer,
      paidCompletedCount: paid,
      unpaidCount: unpaid,
      totalRecruitCount: recruit,
      contractCount: asInt(map['contractCount']),
      cancelCount: asInt(map['cancelCount']),
      rehireCount: asInt(map['rehireCount']),
      statsMonth: asString(map['statsMonth']),
    );
  }

  static Map<String, dynamic> gradesToJson(List<GradeRequirement> grades) => {
    'grades': [
      for (final g in grades)
        {
          'level': g.skillLevel.name,
          'headcount': g.headcount,
          'wage': g.dailyWageWon,
        },
    ],
  };

  static List<GradeRequirement> gradesFromJson(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final row in raw)
        if (row is Map)
          GradeRequirement(
            skillLevel: _levelFrom(asString(row['level'])),
            headcount: asInt(row['headcount']),
            dailyWageWon: asInt(row['wage']),
          ),
    ];
  }

  static SkillLevel _levelFrom(String name) => SkillLevel.values.firstWhere(
    (level) => level.name == name,
    orElse: () => SkillLevel.senior,
  );

  /// 모집 등급 이름 목록(`['senior','mid']`) → SkillLevel 목록
  static List<SkillLevel> _levelsFrom(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final row in raw)
        if (row is String &&
            SkillLevel.values.any((level) => level.name == row))
          _levelFrom(row),
    ];
  }

  static Map<String, dynamic> jobToJson(JobPostingMock j) => {
    'id': j.id,
    'siteName': j.siteName,
    'trade': j.tradeName,
    'region': j.region,
    'addressDetail': j.addressDetail,
    'level': j.skillLevel.name,
    'headcount': j.headcount,
    'dailyWage': j.dailyWage,
    'grades': gradesToJson(j.gradeRequirements)['grades'],
    'recruitGrades': [for (final l in j.recruitGrades) l.name],
    'recruitAsTeam': j.recruitAsTeam,
    'workStart': day(j.workStartDate),
    'workEnd': day(j.workEndDate),
    'workStartTime': j.workStartTime,
    'workEndTime': j.workEndTime,
    'description': j.description,
    'equipment': j.equipmentNeeded,
    'payMethods': j.paymentMethods,
    'employerName': j.employerName,
    'employerPhone': j.employerPhone,
    'siteId': j.siteId,
    'round': j.round,
    'status': j.status.name,
    'parking': j.parkingAvailable,
    'meal': j.mealProvided,
    'latitude': j.latitude,
    'longitude': j.longitude,
    'isPrivate': j.isPrivate,
    'entryPath': j.entryPath.name,
    'isHidden': j.isHidden,
    'hiddenAt': j.hiddenAt == null ? null : stamp(j.hiddenAt!),
    'hiddenBy': j.hiddenBy,
    'isUrgent': j.isUrgent,
    'viewCount': j.viewCount,
    'supportCount': j.supportCount,
    'employer': bundleToJson(j.employer),
  };

  static JobPostingMock? jobFromJson(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.cast<Object?, Object?>();
    final id = asString(map['id']);
    final start = parseDay(map['workStart']);
    final end = parseDay(map['workEnd']);
    if (id.isEmpty || start == null || end == null) return null;
    final status = JobPostStatus.values.firstWhere(
      (s) => s.name == asString(map['status']),
      orElse: () => JobPostStatus.open,
    );
    return JobPostingMock(
      id: id,
      siteName: asString(map['siteName']),
      tradeName: asString(map['trade']),
      region: asString(map['region']),
      addressDetail: asString(map['addressDetail']),
      skillLevel: _levelFrom(asString(map['level'])),
      headcount: asInt(map['headcount']),
      dailyWage: asInt(map['dailyWage']),
      gradeRequirements: gradesFromJson(map['grades']),
      recruitGrades: _levelsFrom(map['recruitGrades']),
      recruitAsTeam: map['recruitAsTeam'] == true,
      workStartDate: start,
      workEndDate: end,
      workStartTime: asString(map['workStartTime'], '08:00'),
      workEndTime: asString(map['workEndTime'], '17:00'),
      description: asString(map['description']),
      equipmentNeeded: asStrings(map['equipment']),
      paymentMethods: asStrings(map['payMethods']),
      employerName: asString(map['employerName']),
      employerPhone: asString(map['employerPhone']),
      siteId: asString(map['siteId']),
      round: asInt(map['round'], 1),
      status: status,
      parkingAvailable: asBoolOrNull(map['parking']),
      mealProvided: asBoolOrNull(map['meal']),
      latitude: map['latitude'] is num
          ? (map['latitude'] as num).toDouble()
          : null,
      longitude: map['longitude'] is num
          ? (map['longitude'] as num).toDouble()
          : null,
      isPrivate: map['isPrivate'] == true,
      entryPath: _entryPathFrom(asString(map['entryPath'])),
      isHidden: map['isHidden'] == true,
      hiddenAt: parseStamp(map['hiddenAt']),
      hiddenBy: map['hiddenBy'] is String ? map['hiddenBy'] as String : null,
      isUrgent: map['isUrgent'] == true,
      viewCount: asInt(map['viewCount']),
      supportCount: asInt(map['supportCount']),
      employer: bundleFromJson(map['employer']),
    );
  }

  // ── 지원 ───────────────────────────────────────────────────────
  static Map<String, dynamic> snapshotToJson(JobConditionSnapshot s) => {
    'siteName': s.siteName,
    'trade': s.trade,
    'region': s.region,
    'addressDetail': s.addressDetail,
    'grades': gradesToJson(s.grades)['grades'],
    'headcount': s.headcount,
    'dailyWage': s.dailyWage,
    'workStart': day(s.workStartDate),
    'workEnd': day(s.workEndDate),
    'workStartTime': s.workStartTime,
    'workEndTime': s.workEndTime,
    'payMethod': s.payMethod,
    'description': s.description,
    'equipment': s.equipmentNeeded,
    'employerName': s.employerName,
    'round': s.round,
    'takenAt': stamp(s.takenAt),
    'parking': s.parkingAvailable,
    'meal': s.mealProvided,
    'isUrgent': s.isUrgent,
    'isTeam': s.isTeam,
    'openGrades': [for (final l in s.openGrades) l.name],
  };

  static JobConditionSnapshot? snapshotFromJson(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.cast<Object?, Object?>();
    final start = parseDay(map['workStart']);
    final end = parseDay(map['workEnd']);
    final takenAt = parseStamp(map['takenAt']);
    if (start == null || end == null || takenAt == null) return null;
    return JobConditionSnapshot(
      siteName: asString(map['siteName']),
      trade: asString(map['trade']),
      region: asString(map['region']),
      addressDetail: asString(map['addressDetail']),
      grades: gradesFromJson(map['grades']),
      headcount: asInt(map['headcount']),
      dailyWage: asInt(map['dailyWage']),
      workStartDate: start,
      workEndDate: end,
      workStartTime: asString(map['workStartTime'], '08:00'),
      workEndTime: asString(map['workEndTime'], '17:00'),
      payMethod: asString(map['payMethod'], '당일'),
      description: asString(map['description']),
      equipmentNeeded: asStrings(map['equipment']),
      employerName: asString(map['employerName']),
      round: asInt(map['round'], 1),
      takenAt: takenAt,
      parkingAvailable: asBoolOrNull(map['parking']),
      mealProvided: asBoolOrNull(map['meal']),
      isUrgent: map['isUrgent'] == true,
      isTeam: map['isTeam'] == true,
      openGrades: _levelsFrom(map['openGrades']),
    );
  }

  static Map<String, dynamic> applicationToJson(JobApplication a) => {
    'id': a.id,
    'jobId': a.jobId,
    'workerName': a.workerName,
    'trade': a.trade,
    'techTier': a.techTier,
    'phone': a.phone,
    'intro': a.intro,
    'appliedAt': stamp(a.appliedAt),
    'status': a.status.name,
    'offerSentAt': a.offerSentAt == null ? null : stamp(a.offerSentAt!),
    'expireReason': a.expireReason?.name,
    'fromNetwork': a.fromNetwork,
    'gradeCode': a.gradeCode,
    'offerOrder': a.offerOrder,
    'snapshot': a.snapshot == null ? null : snapshotToJson(a.snapshot!),
    'proposedGradeMix': a.proposedGradeMix,
    'proposalMemo': a.proposalMemo,
    'confirmedGradeMix': a.confirmedGradeMix,
    'proposalConfirmedAt': a.proposalConfirmedAt == null
        ? null
        : stamp(a.proposalConfirmedAt!),
  };

  static JobApplication? applicationFromJson(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.cast<Object?, Object?>();
    final id = asString(map['id']);
    final appliedAt = parseStamp(map['appliedAt']);
    if (id.isEmpty || appliedAt == null) return null;
    return JobApplication(
      id: id,
      jobId: asString(map['jobId']),
      workerName: asString(map['workerName']),
      trade: asString(map['trade']),
      techTier: asString(map['techTier']),
      phone: asString(map['phone']),
      intro: asString(map['intro']),
      appliedAt: appliedAt,
      status: ApplicationStatus.values.firstWhere(
        (s) => s.name == asString(map['status']),
        orElse: () => ApplicationStatus.applied,
      ),
      offerSentAt: parseStamp(map['offerSentAt']),
      expireReason: ApplicationExpireReason.values
          .where((r) => r.name == asString(map['expireReason']))
          .firstOrNull,
      fromNetwork: map['fromNetwork'] == true,
      gradeCode: map['gradeCode'] is String ? map['gradeCode'] as String : null,
      offerOrder: map['offerOrder'] is int ? map['offerOrder'] as int : null,
      snapshot: snapshotFromJson(map['snapshot']),
      proposedGradeMix: intMapFromJson(map['proposedGradeMix']),
      proposalMemo: asString(map['proposalMemo']),
      confirmedGradeMix: intMapFromJson(map['confirmedGradeMix']),
      proposalConfirmedAt: parseStamp(map['proposalConfirmedAt']),
    );
  }

  // ── 계약 ───────────────────────────────────────────────────────
  static Map<String, dynamic> contractToJson(ContractMock c) => {
    'id': c.id,
    'jobId': c.jobId,
    'siteId': c.siteId,
    'workerName': c.workerName,
    'workerPhone': c.workerPhone,
    'trade': c.trade,
    'techTier': c.techTier,
    'start': day(c.startDate),
    'end': day(c.endDate),
    'dailyWage': c.dailyWage,
    'employerName': c.employerName,
    'employerPhone': c.employerPhone,
    'isMockPlacement': c.isMockPlacement,
    'poom': c.poom,
    'workDays': {
      for (final entry in c.workDays.entries) day(entry.key): entry.value,
    },
    'paid': {
      for (final entry in c.paidConfirmedAt.entries)
        day(entry.key): stamp(entry.value),
    },
    'paymentRequestedAt': c.paymentRequestedAt == null
        ? null
        : stamp(c.paymentRequestedAt!),
    'noShow': c.noShow,
    'paymentSentMethod': c.paymentSentMethod,
    'paymentSentAt': c.paymentSentAt == null ? null : stamp(c.paymentSentAt!),
    'payMethod': c.payMethod,
    'snapshot': c.snapshot == null ? null : snapshotToJson(c.snapshot!),
    'contractType': c.contractType.name,
    'teamLeaderName': c.teamLeaderName,
    'unpaidClaimAt': c.unpaidClaimAt == null ? null : stamp(c.unpaidClaimAt!),
    'autoConfirmedAt': c.autoConfirmedAt == null
        ? null
        : stamp(c.autoConfirmedAt!),
    'contractMethod': c.contractMethod?.name,
    'gradeComposition': c.gradeComposition.isEmpty ? null : c.gradeComposition,
    'contractPoom': c.contractPoom,
    'contractAmount': c.contractAmount,
    'contractMemo': c.contractMemo,
    'employerConfirmedAt': c.employerConfirmedAt == null
        ? null
        : stamp(c.employerConfirmedAt!),
    'workerConfirmedAt': c.workerConfirmedAt == null
        ? null
        : stamp(c.workerConfirmedAt!),
    'isTempSaved': c.isTempSaved,
    'notifiedAt': c.notifiedAt == null ? null : stamp(c.notifiedAt!),
    'isMercenary': c.isMercenary,
    'parentContractId': c.parentContractId,
    'contractRound': c.contractRound,
  };

  static ContractMock? contractFromJson(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.cast<Object?, Object?>();
    final id = asString(map['id']);
    final start = parseDay(map['start']);
    final end = parseDay(map['end']);
    if (id.isEmpty || start == null || end == null) return null;

    Map<DateTime, double> workDays = {};
    final rawDays = map['workDays'];
    if (rawDays is Map) {
      for (final entry in rawDays.entries) {
        final key = parseDay(entry.key?.toString());
        if (key == null) continue;
        workDays[key] = asDouble(entry.value, 1);
      }
    }
    Map<DateTime, DateTime> paid = {};
    final rawPaid = map['paid'];
    if (rawPaid is Map) {
      for (final entry in rawPaid.entries) {
        final key = parseDay(entry.key?.toString());
        final at = parseStamp(entry.value);
        if (key == null || at == null) continue;
        paid[key] = at;
      }
    }

    return ContractMock(
      id: id,
      jobId: asString(map['jobId']),
      siteId: asString(map['siteId']),
      workerName: asString(map['workerName']),
      workerPhone: asString(map['workerPhone']),
      trade: asString(map['trade']),
      techTier: asString(map['techTier']),
      startDate: start,
      endDate: end,
      dailyWage: asInt(map['dailyWage']),
      employerName: asString(map['employerName']),
      employerPhone: asString(map['employerPhone']),
      isMockPlacement: map['isMockPlacement'] == true,
      poom: asDouble(map['poom'], 1),
      workDays: workDays,
      paidConfirmedAt: paid,
      paymentRequestedAt: parseStamp(map['paymentRequestedAt']),
      noShow: map['noShow'] == true,
      paymentSentMethod: asString(map['paymentSentMethod']),
      paymentSentAt: parseStamp(map['paymentSentAt']),
      payMethod: asString(map['payMethod']),
      snapshot: snapshotFromJson(map['snapshot']),
      contractType:
          ContractType.values
              .where((t) => t.name == asString(map['contractType']))
              .firstOrNull ??
          ContractType.personal,
      teamLeaderName: asString(map['teamLeaderName']),
      unpaidClaimAt: parseStamp(map['unpaidClaimAt']),
      autoConfirmedAt: parseStamp(map['autoConfirmedAt']),
      contractMethod: ContractMethod.values
          .where((m) => m.name == asString(map['contractMethod']))
          .firstOrNull,
      gradeComposition: intMapFromJson(map['gradeComposition']) ?? const {},
      contractPoom: map['contractPoom'] is num
          ? (map['contractPoom'] as num).toDouble()
          : null,
      contractAmount: map['contractAmount'] is num
          ? (map['contractAmount'] as num).toInt()
          : null,
      contractMemo: asString(map['contractMemo']),
      employerConfirmedAt: parseStamp(map['employerConfirmedAt']),
      workerConfirmedAt: parseStamp(map['workerConfirmedAt']),
      isTempSaved: map['isTempSaved'] == true,
      notifiedAt: parseStamp(map['notifiedAt']),
      isMercenary: map['isMercenary'] == true,
      parentContractId: asString(map['parentContractId']).isEmpty
          ? null
          : asString(map['parentContractId']),
      contractRound: map['contractRound'] is num
          ? (map['contractRound'] as num).toInt().clamp(1, 9999)
          : 1,
    );
  }

  // ── 현장 일지 ──────────────────────────────────────────────────
  static Map<String, dynamic> workLogToJson(WorkLogMock log) => {
    'id': log.id,
    'siteId': log.siteId,
    'date': day(log.date),
    'memo': log.memo,
  };

  static WorkLogMock? workLogFromJson(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.cast<Object?, Object?>();
    final date = parseDay(map['date']);
    final id = asString(map['id']);
    if (date == null || id.isEmpty) return null;
    return WorkLogMock(
      id: id,
      siteId: asString(map['siteId']),
      date: date,
      memo: asString(map['memo']),
    );
  }

  // ── 품수 장부 ──────────────────────────────────────────────────
  static Map<String, dynamic> poomToJson(PoomLedgerState state) => {
    'values': {
      for (final entry in state.values.entries)
        entry.key: {
          for (final dayEntry in entry.value.entries)
            '${dayEntry.key}': dayEntry.value,
        },
    },
    'logs': [
      for (final log in state.logs)
        {
          'contractId': log.contractId,
          'siteId': log.siteId,
          'workerName': log.workerName,
          'day': day(log.day),
          'reason': log.reason.name,
          'before': log.before,
          'after': log.after,
          'at': stamp(log.at),
        },
    ],
  };

  static PoomLedgerState poomFromJson(Object? raw) {
    if (raw is! Map) return const PoomLedgerState();
    final map = raw.cast<Object?, Object?>();
    final values = <String, Map<int, double>>{};
    final rawValues = map['values'];
    if (rawValues is Map) {
      for (final entry in rawValues.entries) {
        final contractId = entry.key?.toString() ?? '';
        if (contractId.isEmpty || entry.value is! Map) continue;
        final perDay = <int, double>{};
        for (final dayEntry in (entry.value as Map).entries) {
          final key = int.tryParse(dayEntry.key?.toString() ?? '');
          if (key == null) continue;
          perDay[key] = asDouble(dayEntry.value, 1);
        }
        values[contractId] = perDay;
      }
    }
    final logs = <PoomExceptionLog>[];
    final rawLogs = map['logs'];
    if (rawLogs is List) {
      for (final row in rawLogs) {
        if (row is! Map) continue;
        final day = parseDay(row['day']);
        final at = parseStamp(row['at']);
        if (day == null || at == null) continue;
        logs.add(
          PoomExceptionLog(
            contractId: asString(row['contractId']),
            siteId: asString(row['siteId']),
            workerName: asString(row['workerName']),
            day: day,
            reason: PoomReason.values.firstWhere(
              (r) => r.name == asString(row['reason']),
              orElse: () => PoomReason.other,
            ),
            before: asDouble(row['before'], 1),
            after: asDouble(row['after'], 1),
            at: at,
          ),
        );
      }
    }
    return PoomLedgerState(values: values, logs: logs);
  }

  // ── 계약 변경 기록 (contract_events 자리) ──────────────────────
  static Map<String, dynamic> changeToJson(ContractChange change) => {
    'id': change.id,
    'contractId': change.contractId,
    'siteId': change.siteId,
    'scopeLabel': change.scopeLabel,
    'kind': change.kind.name,
    'before': change.before,
    'after': change.after,
    'at': stamp(change.at),
    'status': change.status.name,
    'byLabel': change.byLabel,
    'reason': change.reason,
    'targetDate': change.targetDate == null ? null : day(change.targetDate!),
  };

  static ContractChange? changeFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = asString(raw['id']);
    final at = parseStamp(raw['at']);
    if (id.isEmpty || at == null) return null;
    final kindName = asString(raw['kind']);
    final statusName = asString(raw['status']);
    return ContractChange(
      id: id,
      contractId: asString(raw['contractId']),
      siteId: asString(raw['siteId']),
      scopeLabel: asString(raw['scopeLabel']),
      kind:
          ContractChangeKind.values
              .where((k) => k.name == kindName)
              .firstOrNull ??
          ContractChangeKind.poomAdjust,
      before: asString(raw['before']),
      after: asString(raw['after']),
      at: at,
      status:
          ContractChangeStatus.values
              .where((s) => s.name == statusName)
              .firstOrNull ??
          ContractChangeStatus.notified,
      byLabel: asString(raw['byLabel'], '업체'),
      reason: asString(raw['reason']),
      targetDate: parseDay(raw['targetDate']),
    );
  }
}
