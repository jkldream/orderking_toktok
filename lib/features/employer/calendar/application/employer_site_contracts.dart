import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';

/// 등급 열 순서 — 화면·셈이 같이 쓰는 한 곳 (스펙 2.1.3 · 3.3)
const List<String> kTeamGrades = ['기공', '준공', '초공'];

String _gradeOf(TeamMember? member) {
  final tier = member?.techTier.trim() ?? '';
  return tier.isEmpty ? '기공' : tier;
}

/// 팀원 배치를 **업체 화면용 비공개 계약**으로 바꿉니다 (스펙 1.3 `TEAM_MEMBER`).
///
/// 업체는 이름을 보지 않고, 등급·품수·일당으로만 셈합니다. 그래서
/// [ContractMock.workerName]을 비워 두고, 일당은 팀 계약의 **1인당 일당**을 씁니다
/// (팀원이 받는 내부 일당은 업체 비공개 — 스펙 3.3).
List<ContractMock> teamMemberPlacementContracts({
  required TeamContract teamContract,
  required TeamCalendarState calendar,
  required List<TeamMember> members,
}) {
  final memberById = {for (final m in members) m.id: m};
  final byMember = <String, List<DateTime>>{};
  for (final assignment in calendar.assignments) {
    if (assignment.jobId != teamContract.id) continue;
    if (assignment.memberId.isEmpty) continue;
    (byMember[assignment.memberId] ??= <DateTime>[]).add(assignment.day);
  }

  final rows = <ContractMock>[];
  for (final entry in byMember.entries) {
    final days = entry.value.toList()..sort();
    if (days.isEmpty) continue;
    rows.add(
      ContractMock(
        id: 'tm-${teamContract.id}-${entry.key}',
        jobId: teamContract.id,
        siteId: teamContract.siteId,
        /// 업체에 이름을 보이지 않습니다 — 등급만 셈에 씁니다.
        workerName: '',
        workerPhone: '',
        trade: teamContract.trade,
        techTier: _gradeOf(memberById[entry.key]),
        startDate: days.first,
        endDate: days.last,
        dailyWage: teamContract.dailyWage,
        employerName: teamContract.employerName,
        teamLeaderName: teamContract.leaderName,
        contractType: ContractType.teamMember,
        // 배정된 날만 나옵니다 — 배정이 없는 날은 0품(불참)으로 셈해야
        // 투입 체킹 표·예상 정산액이 팀 배치와 어긋나지 않습니다.
        poom: 0,
        workDays: {for (final day in days) day: 1.0},
      ),
    );
  }
  return rows;
}

/// 업체 화면이 보는 한 현장의 계약 — **개인 계약 + 팀원 배치(비공개 계약)**.
///
/// 개인 계약은 `contractsProvider`에서, 팀원 배치는 팀 달력(`teamCalendarProvider`)에서
/// 옵니다. 인력배치·현장 카드·오늘 투입이 모두 이 한 묶음을 써서 숫자가 어긋나지 않습니다.
final employerSiteContractsProvider =
    Provider.family<List<ContractMock>, String>((ref, siteId) {
      final base = ref
          .watch(contractsProvider)
          .where((c) => c.siteId == siteId)
          .toList();
      final calendar = ref.watch(teamCalendarProvider);
      final members = ref.watch(teamSettlementProvider);
      final rows = <ContractMock>[...base];
      for (final team in calendar.contracts) {
        if (team.siteId != siteId) continue;
        if (!team.placementConfirmed) continue;
        rows.addAll(
          teamMemberPlacementContracts(
            teamContract: team,
            calendar: calendar,
            members: members,
          ),
        );
      }
      return List<ContractMock>.unmodifiable(rows);
    });

/// 업체 화면에 보이는 **팀 계약 한 벌** — 팀장 이름·등급별 인원수·배치 상태·품수·금액.
///
/// 업체가 아는 것은 '누가 왔는지'가 아니라 '약속한 등급으로 몇 명이 왔는지'입니다
/// (스펙 3.3). 팀원 이름·연락처·받는 일당은 여기에 담지 않습니다.
@immutable
class EmployerTeamExposure {
  const EmployerTeamExposure({
    required this.team,
    required this.gradeCounts,
    required this.poom,
    required this.amount,
    required this.placed,
  });

  final TeamContract team;

  /// 등급 → 인원수 (배치가 끝났으면 실제 인원, 아직이면 약속한 인원)
  final Map<String, int> gradeCounts;

  /// 팀 전체 누적 품수 (팀원 배치 합계)
  final double poom;

  /// 팀 전체 예상 정산액 (1인당 일당 × 품수 합계)
  final int amount;

  /// 팀원 배치가 확정됐는가
  final bool placed;

  int get headcount => gradeCounts.values.fold<int>(0, (sum, v) => sum + v);

  /// '기공 2 · 준공 1 · 초공 1' — 화면 칩 줄
  String get gradeLine => [
    for (final grade in kTeamGrades)
      if ((gradeCounts[grade] ?? 0) > 0) '$grade ${gradeCounts[grade]}',
  ].join(' · ');

  /// 팀장 닉네임 (비어 있으면 '팀장')
  String get leaderLabel => team.leaderName.isEmpty ? '팀장' : team.leaderName;

  /// 그 공종의 팀 계약 한 벌 — 배치·품수 장부까지 반영한 값.
  static EmployerTeamExposure of({
    required TeamContract team,
    required TeamCalendarState calendar,
    required List<TeamMember> members,
    required PoomLedgerNotifier poomLedger,
  }) {
    final placements = teamMemberPlacementContracts(
      teamContract: team,
      calendar: calendar,
      members: members,
    );
    final counts = <String, int>{for (final grade in kTeamGrades) grade: 0};
    if (team.placementConfirmed) {
      for (final row in placements) {
        counts[row.techTier] = (counts[row.techTier] ?? 0) + 1;
      }
      // 배치가 끝났는데 그날 배정이 하나도 없으면 약속한 인원을 그대로 보여 줍니다.
      if (placements.isEmpty) {
        team.gradeHeadcounts.forEach((grade, value) => counts[grade] = value);
      }
    } else {
      team.gradeHeadcounts.forEach((grade, value) => counts[grade] = value);
    }

    var totalPoom = 0.0;
    for (final row in placements) {
      for (final day in row.days) {
        totalPoom += poomLedger.poomFor(row, day);
      }
    }

    return EmployerTeamExposure(
      team: team,
      gradeCounts: counts,
      poom: totalPoom,
      amount: (totalPoom * team.dailyWage).round(),
      placed: team.placementConfirmed,
    );
  }
}

/// 한 현장의 팀 계약(들) — 공종별로 찾을 때 씁니다.
final employerTeamExposuresProvider =
    Provider.family<List<EmployerTeamExposure>, String>((ref, siteId) {
      final calendar = ref.watch(teamCalendarProvider);
      final members = ref.watch(teamSettlementProvider);
      final poom = ref.watch(poomLedgerProvider.notifier);
      return List<EmployerTeamExposure>.unmodifiable([
        for (final team in calendar.contracts)
          if (team.siteId == siteId)
            EmployerTeamExposure.of(
              team: team,
              calendar: calendar,
              members: members,
              poomLedger: poom,
            ),
      ]);
    });

/// 팀원 배치 계약을 업체 체결 리스트에서 **감추는** 판정 (이름이 없으니 줄로 그리지 않음).
bool isHiddenTeamMemberContract(ContractMock contract) =>
    contract.contractType == ContractType.teamMember;
