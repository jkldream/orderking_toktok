import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';

/// 팀 작업 공간 — 팀 정보·월 달력·단가/발자취·팀 공고·탈퇴/해산.
///
/// 스펙 3.3 확정 사항을 화면에서 쓸 수 있게 목업 단계로 옮긴 저장소입니다.
/// Supabase 연결 때 이 파일의 상태들이 `teams`·`team_members`·`team_settlements`·
/// `team_member_wage_history`·`team_member_events`·`contracts(TEAM/TEAM_MEMBER)`로
/// 그대로 옮겨집니다.

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

// ─────────────────────────────────────────────────────────────────────
// 1. 팀 정보 — 이름·팀장·무료 기한(유료 전환 대비 필드)·해산/위임
// ─────────────────────────────────────────────────────────────────────

TeamInfo initialTeamInfo(DateTime now) => TeamInfo(
  name: '봉담 목수팀',
  leaderName: Mocks.myProfile.nickname,
  createdAt: now.subtract(const Duration(days: 90)),
  freeUntil: null, // v1 전원 무료 — 유료 전환 대비 필드 (스펙 1.11)
  premiumExpiresAt: null,
);

final teamInfoProvider =
    StateNotifierProvider<TeamInfoNotifier, TeamInfo>((ref) {
      return TeamInfoNotifier(
        notifications: ref.read(notificationCenterProvider.notifier),
      );
    });

class TeamInfoNotifier extends StateNotifier<TeamInfo> {
  TeamInfoNotifier({
    this.notifications,
    TeamInfo? initial,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(initial ?? initialTeamInfo(clock?.call() ?? DateTime.now()));

  final NotificationCenter? notifications;
  final DateTime Function() _clock;

  /// 팀 만들기 — 해산했거나 팀이 없을 때 이름을 받아 새 팀을 시작합니다.
  bool createTeam(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    state = TeamInfo(
      name: trimmed,
      leaderName: Mocks.myProfile.nickname,
      createdAt: _clock(),
    );
    notifications?.emit(
      kind: AlertKind.system,
      title: '팀을 만들었습니다',
      body: '$trimmed · 팀원을 초대해 함께 일해 보세요',
      targetRoute: 'team',
      actionLabel: '팀 보기',
    );
    return true;
  }

  /// 팀장 위임 — 진행 중인 팀 계약이 없을 때만 (스펙 3.3).
  bool delegateTo(String memberName) {
    if (state.disbanded || memberName.trim().isEmpty) return false;
    state = state.copyWith(delegatedTo: memberName.trim());
    notifications?.emit(
      kind: AlertKind.teamInvite,
      title: '팀장을 ${memberName.trim()} 님에게 위임했습니다',
      body: '${state.name} · 진행 중인 계약과 팀 정산을 함께 넘깁니다',
      targetRoute: 'team',
      actionLabel: '팀 보기',
    );
    return true;
  }

  /// 팀 해산 — 진행 중인 팀 계약이 없을 때만 (스펙 3.3).
  bool disband() {
    if (state.disbanded) return false;
    state = state.copyWith(disbanded: true, disbandedAt: _clock());
    notifications?.emit(
      kind: AlertKind.system,
      title: '${state.name} 팀을 해산했습니다',
      body: '계약·정산 기록은 그대로 남고, 팀원에게 해산을 알렸습니다',
      targetRoute: 'team',
      actionLabel: '팀 보기',
    );
    return true;
  }
}

/// 팀장 탈퇴·해산을 막는 **진행 중인 팀 계약** (스펙 3.3).
/// 오늘([today])이 계약 기간 안에 있는 팀 계약을 돌려줍니다.
List<TeamContract> leaderLeaveBlockers(
  List<TeamContract> contracts, {
  DateTime? today,
}) {
  final t = _dateOnly(today ?? DateTime.now());
  return contracts.where((c) => c.isOngoingOn(t)).toList();
}

// ─────────────────────────────────────────────────────────────────────
// 2. 팀장 월 달력 — [현장별 | 팀원별], 팀원 고유 색상, 배치·펑크 교체
// ─────────────────────────────────────────────────────────────────────

/// 팀원 정산 숫자 — **팀 달력의 배정이 유일한 출처** (2026-12-18 검수 2).
///
/// 전에는 `Mocks.teamMembers`의 고정 days·poom·금액을 그대로 보여 줘서
/// 팀 달력의 '이번 달 N일'과 숫자가 달랐습니다. 이제 둘 다
/// [TeamCalendarState.workedDaysForMember]로 셉니다.
class TeamMemberFigures {
  const TeamMemberFigures({
    required this.days,
    required this.poomPerDay,
    required this.amount,
  });

  /// 그 달에 실제로 배정된(오늘까지) 날 수
  final int days;

  /// 하루 품수 (반나절 팀원이면 0.5)
  final double poomPerDay;

  /// 정산 합계 = 일수 × 하루 품수 × 내부 일당
  final int amount;
}

/// 팀원 하나의 이번 달 정산 숫자.
///
/// [today]는 화면이 넘깁니다 — 같은 날 두 화면이 같은 값을 쓰도록 합니다.
TeamMemberFigures teamMemberFigures(
  TeamMember member,
  TeamCalendarState calendar, {
  DateTime? today,
  DateTime? month,
}) {
  final t = today ?? DateTime.now();
  final m = month ?? DateTime(t.year, t.month);
  final days = calendar.workedDaysForMember(member.id, m, t);
  return TeamMemberFigures(
    days: days,
    poomPerDay: member.poom,
    amount: (days * member.poom * member.dailyWage).round(),
  );
}

class TeamCalendarState {
  const TeamCalendarState({
    required this.contracts,
    required this.assignments,
    required this.replacements,
    this.memberContracts = const <ContractMock>[],
  });

  final List<TeamContract> contracts;
  final List<TeamAssignment> assignments;
  final List<TeamReplacement> replacements;

  /// 팀원 배치가 만든 **비공개 계약** — 스펙 1.3 "팀원 배치 = 비공개 계약".
  /// 개인·팀 계약과 같은 `contracts` 모형([ContractMock])을 써서 일정·품수·정산·확인
  /// 로직을 그대로 공유합니다(`contract_type = TEAM_MEMBER`).
  final List<ContractMock> memberContracts;

  List<ContractMock> memberContractsOf(String jobId) =>
      memberContracts.where((c) => c.jobId == jobId).toList();

  /// 임시 저장이 아닌 **확정된 배치** — 팀원 달력·팀 정산에 들어가는 줄
  /// (스펙 3.3: 임시 저장은 알림 없음·기술자 달력에 안 깔리고 확정 알림 순간 깔림).
  List<TeamAssignment> get confirmedAssignments =>
      assignments.where((a) => !a.isDraft).toList();

  /// 임시 저장된 배치 — 팀장만 보는 초안
  List<TeamAssignment> get draftAssignments =>
      assignments.where((a) => a.isDraft).toList();

  /// 그날 **확정된** 배정 줄들 (날짜 순, id 순)
  List<TeamAssignment> confirmedOn(DateTime day) {
    final d = _dateOnly(day);
    return confirmedAssignments.where((a) => a.day == d).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
  }

  /// 그날 배정된 줄들 (날짜 순, id 순) — 임시 저장 포함
  List<TeamAssignment> assignmentsOn(DateTime day) {
    final d = _dateOnly(day);
    final list = assignments
        .where((a) => a.day == d)
        .toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    return list;
  }

  /// 이번 달 배정일 수 — 팀원별 보기의 목록에 씁니다.
  int daysForMember(String memberId, DateTime month) => confirmedAssignments
      .where(
        (a) =>
            a.memberId == memberId &&
            a.day.year == month.year &&
            a.day.month == month.month,
      )
      .map((a) => a.day)
      .toSet()
      .length;

  /// 그 달에 **이미 지나간** 배정일 수 (오늘 포함) — 출역 일수의 유일한 기준.
  ///
  /// 팀 정산(금액)과 팀 달력(팀원별 'N일')이 **같은 함수**를 써서 서로 어긍나지
  /// 않습니다 (2026-12-18 기술자 2차 검수 2: 일수·이름 불일치).
  /// 아직 오지 않은 배정은 달력에 막대로 보이지만 출역·정산에는 안 들어갑니다.
  /// **임시 저장(초안)은 세지 않습니다** — 확정 알림으로 깔린 배치만 들어갑니다.
  int workedDaysForMember(String memberId, DateTime month, DateTime today) {
    final t = _dateOnly(today);
    return confirmedAssignments
        .where(
          (a) =>
              a.memberId == memberId &&
              a.day.year == month.year &&
              a.day.month == month.month &&
              !a.day.isAfter(t),
        )
        .map((a) => a.day)
        .toSet()
        .length;
  }

  TeamCalendarState copyWith({
    List<TeamContract>? contracts,
    List<TeamAssignment>? assignments,
    List<TeamReplacement>? replacements,
    List<ContractMock>? memberContracts,
  }) => TeamCalendarState(
    contracts: contracts ?? this.contracts,
    assignments: assignments ?? this.assignments,
    replacements: replacements ?? this.replacements,
    memberContracts: memberContracts ?? this.memberContracts,
  );
}

TeamCalendarState initialTeamCalendar(DateTime now) {
  final today = _dateOnly(now);
  final ongoingStart = today.subtract(const Duration(days: 3));
  final ongoingEnd = today.add(const Duration(days: 2));
  final endedStart = today.subtract(const Duration(days: 12));
  final endedEnd = today.subtract(const Duration(days: 9));

  final contracts = <TeamContract>[
    TeamContract(
      id: 'team-contract-1',
      siteId: 'site-t1',
      siteName: '봉담 다가구주택 목공',
      trade: '목공',
      employerName: '봉담 인테리어',
      startDate: ongoingStart,
      endDate: ongoingEnd,
      headcount: 4,
      dailyWage: 260000,
      siteColorIndex: 18,
      placementConfirmed: true,
      leaderName: Mocks.myProfile.nickname,
      // 실제 배치된 팀원(m1·m2 기공 / m3 준공 / m4 초공)과 **같은 등급별 인원**입니다.
      // 어느 화면이든 이 숫자 하나만 봅니다 (2026-12-18 검수 1).
      gradeHeadcounts: const {'기공': 2, '준공': 1, '초공': 1},
    ),
    TeamContract(
      id: 'team-contract-2',
      siteName: '동탄 빌라 목공',
      trade: '목공',
      employerName: '대성인테리어',
      startDate: endedStart,
      endDate: endedEnd,
      headcount: 3,
      dailyWage: 260000,
      siteColorIndex: 15,
      placementConfirmed: true,
      leaderName: Mocks.myProfile.nickname,
      gradeHeadcounts: const {'기공': 2, '준공': 1},
    ),
    // 체결됐지만 아직 팀원 배치 전인 팀 계약 — 업체 카드에는 팀장·등급별 인원수만 보입니다(3.3).
    TeamContract(
      id: 'team-job-2',
      siteName: '영통 상가 목공',
      trade: '목공',
      employerName: '영통종합인테리어',
      startDate: today.subtract(const Duration(days: 2)),
      endDate: today.add(const Duration(days: 4)),
      headcount: 3,
      dailyWage: 280000,
      siteColorIndex: 16,
      placementConfirmed: false,
      leaderName: Mocks.myProfile.nickname,
      gradeHeadcounts: const {'기공': 2, '준공': 1, '초공': 0},
    ),
  ];

  final assignments = <TeamAssignment>[];
  // 진행 중 팀 계약 — 김성호·박정수·이현우·최민재를 날짜별로 배치
  const ongoingMembers = ['m1', 'm2', 'm3', 'm4'];
  var seq = 0;
  for (
    var d = ongoingStart;
    !d.isAfter(ongoingEnd);
    d = d.add(const Duration(days: 1))
  ) {
    final count = d.weekday == DateTime.saturday ? 2 : 4;
    for (var i = 0; i < count; i++) {
      assignments.add(
        TeamAssignment(
          id: 'ta-${seq++}',
          jobId: 'team-contract-1',
          siteName: '봉담 다가구주택 목공',
          date: d,
          memberId: ongoingMembers[i],
          siteColorIndex: 18,
        ),
      );
    }
  }
  // 끝난 팀 계약 — 이현우·최민재만
  for (
    var d = endedStart;
    !d.isAfter(endedEnd);
    d = d.add(const Duration(days: 1))
  ) {
    for (final memberId in const ['m3', 'm4']) {
      assignments.add(
        TeamAssignment(
          id: 'ta-${seq++}',
          jobId: 'team-contract-2',
          siteName: '동탄 빌라 목공',
          date: d,
          memberId: memberId,
          siteColorIndex: 15,
        ),
      );
    }
  }

  return TeamCalendarState(
    contracts: contracts,
    assignments: assignments,
    replacements: const <TeamReplacement>[],
  );
}

final teamCalendarProvider =
    StateNotifierProvider<TeamCalendarNotifier, TeamCalendarState>((ref) {
      return TeamCalendarNotifier(
        notifications: ref.read(notificationCenterProvider.notifier),
      );
    });

class TeamCalendarNotifier extends StateNotifier<TeamCalendarState> {
  TeamCalendarNotifier({
    this.notifications,
    TeamCalendarState? initial,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(
         initial ?? initialTeamCalendar(clock?.call() ?? DateTime.now()),
       );

  final NotificationCenter? notifications;
  final DateTime Function() _clock;
  int _seq = 0;

  /// 팀원 배치 확정 — 팔레트(팀원 색)로 달력에 칠한 날들을 한 번에 넣습니다.
  ///
  /// 스펙 3.3: 확정 시 팀원에게 **알림만 가고 수락/거절은 없습니다.**
  /// 팀장↔팀원 계약(TEAM_MEMBER)이 자동 생성되고 달력·팀 정산에 반영됩니다.
  /// **스펙 1.3: 팀원 배치 = 비공개 계약** — 개인·팀 계약과 같은 [ContractMock]으로
  /// 만들어 일정·품수·정산·확인 로직을 그대로 공유합니다(외부 표시만 다릅니다).
  /// 돌려주는 값: 만들어진 배정 줄 수
  int placeTeam({
    required TeamJob job,
    required Map<String, Set<DateTime>> memberDays,
    Map<String, TeamMember> memberProfiles = const <String, TeamMember>{},
  }) {
    final cleaned = <String, Set<DateTime>>{};
    for (final entry in memberDays.entries) {
      final days = entry.value.map(_dateOnly).toSet();
      if (days.isNotEmpty) cleaned[entry.key] = days;
    }
    if (cleaned.isEmpty) return 0;

    final now = _clock();
    final newContracts = [
      for (final c in state.contracts)
        if (c.id != job.id) c,
    ];
    final existing = state.contracts.where((c) => c.id == job.id);
    final contract = existing.isNotEmpty
        ? existing.first.copyWith(placementConfirmed: true)
        : TeamContract(
            id: job.id,
            siteName: job.siteName,
            trade: job.trade,
            employerName: job.employerName,
            startDate: _dateOnly(job.startDate),
            endDate: _dateOnly(job.endDate),
            headcount: job.headcount,
            dailyWage: job.dailyWage,
            siteColorIndex: job.siteColorIndex,
            placementConfirmed: true,
            leaderName: Mocks.myProfile.nickname,
            gradeHeadcounts: {
              for (final grade in const ['기공', '준공', '초공'])
                grade: cleaned.keys
                    .where((id) => (memberProfiles[id]?.techTier.trim() ?? '') == grade)
                    .length,
            },
          );
    newContracts.add(contract);

    final kept = state.assignments.where((a) => a.jobId != job.id).toList();
    final added = <TeamAssignment>[];
    var total = 0;
    for (final entry in cleaned.entries) {
      final sortedDays = entry.value.toList()..sort();
      for (final day in sortedDays) {
        added.add(
          TeamAssignment(
            id: 'ta-${now.microsecondsSinceEpoch}-${_seq++}',
            jobId: job.id,
            siteName: job.siteName,
            date: day,
            memberId: entry.key,
            siteColorIndex: job.siteColorIndex,
          ),
        );
        total++;
      }
    }

    state = state.copyWith(
      contracts: newContracts,
      assignments: [...kept, ...added],
      memberContracts: [
        ...state.memberContracts.where((c) => c.jobId != job.id),
        ..._memberContractsFor(
          job: job,
          memberDays: cleaned,
          memberProfiles: memberProfiles,
          now: now,
        ),
      ],
    );

    notifications?.emit(
      kind: AlertKind.system,
      title: '팀원 ${cleaned.length}명에게 배치 알림을 보냈습니다',
      body: '${job.siteName} · 확정과 동시에 팀원 달력·정산에 반영됩니다',
      targetRoute: 'team',
      actionLabel: '팀 보기',
    );
    return total;
  }

  /// 팀원별 비공개 계약(contract_type = TEAM_MEMBER) 만들기 — 스펙 1.3.
  ///
  /// 팀장↔팀원 계약이라 금액은 **팀 내부 일당**으로 잡고, 업체에는 보이지 않습니다.
  List<ContractMock> _memberContractsFor({
    required TeamJob job,
    required Map<String, Set<DateTime>> memberDays,
    required Map<String, TeamMember> memberProfiles,
    required DateTime now,
  }) {
    final rows = <ContractMock>[];
    for (final entry in memberDays.entries) {
      final days = entry.value.toList()..sort();
      if (days.isEmpty) continue;
      final profile = memberProfiles[entry.key];
      rows.add(
        ContractMock(
          id: 'tm-${job.id}-${entry.key}',
          jobId: job.id,
          siteId: '',
          workerName: profile?.name ?? entry.key,
          workerPhone: '',
          trade: job.trade,
          techTier: profile?.techTier ?? '',
          startDate: days.first,
          endDate: days.last,
          dailyWage: profile?.dailyWage ?? job.dailyWage,
          employerName: job.employerName,
          teamLeaderName: Mocks.myProfile.nickname,
          payMethod: '',
          contractType: ContractType.teamMember,
          workDays: {for (final day in days) day: 1.0},
        ),
      );
    }
    return rows;
  }

  /// 그날 그 현장의 등급 구성 — '기공 2 · 준공 1 · 초공 0'.
  ///
  /// 팀원 펑크 교체가 업체 통보 대상인지 가르는 기준입니다 (스펙 3.3).
  String compositionOn(
    DateTime day,
    String jobId,
    Map<String, TeamMember> profiles,
  ) {
    final tiers = <String, int>{'기공': 0, '준공': 0, '초공': 0};
    for (final a in state.assignmentsOn(day)) {
      if (a.jobId != jobId) continue;
      final tier = a.isMercenary
          ? '용병'
          : (profiles[a.memberId]?.techTier.trim().isNotEmpty == true
                ? profiles[a.memberId]!.techTier.trim()
                : '기공');
      tiers[tier] = (tiers[tier] ?? 0) + 1;
    }
    return tiers.entries
        .where((e) => e.value > 0)
        .map((e) => '${e.key} ${e.value}')
        .join(' · ');
  }

  /// 팀원 펑크 교체 — 그날 그 팀원만 빼고 다른 팀원 또는 **용병(일반 구인)**으로.
  ///
  /// 스펙 3.3(2026-12-18 개정): **인원수·등급 구성이 같으면 업체 무통보**(팀장 장부에만
  /// 기록), 인원수·등급 구성이 바뀌면 **자동 통보**합니다.
  /// 교체 사실은 기록으로 남습니다.
  TeamReplacement? replaceAssignment(
    String assignmentId, {
    String? withMemberId,
    String? mercenaryName,
    required String fromMemberName,
    required String toLabel,
    String fromTier = '',
    String toTier = '',
    String compositionBefore = '',
    String compositionAfter = '',
  }) {
    final index = state.assignments.indexWhere((a) => a.id == assignmentId);
    if (index < 0) return null;
    final target = state.assignments[index];
    if (withMemberId == null && (mercenaryName == null || mercenaryName.trim().isEmpty)) {
      return null;
    }
    final isMercenary = withMemberId == null;
    final updated = target.copyWith(
      memberId: withMemberId ?? '',
      isMercenary: isMercenary,
      mercenaryName: isMercenary ? mercenaryName!.trim() : '',
    );
    final next = [...state.assignments];
    next[index] = updated;
    final now = _clock();
    // 등급 구성이 그대로면 업체에 알리지 않습니다 (명단 교체는 팀장 장부만).
    final sameComposition =
        fromTier.trim().isNotEmpty && fromTier.trim() == toTier.trim();
    final record = TeamReplacement(
      id: 'rep-${now.microsecondsSinceEpoch}-${_seq++}',
      at: now,
      siteName: target.siteName,
      date: target.date,
      fromMemberName: fromMemberName,
      toLabel: toLabel,
      isMercenary: isMercenary,
      notifiedEmployer: !sameComposition,
      compositionBefore: compositionBefore,
      compositionAfter: compositionAfter,
    );
    state = state.copyWith(
      assignments: next,
      replacements: [record, ...state.replacements],
    );

    if (sameComposition) return record;

    notifications?.emit(
      kind: AlertKind.system,
      title: '팀원 교체 — 업체에 알렸습니다',
      body: '${target.siteName} ${target.date.month}/${target.date.day} · '
          '$fromMemberName → $toLabel · '
          '등급 구성 ${compositionBefore.isEmpty ? '변경' : compositionBefore}'
          '${compositionAfter.isEmpty ? '' : ' → $compositionAfter'}',
      targetRoute: 'team',
      actionLabel: '팀 보기',
    );
    return record;
  }

  /// 그날 이미 배정된 팀원 id
  Set<String> assignedMemberIdsOn(DateTime day) => state
      .assignmentsOn(day)
      .map((a) => a.memberId)
      .where((id) => id.isNotEmpty)
      .toSet();

  /// **토글 배치 저장** — 임시 저장([confirm] = false) 또는 확정 알림([confirm] = true).
  ///
  /// 스펙 3.3 (2026-12-18 개정, v1.10.0):
  /// - 팀원을 한 번 누르면 투입, 다시 누르면 제거 — 슬롯 등급에 끼워 맞추지 않습니다.
  /// - 임시 저장은 알림 없이 저장하고, 확정 알림을 눌러야 관련 팀원에게 알림이 갑니다
  ///   (수락·거절 없음). 확정 알림으로 바뀌는 순간 팀원 달력·팀 정산에 깔립니다.
  /// - 확정 후 변경 알림은 관련 팀원에게만 보내고, 내일 투입 취소 변경은 즉시 보냅니다.
  /// - 용병도 일반 계약과 같은 로직으로 [ContractMock]을 만듭니다(구분 표시만).
  DispatchSaveResult? stageTeamDispatch({
    required TeamContract contract,
    required Map<String, Set<DateTime>> memberDays,
    List<MercenaryPlan> mercenaries = const [],
    Map<String, TeamMember> memberProfiles = const {},
    required bool confirm,
  }) {
    final now = _clock();
    final tomorrow = _dateOnly(now).add(const Duration(days: 1));

    final cleaned = <String, Set<DateTime>>{};
    for (final entry in memberDays.entries) {
      final days = entry.value.map(_dateOnly).toSet();
      if (days.isNotEmpty) cleaned[entry.key] = days;
    }
    final cleanedMercs = <MercenaryPlan>[
      for (final m in mercenaries)
        if (m.days.isNotEmpty)
          MercenaryPlan(name: m.name, days: m.days.map(_dateOnly).toSet()),
    ];
    if (cleaned.isEmpty && cleanedMercs.isEmpty) return null;

    // 이전 확정 배치 — 바뀐 팀원(알림 대상)을 가리기 위해
    final prev = state.assignments
        .where((a) => a.jobId == contract.id && !a.isDraft)
        .toList();
    final prevDays = <String, Set<DateTime>>{};
    for (final a in prev) {
      if (a.memberId.isEmpty) continue;
      prevDays.putIfAbsent(a.memberId, () => <DateTime>{}).add(a.day);
    }

    final kept = state.assignments.where((a) => a.jobId != contract.id).toList();
    final added = <TeamAssignment>[];
    var total = 0;
    for (final entry in cleaned.entries) {
      final sortedDays = entry.value.toList()..sort();
      for (final day in sortedDays) {
        added.add(
          TeamAssignment(
            id: 'ta-${now.microsecondsSinceEpoch}-${_seq++}',
            jobId: contract.id,
            siteName: contract.siteName,
            date: day,
            memberId: entry.key,
            siteColorIndex: contract.siteColorIndex,
            isDraft: !confirm,
          ),
        );
        total++;
      }
    }
    for (final merc in cleanedMercs) {
      final sortedDays = merc.days.toList()..sort();
      for (final day in sortedDays) {
        added.add(
          TeamAssignment(
            id: 'ta-${now.microsecondsSinceEpoch}-${_seq++}',
            jobId: contract.id,
            siteName: contract.siteName,
            date: day,
            memberId: '',
            siteColorIndex: contract.siteColorIndex,
            isMercenary: true,
            mercenaryName: merc.name,
            isDraft: !confirm,
          ),
        );
        total++;
      }
    }
    if (total == 0) return null;

    final existing = state.contracts
        .where((c) => c.id == contract.id)
        .firstOrNull;
    final updatedContract = (existing ?? contract).copyWith(
      placementConfirmed:
          confirm || (existing?.placementConfirmed ?? contract.placementConfirmed),
    );
    final newContracts = [
      for (final c in state.contracts)
        if (c.id != contract.id) c,
      updatedContract,
    ];

    // 바뀐 팀원 — 이전 확정 배치와 비교
    final changed = <String>{};
    for (final id in {...prevDays.keys, ...cleaned.keys}) {
      final before = prevDays[id] ?? const <DateTime>{};
      final after = cleaned[id] ?? const <DateTime>{};
      if (before.length != after.length || !before.containsAll(after)) {
        changed.add(id);
      }
    }
    final removedTomorrow = prevDays.entries.any(
      (e) =>
          e.value.contains(tomorrow) &&
          !(cleaned[e.key]?.contains(tomorrow) ?? false),
    );

    state = state.copyWith(
      contracts: newContracts,
      assignments: [...kept, ...added],
      memberContracts: [
        ...state.memberContracts.where((c) => c.jobId != contract.id),
        ..._memberContractsForDispatch(
          contract: updatedContract,
          memberDays: cleaned,
          mercenaries: cleanedMercs,
          memberProfiles: memberProfiles,
          now: now,
          confirmed: confirm,
        ),
      ],
    );

    if (confirm) {
      final names = [
        for (final id in changed) memberProfiles[id]?.name ?? id,
      ];
      notifications?.emit(
        kind: AlertKind.system,
        title: changed.isEmpty
            ? '팀원 ${cleaned.length}명에게 배치 알림을 보냈습니다'
            : '배치 변경 알림 — 관련 팀원 ${changed.length}명에게 보냈습니다',
        body: changed.isEmpty
            ? '${contract.siteName} · 확정과 동시에 팀원 달력·팀 정산에 반영됩니다'
            : '${contract.siteName} · 변경 ${names.join('·')}'
                  ' (같은 날 1시간 단위로 묶어 보냄)',
        targetRoute: 'team',
        actionLabel: '팀 보기',
      );
      if (removedTomorrow) {
        notifications?.emit(
          kind: AlertKind.system,
          title: '내일 투입 취소 변경 — 즉시 알림',
          body:
              '${contract.siteName} · 내일(${tomorrow.month}/${tomorrow.day}) '
              '투입 취소 변경을 관련 팀원에게 바로 보냈습니다',
          targetRoute: 'team',
          actionLabel: '팀 보기',
        );
      }
    }

    return DispatchSaveResult(
      lines: total,
      confirmed: confirm,
      changedMemberIds: changed,
      removedTomorrow: removedTomorrow,
      memberCount: cleaned.length,
    );
  }

  /// 토글 배치의 팀원별 비공개 계약(TEAM_MEMBER) — 임시 저장이면 `isTempSaved=true`,
  /// 확정 알림이면 `notifiedAt`을 남깁니다. 용병도 같은 로직에 구분 표시만.
  List<ContractMock> _memberContractsForDispatch({
    required TeamContract contract,
    required Map<String, Set<DateTime>> memberDays,
    required List<MercenaryPlan> mercenaries,
    required Map<String, TeamMember> memberProfiles,
    required DateTime now,
    required bool confirmed,
  }) {
    final rows = <ContractMock>[];
    for (final entry in memberDays.entries) {
      final days = entry.value.toList()..sort();
      if (days.isEmpty) continue;
      final profile = memberProfiles[entry.key];
      rows.add(
        ContractMock(
          id: 'tm-${contract.id}-${entry.key}',
          jobId: contract.id,
          siteId: contract.siteId,
          workerName: profile?.name ?? entry.key,
          workerPhone: '',
          trade: contract.trade,
          techTier: profile?.techTier ?? '',
          startDate: days.first,
          endDate: days.last,
          dailyWage: profile?.dailyWage ?? contract.dailyWage,
          employerName: contract.employerName,
          teamLeaderName: Mocks.myProfile.nickname,
          payMethod: '',
          contractType: ContractType.teamMember,
          workDays: {for (final day in days) day: 1.0},
          isTempSaved: !confirmed,
          notifiedAt: confirmed ? now : null,
        ),
      );
    }
    for (var i = 0; i < mercenaries.length; i++) {
      final merc = mercenaries[i];
      final days = merc.days.toList()..sort();
      if (days.isEmpty) continue;
      rows.add(
        ContractMock(
          id: 'tm-${contract.id}-merc-$i',
          jobId: contract.id,
          siteId: contract.siteId,
          workerName: merc.name,
          workerPhone: '',
          trade: contract.trade,
          techTier: '',
          startDate: days.first,
          endDate: days.last,
          dailyWage: contract.dailyWage,
          employerName: contract.employerName,
          teamLeaderName: Mocks.myProfile.nickname,
          payMethod: '',
          contractType: ContractType.teamMember,
          workDays: {for (final day in days) day: 1.0},
          isTempSaved: !confirmed,
          notifiedAt: confirmed ? now : null,
          isMercenary: true,
        ),
      );
    }
    return rows;
  }
}

/// 용병 투입 한 줄 — 이름과 날짜들 (토글 배치)
class MercenaryPlan {
  const MercenaryPlan({required this.name, required this.days});

  final String name;
  final Set<DateTime> days;
}

/// 토글 배치 저장 결과 — 임시 저장 / 확정 알림이 무엇을 바꿨나
class DispatchSaveResult {
  const DispatchSaveResult({
    required this.lines,
    required this.confirmed,
    required this.changedMemberIds,
    required this.removedTomorrow,
    required this.memberCount,
  });

  final int lines;
  final bool confirmed;
  final Set<String> changedMemberIds;
  final bool removedTomorrow;
  final int memberCount;
}

// ─────────────────────────────────────────────────────────────────────
// 3. 팀 공고 — 팀장 단독 지원 → 체결 후 달력 배치
// ─────────────────────────────────────────────────────────────────────

List<TeamJob> initialTeamJobs(DateTime now) {
  final today = _dateOnly(now);
  return [
    TeamJob(
      id: 'team-job-1',
      siteName: '광교 신축 빌라 목공',
      trade: '목공',
      region: '수원 영통',
      employerName: '하늘인테리어',
      startDate: today.add(const Duration(days: 3)),
      endDate: today.add(const Duration(days: 8)),
      headcount: 4,
      dailyWage: 270000,
      stage: TeamJobStage.open,
      siteColorIndex: 8,
    ),
    TeamJob(
      id: 'team-job-2',
      siteName: '영통 상가 목공',
      trade: '목공',
      region: '수원 영통',
      employerName: '영통종합인테리어',
      startDate: today.subtract(const Duration(days: 2)),
      endDate: today.add(const Duration(days: 4)),
      headcount: 3,
      dailyWage: 280000,
      stage: TeamJobStage.hired,
      siteColorIndex: 16,
    ),
  ];
}

final teamJobsProvider =
    StateNotifierProvider<TeamJobsNotifier, List<TeamJob>>((ref) {
      return TeamJobsNotifier(
        notifications: ref.read(notificationCenterProvider.notifier),
      );
    });

class TeamJobsNotifier extends StateNotifier<List<TeamJob>> {
  TeamJobsNotifier({
    this.notifications,
    List<TeamJob>? initial,
    DateTime Function()? clock,
  }) : super(initial ?? initialTeamJobs(clock?.call() ?? DateTime.now()));

  final NotificationCenter? notifications;

  TeamJob? byId(String id) {
    for (final job in state) {
      if (job.id == id) return job;
    }
    return null;
  }

  /// 팀 공고 지원 — **팀장 단독** (스펙 3.3). 지원 시점에는 등록 팀원 수를
  /// 업체에 보여 주지 않습니다.
  bool apply(String jobId) {
    final index = state.indexWhere((j) => j.id == jobId);
    if (index < 0 || state[index].stage != TeamJobStage.open) return false;
    final job = state[index];
    state = [
      for (final j in state)
        j.id == jobId ? j.copyWith(stage: TeamJobStage.applied) : j,
    ];
    notifications?.emit(
      kind: AlertKind.offerSent,
      title: '팀 공고에 지원했습니다',
      body: '${job.siteName} · ${job.employerName} · '
          '팀원 수는 업체에 보이지 않습니다',
      targetRoute: 'team',
      actionLabel: '팀 보기',
    );
    return true;
  }

  /// 달력 배치 완료 표시
  void markPlaced(String jobId) {
    state = [
      for (final j in state)
        j.id == jobId && j.stage == TeamJobStage.hired
            ? j.copyWith(stage: TeamJobStage.placed)
            : j,
    ];
  }
}

// ─────────────────────────────────────────────────────────────────────
// 4. 팀장 대시보드 — 스탬프 발자취 타임라인
// ─────────────────────────────────────────────────────────────────────

List<TeamActivity> initialTeamActivities(DateTime now) => [
  TeamActivity(
    id: 'act-1',
    at: now.subtract(const Duration(hours: 3)),
    summary: '봉담 단독주택 목공 · 팀원 4명 배치 확정',
    kind: TeamActivityKind.placement,
  ),
  TeamActivity(
    id: 'act-2',
    at: now.subtract(const Duration(days: 1)),
    summary: '박정수 · 내부 일당 250,000원 확정',
    memberId: 'm2',
    kind: TeamActivityKind.wage,
  ),
  TeamActivity(
    id: 'act-3',
    at: now.subtract(const Duration(days: 2)),
    summary: '최민재 팀 합류',
    memberId: 'm4',
    kind: TeamActivityKind.join,
  ),
  TeamActivity(
    id: 'act-4',
    at: now.subtract(const Duration(days: 3)),
    summary: '이현우 · 달력 색상 변경',
    memberId: 'm3',
    kind: TeamActivityKind.color,
  ),
];

final teamActivityProvider =
    StateNotifierProvider<TeamActivityNotifier, List<TeamActivity>>((ref) {
      return TeamActivityNotifier();
    });

class TeamActivityNotifier extends StateNotifier<List<TeamActivity>> {
  TeamActivityNotifier({
    List<TeamActivity>? initial,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(initial ?? initialTeamActivities(clock?.call() ?? DateTime.now()));

  final DateTime Function() _clock;
  int _seq = 0;

  TeamActivity log(
    String summary, {
    String memberId = '',
    TeamActivityKind kind = TeamActivityKind.note,
  }) {
    final now = _clock();
    final item = TeamActivity(
      id: 'act-${now.microsecondsSinceEpoch}-${_seq++}',
      at: now,
      summary: summary,
      memberId: memberId,
      kind: kind,
    );
    state = [item, ...state];
    return item;
  }
}
