import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/core/utils/self_identity.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';

/// 팀장 월 달력 상단 **세 탭** (스펙 3.3, 2026-12-18 개정, v1.10.0).
///
/// ① `오더` — 오더 막대. 날짜를 고르면 달력 하단에 그날 현장 박스가 뜨고,
///    박스를 펼쳐 `인원 배치` 화면으로 들어갑니다.
/// ② `근무한 날` — 팀원별 실제 근무 날짜 (오늘까지 확정 배치).
/// ③ `근무한 날 + 배치 예정` — 실제 근무한 날 + 앞으로의 확정 배치.
///
/// 빈날을 문제처럼 표시하지 않습니다. 기본 전원 가용·미정 정상입니다.
class TeamMonthCalendarSection extends ConsumerStatefulWidget {
  const TeamMonthCalendarSection({super.key, this.readOnly = false});

  /// 팀원 화면 — 오더 일정은 보되 `인원 배치` 편집 버튼은 숨깁니다.
  final bool readOnly;

  @override
  ConsumerState<TeamMonthCalendarSection> createState() =>
      _TeamMonthCalendarSectionState();
}

enum TeamCalendarTab {
  order('오더'),
  worked('근무한 날'),
  workedPlanned('근무한 날 + 배치 예정');

  const TeamCalendarTab(this.label);

  final String label;
}

class _TeamMonthCalendarSectionState
    extends ConsumerState<TeamMonthCalendarSection> {
  TeamCalendarTab _tab = TeamCalendarTab.order;
  late DateTime _month;
  DateTime? _selectedDay;
  final Set<String> _hiddenMembers = <String>{};
  final Set<String> _expandedContracts = <String>{};

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

  static DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  String _dayLabel(DateTime d) => '${d.month}/${d.day}';

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _selectedDay = null;
    });
  }

  void _selectDay(DateTime d) => setState(() => _selectedDay = d);

  void _toggleMember(String memberId) {
    setState(() {
      if (!_hiddenMembers.remove(memberId)) _hiddenMembers.add(memberId);
    });
  }

  Future<void> _openColorSheet(TeamMember member) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${member.name} 달력 색상',
                  style: textTheme.titleMedium!.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '팀원마다 고유 색상을 씁니다. 색을 바꾸면 달력과 발자취에 기록이 남습니다.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (var i = 0; i < SiteColorPalette.paletteLength; i++)
                      GestureDetector(
                        key: Key('team-color-option-$i'),
                        onTap: () => Navigator.of(sheetContext).pop(i),
                        child: Container(
                          width: AppSpacing.xl,
                          height: AppSpacing.xl,
                          decoration: BoxDecoration(
                            color: SiteColorPalette.at(i),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: i == member.memberColorIndex
                                  ? AppColors.gold
                                  : AppColors.divider,
                              width: i == member.memberColorIndex
                                  ? AppSpacing.n3
                                  : 1,
                            ),
                          ),
                          child: i == member.memberColorIndex
                              ? Icon(
                                  Icons.check_rounded,
                                  size: AppSpacing.iconSm,
                                  color: SiteColorPalette.inkAt(i),
                                )
                              : null,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    final changed = ref
        .read(teamSettlementProvider.notifier)
        .setColor(member.id, picked);
    if (!changed) return;
    ref
        .read(teamActivityProvider.notifier)
        .log(
          '${member.name} · 달력 색상 변경',
          memberId: member.id,
          kind: TeamActivityKind.color,
        );
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${member.name} 님의 달력 색상을 바꿨습니다.')));
  }

  Future<void> _openReplacement(TeamAssignment assignment) async {
    final team = ref.read(teamSettlementProvider);
    final teamName = (String id) =>
        team.where((m) => m.id == id).map((m) => m.name).firstOrNull;
    final teamTier = (String id) =>
        team.where((m) => m.id == id).map((m) => m.techTier).firstOrNull ?? '';
    final profiles = {for (final m in team) m.id: m};
    final fromName = assignment.isMercenary
        ? (assignment.mercenaryName.isEmpty ? '용병' : assignment.mercenaryName)
        : (teamName(assignment.memberId) ?? '팀원');
    final fromTier = assignment.isMercenary
        ? ''
        : teamTier(assignment.memberId);
    final compositionBefore = ref
        .read(teamCalendarProvider.notifier)
        .compositionOn(assignment.date, assignment.jobId, profiles);
    final assigned = ref
        .read(teamCalendarProvider.notifier)
        .assignedMemberIdsOn(assignment.date);
    final others = team
        .where((m) => m.membership.isMember && !assigned.contains(m.id))
        .toList();

    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '팀원 교체 · $fromName',
                  style: textTheme.titleMedium!.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${assignment.siteName} · ${_dayLabel(assignment.date)} — '
                  '그날 그 팀원만 빼고 다른 팀원 또는 용병(일반 구인)으로 바로 교체합니다. '
                  '인원수·등급 구성이 같으면 업체 무통보, 바뀌면 자동 통보합니다.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (others.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Text(
                      '그날 바로 넣을 수 있는 다른 팀원이 없습니다. 용병(일반 구인)으로 교체할 수 있습니다.',
                      style: textTheme.bodySmall,
                    ),
                  )
                else
                  for (final m in others)
                    ListTile(
                      key: Key('team-replace-member-${m.id}'),
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: SiteColorPalette.at(
                          m.memberColorIndex,
                        ),
                        radius: AppSpacing.sm,
                      ),
                      title: Text(
                        '${m.name} · ${m.techTier.isEmpty ? m.trade : m.techTier}',
                      ),
                      subtitle: Text('그날 배정 없음'),
                      trailing: const Text('교체'),
                      onTap: () => Navigator.of(sheetContext).pop('m:${m.id}'),
                    ),
                const Divider(),
                ListTile(
                  key: const Key('team-replace-mercenary'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.handshake_outlined,
                    color: AppColors.gold,
                  ),
                  title: const Text('용병(일반 구인)으로 교체'),
                  subtitle: const Text('별도 기능 없이 팀장이 일반 구인 공고를 올려 충원합니다'),
                  trailing: const Text('교체'),
                  onTap: () => Navigator.of(sheetContext).pop('mercenary'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (choice == null || !mounted) return;

    TeamReplacement? record;
    String toLabel;
    String toTier = '';
    if (choice == 'mercenary') {
      toLabel = '용병(일반 구인)';
      record = ref
          .read(teamCalendarProvider.notifier)
          .replaceAssignment(
            assignment.id,
            mercenaryName: '용병 모집 중',
            fromMemberName: fromName,
            toLabel: toLabel,
            fromTier: fromTier,
            toTier: toTier,
            compositionBefore: compositionBefore,
          );
    } else if (choice.startsWith('m:')) {
      final newId = choice.substring(2);
      final newName = teamName(newId) ?? '팀원';
      toTier = teamTier(newId);
      toLabel = newName;
      record = ref
          .read(teamCalendarProvider.notifier)
          .replaceAssignment(
            assignment.id,
            withMemberId: newId,
            fromMemberName: fromName,
            toLabel: toLabel,
            fromTier: fromTier,
            toTier: toTier,
            compositionBefore: compositionBefore,
          );
    } else {
      return;
    }
    if (record == null) return;
    ref
        .read(teamActivityProvider.notifier)
        .log(
          '${assignment.siteName} ${_dayLabel(assignment.date)} · '
          '$fromName → $toLabel 교체'
          '${record.notifiedEmployer ? '' : ' (등급 구성 같음 · 업체 무통보)'}',
          memberId: assignment.memberId,
          kind: TeamActivityKind.replacement,
        );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          record.notifiedEmployer
              ? '$fromName → $toLabel 교체 · 등급 구성이 달라 업체에 알렸습니다'
              : '$fromName → $toLabel 교체 · 등급 구성이 같아 업체엔 알리지 않았습니다',
        ),
      ),
    );
  }

  String _mixLabel(Map<String, int> mix) {
    final parts = [
      for (final g in const ['기공', '준공', '초공'])
        if ((mix[g] ?? 0) > 0) '$g ${mix[g]}',
    ];
    return parts.isEmpty ? '구성 미정' : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final team = ref.watch(teamSettlementProvider);
    final members = team
        .where((m) => m.membership.isMember && !isMySelfName(m.name))
        .toList();
    final calendar = ref.watch(teamCalendarProvider);
    final firstDay = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final startOffset = firstDay.weekday % 7;
    final cellCount = ((startOffset + daysInMonth + 6) ~/ 7) * 7;
    final hiddenIds = _hiddenMembers;
    final memberById = {for (final m in members) m.id: m};
    final today = _dayOnly(DateTime.now());
    final isOrder = _tab == TeamCalendarTab.order;
    final includePlanned = _tab == TeamCalendarTab.workedPlanned;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              '팀장 월 달력',
              style: textTheme.titleMedium!.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            if (widget.readOnly)
              Text(
                '보기 전용',
                style: textTheme.labelSmall!.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        // 세 탭 — ① 오더 ② 근무한 날 ③ 근무한 날 + 배치 예정 (스펙 3.3, v1.10.0)
        Container(
          key: const Key('team-calendar-tabs'),
          padding: const EdgeInsets.all(AppSpacing.n3),
          decoration: BoxDecoration(
            color: AppColors.navySurface,
            borderRadius: AppRadii.borderMd,
            border: Border.all(color: AppColors.divider),
          ),
          child: Row(
            children: [
              for (final tab in TeamCalendarTab.values)
                Expanded(
                  child: GestureDetector(
                    key: Key('team-calendar-tab-${tab.name}'),
                    onTap: () => setState(() => _tab = tab),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                        horizontal: AppSpacing.hairline,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: tab == _tab
                            ? AppColors.gold
                            : Colors.transparent,
                        borderRadius: AppRadii.borderSm,
                      ),
                      child: Text(
                        tab.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall!.copyWith(
                          fontWeight: FontWeight.w700,
                          color: tab == _tab
                              ? AppColors.textOnGold
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            IconButton(
              key: const Key('team-calendar-prev'),
              tooltip: '이전 달',
              onPressed: () => _shiftMonth(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${_month.year}년 ${_month.month}월',
                textAlign: TextAlign.center,
                style: textTheme.titleSmall,
              ),
            ),
            IconButton(
              key: const Key('team-calendar-next'),
              tooltip: '다음 달',
              onPressed: () => _shiftMonth(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: [
            for (final w in const ['일', '월', '화', '수', '목', '금', '토'])
              Expanded(
                child: Center(
                  child: Text(
                    w,
                    style: textTheme.labelSmall!.copyWith(
                      color: w == '일'
                          ? AppColors.error
                          : AppColors.textTertiary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        Column(
          children: [
            for (var week = 0; week * 7 < cellCount; week++) ...[
              if (week > 0) const SizedBox(height: AppSpacing.n3),
              SizedBox(
                height: AppSpacing.xxl + AppSpacing.xxs,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var col = 0; col < 7; col++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.hairline,
                          ),
                          child: _dayCell(
                            context,
                            index: week * 7 + col,
                            startOffset: startOffset,
                            daysInMonth: daysInMonth,
                            calendar: calendar,
                            memberById: memberById,
                            hiddenIds: hiddenIds,
                            today: today,
                            includePlanned: includePlanned,
                            textTheme: textTheme,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.xs),

        // 탭별 아래 영역
        if (isOrder) ...[
          for (final c in calendar.contracts) _siteRow(context, c),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '오더 막대입니다. 날짜를 고르면 아래에 그날 현장 박스가 뜨고, '
            '펼쳐서 인원 배치 화면으로 들어갑니다. 빈날은 표시하지 않습니다.',
            style: textTheme.bodySmall!.copyWith(color: AppColors.textTertiary),
          ),
        ] else ...[
          for (final m in members)
            _memberRow(
              context,
              m,
              dayCount: includePlanned
                  ? calendar.daysForMember(m.id, _month)
                  : calendar.workedDaysForMember(m.id, _month, today),
              hidden: hiddenIds.contains(m.id),
            ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            includePlanned
                ? '확정 배치된 날까지 팀원 색으로 보여 줍니다. 짧게 누르면 표시를 켜고 끄고, 길게 누르면 고유 색상을 바꿉니다.'
                : '오늘까지 확정된 실제 근무일만 팀원 색으로 보여 줍니다. 짧게 누르면 표시를 켜고 끄고, 길게 누르면 고유 색상을 바꿉니다.',
            style: textTheme.bodySmall!.copyWith(color: AppColors.textTertiary),
          ),
        ],

        // 색 범례
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xxs,
          children: [
            Row(
              key: const Key('team-calendar-legend-color'),
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: AppSpacing.n14,
                  height: AppSpacing.n5,
                  decoration: BoxDecoration(
                    color: SiteColorPalette.at(1),
                    borderRadius: AppRadii.borderPill,
                  ),
                ),
                const SizedBox(width: AppSpacing.xxs),
                Container(
                  width: AppSpacing.n10,
                  height: AppSpacing.n5,
                  decoration: BoxDecoration(
                    color: SiteColorPalette.at(6),
                    borderRadius: AppRadii.borderPill,
                  ),
                ),
                const SizedBox(width: AppSpacing.hairline),
                Text(
                  isOrder ? '색 = 현장 (현장마다 다른 색)' : '색 = 팀원 (고유 색)',
                  style: textTheme.labelSmall!.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            Row(
              key: const Key('team-calendar-legend-overlap'),
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: AppSpacing.n14,
                  height: AppSpacing.n5 * 2 + AppSpacing.hairline,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        height: AppSpacing.n5,
                        decoration: BoxDecoration(
                          color: SiteColorPalette.at(1),
                          borderRadius: AppRadii.borderPill,
                        ),
                      ),
                      Container(
                        height: AppSpacing.n5,
                        decoration: BoxDecoration(
                          color: SiteColorPalette.at(6),
                          borderRadius: AppRadii.borderPill,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.hairline),
                Text(
                  '색이 여러 줄 = 그날 겹침',
                  style: textTheme.labelSmall!.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),

        if (isOrder && _selectedDay != null) ...[
          const Divider(height: AppSpacing.lg),
          _daySiteBox(context, calendar, memberById, members),
        ],
        if (!isOrder && _selectedDay != null) ...[
          const Divider(height: AppSpacing.lg),
          Text(
            '${_selectedDay!.month}/${_selectedDay!.day} 근무',
            style: textTheme.titleSmall!.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xxs),
          ..._dayWorkedAssignments(calendar, memberById, today, includePlanned),
        ],
        if (calendar.replacements.isNotEmpty) ...[
          const Divider(height: AppSpacing.lg),
          Text('펑크 교체 기록', style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xxs),
          for (final r in calendar.replacements.take(5))
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
              child: Text(
                '${_dayLabel(r.date)} · ${r.siteName} · '
                '${r.fromMemberName} → ${r.toLabel}'
                '${r.isMercenary ? ' (용병)' : ''}'
                '${r.notifiedEmployer ? ' · 업체 통보' : ' · 업체 무통보'}',
                style: textTheme.bodySmall,
              ),
            ),
        ],
      ],
    );
  }

  /// 오더 탭 — 날짜를 고르면 하단에 뜨는 **그날 현장 박스**.
  /// 박스 설명을 눌러 펼치면 `인원 배치` 화면 이동 버튼이 있습니다.
  Widget _daySiteBox(
    BuildContext context,
    TeamCalendarState calendar,
    Map<String, TeamMember> memberById,
    List<TeamMember> members,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final day = _selectedDay!;
    final dayContracts = calendar.contracts
        .where(
          (c) =>
              !_dayOnly(day).isBefore(_dayOnly(c.startDate)) &&
              !_dayOnly(day).isAfter(_dayOnly(c.endDate)),
        )
        .toList();
    final onDay = calendar.assignmentsOn(day);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${day.month}/${day.day} 현장 박스',
          key: const Key('team-cal-day-site-box-title'),
          style: textTheme.titleSmall!.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xxs),
        if (dayContracts.isEmpty)
          Text(
            '이 날은 오더 일정이 없습니다.',
            style: textTheme.bodySmall,
          )
        else
          for (final c in dayContracts)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Container(
                key: Key('team-cal-site-box-${c.id}'),
                decoration: BoxDecoration(
                  color: AppColors.navySurface,
                  borderRadius: AppRadii.borderMd,
                  border: Border.all(
                    color: _expandedContracts.contains(c.id)
                        ? AppColors.gold
                        : AppColors.divider,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InkWell(
                      key: Key('team-cal-site-box-toggle-${c.id}'),
                      borderRadius: AppRadii.borderMd,
                      onTap: () => setState(() {
                        if (!_expandedContracts.remove(c.id)) {
                          _expandedContracts.add(c.id);
                        }
                      }),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: Row(
                          children: [
                            Container(
                              width: AppSpacing.n14,
                              height: AppSpacing.n14,
                              decoration: BoxDecoration(
                                color: SiteColorPalette.at(c.siteColorIndex),
                                borderRadius: AppRadii.borderSm,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.siteName,
                                    style: textTheme.titleSmall!.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.hairline),
                                  Text(
                                    '${_dayLabel(c.startDate)}–${_dayLabel(c.endDate)} · '
                                    '${c.trade} · ${c.employerName}',
                                    style: textTheme.bodySmall,
                                  ),
                                  Text(
                                    '계약 구성 · ${_mixLabel(c.gradeHeadcounts)}'
                                    '${c.placementConfirmed ? '' : ' · 배치 전'}',
                                    style: textTheme.labelSmall!.copyWith(
                                      color: AppColors.gold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              _expandedContracts.contains(c.id)
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_expandedContracts.contains(c.id))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.sm,
                          0,
                          AppSpacing.sm,
                          AppSpacing.sm,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '이 날 배치 ${calendar.assignmentsOn(day).where((a) => a.jobId == c.id).length}명'
                              ' · 계약 등급 구성 ${_mixLabel(c.gradeHeadcounts)}',
                              style: textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            if (widget.readOnly)
                              Text(
                                '팀원 화면에서는 오더 일정만 보입니다.',
                                style: textTheme.labelSmall!.copyWith(
                                  color: AppColors.textTertiary,
                                ),
                              )
                            else
                              SizedBox(
                                height: AppSpacing.xxl - AppSpacing.xxs,
                                child: ElevatedButton.icon(
                                  key: Key('team-cal-dispatch-${c.id}'),
                                  onPressed: () =>
                                      context.push('/team/dispatch/${c.id}'),
                                  icon: const Icon(
                                    Icons.groups_rounded,
                                    size: 18,
                                  ),
                                  label: const Text(
                                    '인원 배치',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
        if (onDay.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '${day.month}/${day.day} 배치 ${onDay.length}명'
            '${onDay.any((a) => a.isDraft) ? ' (임시 저장 포함)' : ''}',
            style: textTheme.labelMedium!.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          for (final a in onDay)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: AppColors.navySurface,
                  borderRadius: AppRadii.borderMd,
                  border: Border.all(color: AppColors.divider),
                ),
                child: Row(
                  children: [
                    Container(
                      width: AppSpacing.xs,
                      height: AppSpacing.xs,
                      decoration: BoxDecoration(
                        color: a.isMercenary
                            ? AppColors.textTertiary
                            : SiteColorPalette.at(
                                memberById[a.memberId]?.memberColorIndex ?? 0,
                              ),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.isMercenary
                                ? '${a.mercenaryName.isEmpty ? '용병' : a.mercenaryName} · 용병(일반 구인)'
                                : (memberById[a.memberId]?.name ?? '팀원'),
                            style: textTheme.titleSmall,
                          ),
                          const SizedBox(height: AppSpacing.hairline),
                          Text(
                            '${a.siteName}'
                            '${a.isMercenary ? ' · 용병' : ''}'
                            '${a.isDraft ? ' · 임시 저장' : ''}',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (!widget.readOnly)
                      TextButton(
                        key: Key('team-replace-${a.id}'),
                        onPressed: () => _openReplacement(a),
                        child: const Text('교체'),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  List<Widget> _dayWorkedAssignments(
    TeamCalendarState calendar,
    Map<String, TeamMember> memberById,
    DateTime today,
    bool includePlanned,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final day = _selectedDay!;
    final rows = calendar.assignmentsOn(day).where((a) {
      if (a.isDraft) return false;
      if (!includePlanned && a.day.isAfter(today)) return false;
      return true;
    }).toList();
    if (rows.isEmpty) {
      return [
        Text(
          includePlanned
              ? '이 날은 근무·배치 예정인 팀원이 없습니다.'
              : '이 날은 근무한 팀원이 없습니다.',
          style: textTheme.bodySmall,
        ),
      ];
    }
    return [
      for (final a in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
          child: Text(
            a.isMercenary
                ? '${a.mercenaryName.isEmpty ? '용병' : a.mercenaryName} · ${a.siteName} (용병)'
                : '${memberById[a.memberId]?.name ?? '팀원'} · ${a.siteName}',
            style: textTheme.bodySmall,
          ),
        ),
    ];
  }

  Widget _dayCell(
    BuildContext context, {
    required int index,
    required int startOffset,
    required int daysInMonth,
    required TeamCalendarState calendar,
    required Map<String, TeamMember> memberById,
    required Set<String> hiddenIds,
    required DateTime today,
    required bool includePlanned,
    required TextTheme textTheme,
  }) {
    final dayNum = index - startOffset + 1;
    if (dayNum < 1 || dayNum > daysInMonth) {
      return const SizedBox.shrink();
    }
    final day = DateTime(_month.year, _month.month, dayNum);
    final colors = <int>[];
    if (_tab == TeamCalendarTab.order) {
      // 오더 막대 — 현장 색 (계약 기간이 이 날을 덮으면 보입니다)
      for (final c in calendar.contracts) {
        if (_dayOnly(day).isBefore(_dayOnly(c.startDate)) ||
            _dayOnly(day).isAfter(_dayOnly(c.endDate))) {
          continue;
        }
        if (!colors.contains(c.siteColorIndex)) {
          colors.add(c.siteColorIndex);
        }
      }
    } else {
      // 근무한 날(들) — 팀원 고유 색. 확정 배치만, '근무한 날'은 오늘까지
      for (final a in calendar.confirmedAssignments) {
        if (a.day != day) continue;
        if (!includePlanned && day.isAfter(today)) continue;
        final m = memberById[a.memberId];
        if (m == null || hiddenIds.contains(m.id)) continue;
        if (!colors.contains(m.memberColorIndex)) {
          colors.add(m.memberColorIndex);
        }
      }
    }
    final selected =
        _selectedDay != null &&
        _selectedDay!.year == day.year &&
        _selectedDay!.month == day.month &&
        _selectedDay!.day == day.day;
    return GestureDetector(
      key: Key('team-cal-day-$dayNum'),
      onTap: () => _selectDay(day),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.n3),
        decoration: BoxDecoration(
          color: selected ? AppColors.goldSoft : AppColors.navySurface,
          borderRadius: AppRadii.borderSm,
          border: Border.all(
            color: selected ? AppColors.gold : AppColors.divider,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '$dayNum',
              style: textTheme.labelSmall!.copyWith(
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                color: day.weekday == DateTime.sunday
                    ? AppColors.error
                    : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.hairline),
            // 막대(색)는 **날짜 숫자 아래** — 내 스케줄 달력과 같은 규칙
            Column(
              key: Key('team-cal-bars-$dayNum'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final c in colors.take(3))
                  Container(
                    height: AppSpacing.n5,
                    margin: const EdgeInsets.only(bottom: AppSpacing.hairline),
                    decoration: BoxDecoration(
                      color: SiteColorPalette.at(c),
                      borderRadius: AppRadii.borderPill,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _memberRow(
    BuildContext context,
    TeamMember m, {
    required int dayCount,
    required bool hidden,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
      child: Material(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        child: InkWell(
          key: Key('team-member-row-${m.id}'),
          borderRadius: AppRadii.borderMd,
          onTap: () => _toggleMember(m.id),
          onLongPress: widget.readOnly ? null : () => _openColorSheet(m),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              children: [
                Container(
                  width: AppSpacing.n14,
                  height: AppSpacing.n14,
                  decoration: BoxDecoration(
                    color: SiteColorPalette.at(m.memberColorIndex),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: hidden ? AppColors.divider : AppColors.gold,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    '${m.name} · ${m.techTier.isEmpty ? m.trade : m.techTier}',
                    style: textTheme.titleSmall!.copyWith(
                      color: hidden
                          ? AppColors.textTertiary
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  hidden
                      ? '숨김'
                      : (_tab == TeamCalendarTab.workedPlanned
                            ? '배정 $dayCount일'
                            : '근무 $dayCount일'),
                  style: textTheme.labelSmall!.copyWith(
                    color: hidden
                        ? AppColors.textTertiary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _siteRow(BuildContext context, TeamContract c) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: AppColors.navySurface,
          borderRadius: AppRadii.borderMd,
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          children: [
            Container(
              width: AppSpacing.n14,
              height: AppSpacing.n14,
              decoration: BoxDecoration(
                color: SiteColorPalette.at(c.siteColorIndex),
                borderRadius: AppRadii.borderSm,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.siteName, style: textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.hairline),
                  Text(
                    '${_dayLabel(c.startDate)}–${_dayLabel(c.endDate)} · '
                    '${c.trade} · 계약 구성 ${_mixLabel(c.gradeHeadcounts)}'
                    '${c.placementConfirmed ? '' : ' · 배치 전'}',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
