import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/self_identity.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';

/// 팀장 월 달력 — `[현장별 | 팀원별]` 토글 (스펙 3.3).
///
/// - 팀원 고유 색상 고정 — **짧게 누르면 달력 표시 토글, 길게 누르면 색상 변경**.
/// - 현장별: 현장 색으로 그날 배정된 현장을 보여 줍니다.
/// - 팀원별: 팀원 색으로 그 팀원이 배정된 날을 보여 줍니다.
/// - 날짜를 누르면 그날 배정이 열리고, 팀원 펑크 교체(다른 팀원 또는 용병)를 합니다.
class TeamMonthCalendarSection extends ConsumerStatefulWidget {
  const TeamMonthCalendarSection({super.key});

  @override
  ConsumerState<TeamMonthCalendarSection> createState() =>
      _TeamMonthCalendarSectionState();
}

class _TeamMonthCalendarSectionState
    extends ConsumerState<TeamMonthCalendarSection> {
  bool _byMember = false;
  late DateTime _month;
  DateTime? _selectedDay;
  final Set<String> _hiddenMembers = <String>{};

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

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
                                  color: AppColors.textOnGold,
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
            _modeChip(
              key: const Key('team-calendar-site'),
              label: '현장별',
              selected: !_byMember,
              onTap: () => setState(() => _byMember = false),
            ),
            const SizedBox(width: AppSpacing.xxs),
            _modeChip(
              key: const Key('team-calendar-member'),
              label: '팀원별',
              selected: _byMember,
              onTap: () => setState(() => _byMember = true),
            ),
          ],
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
        if (_byMember)
          for (final m in members)
            _memberRow(
              context,
              m,
              // 정산 탭과 **같은 함수·같은 값** — 오늘까지 배정된 날만 셉니다.
              dayCount: calendar.workedDaysForMember(m.id, _month, DateTime.now()),
              hidden: hiddenIds.contains(m.id),
            )
        else
          for (final c in calendar.contracts) _siteRow(context, c),
        const SizedBox(height: AppSpacing.xs),
        // 색 범례 — 색이 무엇을 뜻하고, 겹침이 어떻게 보이는지 (스펙 3.3·3.2)
        // 내 스케줄 달력과 같은 규칙을 씁니다 (막대·색은 날짜 아래).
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
                  _byMember ? '색 = 팀원 (고유 색)' : '색 = 현장 (현장마다 다른 색)',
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
        const SizedBox(height: AppSpacing.xs),
        Text(
          _byMember
              ? '팀원 이름을 짧게 누르면 달력 표시를 켜고 끕니다. 길게 누르면 고유 색상을 바꿉니다.'
              : '현장 색으로 그날 배정된 현장을 보여 줍니다. 팀원별 색은 [팀원별]에서 바꿉니다.',
          style: textTheme.bodySmall!.copyWith(color: AppColors.textTertiary),
        ),
        if (_selectedDay != null) ...[
          const Divider(height: AppSpacing.lg),
          Text(
            '${_selectedDay!.month}/${_selectedDay!.day} 배정',
            style: textTheme.titleSmall!.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xxs),
          ..._dayAssignments(context, calendar, memberById),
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

  List<Widget> _dayAssignments(
    BuildContext context,
    TeamCalendarState calendar,
    Map<String, TeamMember> memberById,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final onDay = calendar.assignmentsOn(_selectedDay!);
    if (onDay.isEmpty) {
      return [Text('이 날은 배정된 팀원이 없습니다.', style: textTheme.bodySmall)];
    }
    return [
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
                        '${a.isMercenary ? ' · 교체됨' : ''}',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  key: Key('team-replace-${a.id}'),
                  onPressed: () => _openReplacement(a),
                  child: const Text('교체'),
                ),
              ],
            ),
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
    required TextTheme textTheme,
  }) {
    final dayNum = index - startOffset + 1;
    if (dayNum < 1 || dayNum > daysInMonth) {
      return const SizedBox.shrink();
    }
    final day = DateTime(_month.year, _month.month, dayNum);
    final onDay = calendar.assignmentsOn(day);
    final colors = <int>[];
    if (_byMember) {
      for (final a in onDay) {
        final m = memberById[a.memberId];
        if (m == null || hiddenIds.contains(m.id)) continue;
        if (!colors.contains(m.memberColorIndex)) {
          colors.add(m.memberColorIndex);
        }
      }
    } else {
      for (final a in onDay) {
        if (!colors.contains(a.siteColorIndex)) {
          colors.add(a.siteColorIndex);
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
          onLongPress: () => _openColorSheet(m),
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
                  hidden ? '숨김' : '출역 $dayCount일',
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
                    '${c.trade} · 팀원 ${c.headcount}명 기준',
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

  Widget _modeChip({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.n6,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.goldSoft : AppColors.chipBackground,
          borderRadius: AppRadii.borderPill,
          border: Border.all(
            color: selected ? AppColors.gold : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium!.copyWith(
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            color: selected ? AppColors.gold : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
