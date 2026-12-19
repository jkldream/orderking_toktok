import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/core/utils/self_identity.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// **팀원 배치 — 토글 배치** (스펙 3.3, 2026-12-18 개정, v1.10.0).
///
/// - 현장명을 누르면 이 화면으로 와서 **공사 기간 날짜 막대**가 펼쳐집니다.
/// - 팀원을 한 번 누르면 투입, 다시 누르면 제거 — 슬롯 등급에 끼워 맞추지 않습니다.
/// - 등급 구성 숫자는 자동 집계해 계약 구성과 비교해 보여 줍니다.
/// - 겹치는 일정·계약 구성과 다른 배치는 하단에 **인지시켜 주기만 하고 막지 않습니다**.
/// - 버튼은 `임시 저장`(알림 없음)과 `확정 알림`(관련 팀원에게 알림, 수락·거절 없음).
/// - 오른쪽 `구인 게시판에서 구인하기` — 현장 정보를 물고 가 구인 공고를 바로 올립니다.
class TeamDispatchPage extends ConsumerStatefulWidget {
  const TeamDispatchPage({super.key, required this.contractId});

  final String contractId;

  static String _md(DateTime d) => '${d.month}/${d.day}';

  @override
  ConsumerState<TeamDispatchPage> createState() => _TeamDispatchPageState();
}

class _TeamDispatchPageState extends ConsumerState<TeamDispatchPage> {
  late DateTime _selectedDay;
  final Map<String, Set<DateTime>> _days = <String, Set<DateTime>>{};
  final List<Set<DateTime>> _mercenaryDays = <Set<DateTime>>[];
  bool _loaded = false;
  bool _dirty = false;

  static DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// 계약 기간의 모든 날 (날짜 순)
  List<DateTime> _periodDays(TeamContract c) {
    final start = _dayOnly(c.startDate);
    final end = _dayOnly(c.endDate);
    final out = <DateTime>[];
    for (var d = start; !d.isAfter(end); d = d.add(const Duration(days: 1))) {
      out.add(d);
    }
    return out;
  }

  void _loadFrom(TeamContract contract) {
    if (_loaded) return;
    _loaded = true;
    final calendar = ref.read(teamCalendarProvider);
    final existing = calendar.assignments
        .where((a) => a.jobId == contract.id)
        .toList();
    for (final a in existing) {
      final d = _dayOnly(a.date);
      if (a.isMercenary) {
        // 같은 이름의 용병은 한 사람으로 묶습니다
        final index = int.tryParse(
          RegExp(r'\d+').firstMatch(a.mercenaryName)?.group(0) ?? '',
        );
        final slot = (index == null || index < 1) ? 1 : index - 1;
        while (_mercenaryDays.length <= slot) {
          _mercenaryDays.add(<DateTime>{});
        }
        _mercenaryDays[slot].add(d);
      } else if (a.memberId.isNotEmpty) {
        _days.putIfAbsent(a.memberId, () => <DateTime>{}).add(d);
      }
    }
    final today = _dayOnly(DateTime.now());
    final start = _dayOnly(contract.startDate);
    final end = _dayOnly(contract.endDate);
    _selectedDay = (today.isBefore(start) || today.isAfter(end))
        ? start
        : today;
  }

  int _mercenaryCountOn(DateTime day) {
    var count = 0;
    for (final set in _mercenaryDays) {
      if (set.contains(day)) count++;
    }
    return count;
  }

  int _assignedCountOn(DateTime day) {
    var count = _mercenaryCountOn(day);
    for (final entry in _days.entries) {
      if (entry.value.contains(day)) count++;
    }
    return count;
  }

  void _toggleMember(String memberId) {
    setState(() {
      final set = _days.putIfAbsent(memberId, () => <DateTime>{});
      if (!set.remove(_selectedDay)) set.add(_selectedDay);
      _dirty = true;
    });
  }

  void _addMercenary() {
    setState(() {
      // 그날 비어 있는 첫 용병 자리를 채웁니다
      var slot = 0;
      while (slot < _mercenaryDays.length &&
          _mercenaryDays[slot].contains(_selectedDay)) {
        slot++;
      }
      if (slot == _mercenaryDays.length) {
        _mercenaryDays.add(<DateTime>{});
      }
      _mercenaryDays[slot].add(_selectedDay);
      _dirty = true;
    });
  }

  void _removeMercenary(int slot) {
    setState(() {
      if (slot < _mercenaryDays.length) {
        _mercenaryDays[slot].remove(_selectedDay);
      }
      _dirty = true;
    });
  }

  List<MercenaryPlan> _mercenaryPlans() {
    final plans = <MercenaryPlan>[];
    for (var i = 0; i < _mercenaryDays.length; i++) {
      if (_mercenaryDays[i].isEmpty) continue;
      plans.add(
        MercenaryPlan(name: '용병 ${i + 1}', days: {..._mercenaryDays[i]}),
      );
    }
    return plans;
  }

  /// 그날의 배치 등급 구성 — `{'기공': 2, '준공': 1, '용병': 1}`
  Map<String, int> _mixOn(DateTime day, Map<String, TeamMember> memberById) {
    final mix = <String, int>{'기공': 0, '준공': 0, '초공': 0};
    for (final entry in _days.entries) {
      if (!entry.value.contains(day)) continue;
      final tier = memberById[entry.key]?.techTier.trim() ?? '';
      final key = tier.isEmpty ? '기공' : tier;
      mix[key] = (mix[key] ?? 0) + 1;
    }
    final merc = _mercenaryCountOn(day);
    if (merc > 0) mix['용병'] = merc;
    return mix;
  }

  String _mixLabel(Map<String, int> mix) {
    final parts = <String>[];
    for (final g in const ['기공', '준공', '초공']) {
      final v = mix[g] ?? 0;
      if (v > 0) parts.add('$g $v');
    }
    if ((mix['용병'] ?? 0) > 0) parts.add('용병 ${mix['용병']}');
    return parts.isEmpty ? '없음' : parts.join(' · ');
  }

  bool _mixDiffers(Map<String, int> a, Map<String, int> b) {
    for (final g in const ['기공', '준공', '초공']) {
      if ((a[g] ?? 0) != (b[g] ?? 0)) return true;
    }
    return (a['용병'] ?? 0) > 0;
  }

  /// 그 팀원이 그날 **다른 현장**에 배치돼 있는가 — 겹침(인지용, 막지 않음)
  List<String> _overlapsFor(String memberId, DateTime day, String siteName) {
    final calendar = ref.read(teamCalendarProvider);
    return calendar.confirmedAssignments
        .where(
          (a) =>
              a.jobId != widget.contractId &&
              a.memberId == memberId &&
              a.day == day,
        )
        .map((a) => a.siteName)
        .toSet()
        .toList();
  }

  void _save(TeamContract contract, {required bool confirm}) {
    final members = ref
        .read(teamSettlementProvider)
        .where((m) => m.membership.isMember && !isMySelfName(m.name));
    final profiles = {for (final m in members) m.id: m};
    final result = ref
        .read(teamCalendarProvider.notifier)
        .stageTeamDispatch(
          contract: contract,
          memberDays: _days,
          mercenaries: _mercenaryPlans(),
          memberProfiles: profiles,
          confirm: confirm,
        );
    if (result == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('배치할 팀원을 먼저 골라 주세요.')));
      return;
    }
    if (confirm) {
      ref.read(teamJobsProvider.notifier).markPlaced(contract.id);
      final changedNames = result.changedMemberIds
          .map((id) => profiles[id]?.name ?? id)
          .join('·');
      ref
          .read(teamActivityProvider.notifier)
          .log(
            '${contract.siteName} · 팀원 ${result.memberCount}명 배치 확정'
            '${changedNames.isEmpty ? '' : ' (변경 $changedNames)'}',
            kind: TeamActivityKind.placement,
          );
    }
    setState(() {
      _dirty = false;
    });
    Navigator.of(context).pop(result);
  }

  /// 오른쪽 `구인 게시판에서 구인하기` — 현장 정보를 물고 구인공고 등록 화면으로.
  void _openJobRegistration(TeamContract contract) {
    final mix = contract.gradeHeadcounts;
    int of(String grade) => mix[grade] ?? 0;
    // 현장에 저장된 주소가 있으면 함께 넘겨 공고 작성 화면에서 주소를 다시 고르지
    // 않게 합니다 (2026-12-19 조민2 검수 2 — 현장 주소 자동 전달).
    final siteAddress = ref
        .read(employerSitesProvider)
        .siteById(contract.siteId)
        ?.address
        .trim();
    final addressOption = siteAddress == null || siteAddress.isEmpty
        ? null
        : Mocks.addressOptionForAddress(siteAddress);
    ref.read(jobRegistrationPrefillProvider.notifier).state = JobPrefillData(
      siteId: contract.siteId,
      siteName: contract.siteName,
      trade: contract.trade,
      startDate: contract.startDate,
      endDate: contract.endDate,
      region: siteAddress == null || siteAddress.isEmpty
          ? ''
          : Mocks.regionForSiteAddress(siteAddress),
      addressDetail: siteAddress ?? '',
      latitude: addressOption?.latitude,
      longitude: addressOption?.longitude,
      senior: of('기공'),
      mid: of('준공'),
      junior: of('초공'),
      seniorWageWon: contract.dailyWage,
      midWageWon: contract.dailyWage > 200000 ? 200000 : contract.dailyWage,
      juniorWageWon: contract.dailyWage > 150000 ? 150000 : contract.dailyWage,
      recruitAsTeam: true,
      entryPath: JobEntryPath.schedule,
    );
    context.push('/jobs/register');
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final calendar = ref.watch(teamCalendarProvider);
    final contract = calendar.contracts
        .where((c) => c.id == widget.contractId)
        .firstOrNull;

    if (contract == null) {
      return Scaffold(
        backgroundColor: AppColors.darkNavy,
        appBar: AppBar(
          backgroundColor: AppColors.navySurface,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          leading: IconButton(
            tooltip: '뒤로',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: const Text('팀원 배치'),
        ),
        body: const Center(child: Text('팀 계약을 찾을 수 없습니다.')),
      );
    }

    _loadFrom(contract);
    final period = _periodDays(contract);
    final members = ref
        .watch(teamSettlementProvider)
        .where((m) => m.membership.isMember && !isMySelfName(m.name))
        .toList();
    final memberById = {for (final m in members) m.id: m};
    final contractMix = contract.gradeHeadcounts.isNotEmpty
        ? contract.gradeHeadcounts
        : <String, int>{
            for (final id in _days.keys)
              (memberById[id]?.techTier.trim().isNotEmpty ?? false)
                      ? memberById[id]!.techTier.trim()
                      : '기공':
                  _days[id]?.length ?? 0,
          };
    final dayMix = _mixOn(_selectedDay, memberById);
    final differs = _mixDiffers(dayMix, contractMix);
    final savedDraft = calendar.assignments
        .where((a) => a.jobId == contract.id && a.isDraft)
        .isNotEmpty;

    // 겹침 — 기간 전체에서 다른 현장에 이미 배치된 날 (인지용)
    final overlapLines = <String>[];
    for (final entry in _days.entries) {
      for (final day in entry.value.toList()..sort()) {
        final clash = _overlapsFor(entry.key, day, contract.siteName);
        if (clash.isEmpty) continue;
        final name = memberById[entry.key]?.name ?? entry.key;
        overlapLines.add(
          '$name · ${TeamDispatchPage._md(day)} ${clash.join('·')} 겹침',
        );
      }
    }

    final mercCount = _mercenaryCountOn(_selectedDay);

    return Scaffold(
      backgroundColor: AppColors.darkNavy,
      appBar: AppBar(
        backgroundColor: AppColors.navySurface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('team-dispatch-back'),
          tooltip: '뒤로',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('팀원 배치'),
        actions: [
          // 배치 페이지 오른쪽 — 구인 게시판에서 구인하기 (현장 정보를 물고 감)
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xs),
            child: TextButton.icon(
              key: const Key('team-dispatch-post-job'),
              onPressed: () => _openJobRegistration(contract),
              style: TextButton.styleFrom(foregroundColor: AppColors.gold),
              icon: const Icon(Icons.post_add_rounded, size: 18),
              label: const Text(
                '구인 게시판에서 구인하기',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 현장명 · 기간 · 계약 구성
            Text(
              contract.siteName,
              key: const Key('team-dispatch-site'),
              style: textTheme.titleMedium!.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '${contract.employerName} · ${contract.trade} · '
              '${TeamDispatchPage._md(contract.startDate)}~'
              '${TeamDispatchPage._md(contract.endDate)} · 총 ${period.length}일',
              key: const Key('team-dispatch-period'),
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '계약 등급 구성 · ${_mixLabel(contractMix)}',
                    key: const Key('team-dispatch-contract-mix'),
                    style: textTheme.labelMedium!.copyWith(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (savedDraft) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '임시 저장된 배치가 있습니다 · 아직 팀원에게 알림이 가지 않았습니다',
                key: const Key('team-dispatch-draft-note'),
                style: textTheme.labelSmall!.copyWith(color: AppColors.warning),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),

            // ── 공사 기간 날짜 막대 ──────────────────────────────────
            Text(
              '공사 기간',
              style: textTheme.titleSmall!.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            SizedBox(
              height: AppSpacing.xxl + AppSpacing.xl,
              child: ListView.separated(
                key: const Key('team-dispatch-period-bar'),
                scrollDirection: Axis.horizontal,
                itemCount: period.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.xxs),
                itemBuilder: (context, index) {
                  final day = period[index];
                  final selected = day == _selectedDay;
                  final count = _assignedCountOn(day);
                  const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
                  return GestureDetector(
                    key: Key('team-dispatch-day-${day.month}-${day.day}'),
                    onTap: () => setState(() => _selectedDay = day),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: AppSpacing.xxl + AppSpacing.sm,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xxs,
                        vertical: AppSpacing.xxs,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.goldSoft
                            : AppColors.navySurface,
                        borderRadius: AppRadii.borderMd,
                        border: Border.all(
                          color: selected ? AppColors.gold : AppColors.divider,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${day.month}/${day.day}',
                            style: textTheme.labelMedium!.copyWith(
                              fontWeight: selected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: day.weekday == DateTime.sunday
                                  ? AppColors.error
                                  : AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            weekdays[day.weekday - 1],
                            style: textTheme.labelSmall!.copyWith(
                              color: AppColors.textTertiary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.hairline),
                          Text(
                            count > 0 ? '${count}명' : '—',
                            style: textTheme.labelSmall!.copyWith(
                              color: count > 0
                                  ? AppColors.gold
                                  : AppColors.textTertiary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            // ── 선택한 날 ───────────────────────────────────────────
            Text(
              '${_selectedDay.month}/${_selectedDay.day} 배치 '
              '— 팀원을 한 번 누르면 투입, 다시 누르면 제거',
              key: const Key('team-dispatch-selected-day'),
              style: textTheme.titleSmall!.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.hairline),
            Text(
              '전원 기본 가용입니다. 겹치는 다른 현장 배치만 표시하고 막지 않습니다.',
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final m in members)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                child: _memberTile(m, memberById),
              ),
            // 용병 — 일반 계약과 같은 로직, 구분 표시만
            if (mercCount > 0)
              for (var slot = 0; slot < _mercenaryDays.length; slot++)
                if (_mercenaryDays[slot].contains(_selectedDay))
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                    child: Container(
                      key: Key('team-dispatch-mercenary-$slot'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.navySurface,
                        borderRadius: AppRadii.borderMd,
                        border: Border.all(color: AppColors.gold),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.handshake_outlined,
                            size: AppSpacing.iconSm,
                            color: AppColors.gold,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              '용병 ${slot + 1} · 용병(일반 구인) — 일반 계약 동일 로직',
                              style: textTheme.titleSmall,
                            ),
                          ),
                          TextButton(
                            key: Key('team-dispatch-mercenary-remove-$slot'),
                            onPressed: () => _removeMercenary(slot),
                            child: const Text('빼기'),
                          ),
                        ],
                      ),
                    ),
                  ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('team-dispatch-add-mercenary'),
                onPressed: _addMercenary,
                icon: const Icon(Icons.add_circle_outline, size: 18),
                label: const Text('용병(일반 구인) 투입'),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),

            // ── 자동 집계 — 계약 구성과 비교 ─────────────────────────
            Container(
              key: const Key('team-dispatch-mix'),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.navySurface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${_selectedDay.month}/${_selectedDay.day} 배치 구성 · ${_mixLabel(dayMix)}',
                    style: textTheme.titleSmall!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.hairline),
                  Text(
                    '계약 구성 · ${_mixLabel(contractMix)}',
                    style: textTheme.bodySmall!.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (differs && _assignedCountOn(_selectedDay) > 0) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Container(
                      key: const Key('team-dispatch-composition-warning'),
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.12),
                        borderRadius: AppRadii.borderSm,
                        border: Border.all(
                          color: AppColors.warning.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        '계약 구성과 다릅니다 — 금액은 계약 구성대로 정산된다는 점만 인지시켜 줍니다. '
                        '막지 않습니다. 결정과 책임은 팀장 몫입니다.',
                        style: textTheme.labelSmall!.copyWith(
                          color: AppColors.warning,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            // ── 겹침 인지 (막지 않음) ────────────────────────────────
            Container(
              key: const Key('team-dispatch-overlap-box'),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.navySurface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '겹치는 일정 (인지용 · 막지 않음)',
                    style: textTheme.titleSmall!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  if (overlapLines.isEmpty)
                    Text(
                      '겹치는 다른 현장 배치가 없습니다.',
                      style: textTheme.bodySmall!.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    )
                  else
                    for (final line in overlapLines.take(6))
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppSpacing.hairline,
                        ),
                        child: Text(
                          '불가/겹침 · $line',
                          style: textTheme.bodySmall!.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // ── 버튼 두 개: 임시 저장 / 확정 알림 ────────────────────
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: AppSpacing.xxl,
                    child: OutlinedButton(
                      key: const Key('team-dispatch-save-draft'),
                      onPressed: () => _save(contract, confirm: false),
                      child: const Text(
                        '임시 저장',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: SizedBox(
                    height: AppSpacing.xxl,
                    child: ElevatedButton(
                      key: const Key('team-dispatch-confirm'),
                      onPressed: () => _save(contract, confirm: true),
                      child: const Text(
                        '확정 알림',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '임시 저장은 알림 없이 자유롭게 고치고, 확정 알림을 눌러야 관련 팀원에게 알림이 갑니다 '
              '(수락·거절 없음). 확정 후 변경 알림은 관련 팀원에게만 같은 날 1시간 단위로 묶어 보내고, '
              '내일 투입 취소 변경은 즉시 보냅니다.',
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            if (_dirty) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '저장하지 않은 변경이 있습니다.',
                key: const Key('team-dispatch-dirty-note'),
                style: textTheme.labelSmall!.copyWith(color: AppColors.warning),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _memberTile(TeamMember m, Map<String, TeamMember> memberById) {
    final textTheme = Theme.of(context).textTheme;
    final assigned = _days[m.id]?.contains(_selectedDay) ?? false;
    final overlaps = _overlapsFor(m.id, _selectedDay, '');
    return Material(
      color: assigned ? AppColors.goldSoft : AppColors.navySurface,
      borderRadius: AppRadii.borderMd,
      child: InkWell(
        key: Key('team-dispatch-member-${m.id}'),
        borderRadius: AppRadii.borderMd,
        onTap: () => _toggleMember(m.id),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            borderRadius: AppRadii.borderMd,
            border: Border.all(
              color: assigned ? AppColors.gold : AppColors.divider,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: AppSpacing.n14,
                height: AppSpacing.n14,
                decoration: BoxDecoration(
                  color: SiteColorPalette.at(m.memberColorIndex),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${m.name} · ${m.techTier.isEmpty ? m.trade : m.techTier}',
                      style: textTheme.titleSmall,
                    ),
                    if (overlaps.isNotEmpty)
                      Text(
                        '불가/겹침 · ${overlaps.join('·')}에도 배치됨',
                        style: textTheme.labelSmall!.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(
                assigned
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: AppSpacing.iconMd,
                color: assigned ? AppColors.gold : AppColors.textTertiary,
              ),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                assigned ? '투입' : '누르면 투입',
                style: textTheme.labelSmall!.copyWith(
                  color: assigned ? AppColors.gold : AppColors.textTertiary,
                  fontWeight: assigned ? FontWeight.w700 : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
