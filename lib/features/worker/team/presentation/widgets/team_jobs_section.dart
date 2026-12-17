import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';

/// 팀 공고 — 팀장 단독 지원 → 체결 후 팀원 달력 배치 (스펙 3.3).
///
/// - 팀은 **1인당 일당 × 인원**으로 등록합니다(개인 공고와 같은 산식).
/// - 지원 시점에는 등록 팀원 수를 업체에 보여 주지 않습니다.
/// - 체결 직후 업체에는 팀(팀장·인원수)만, 팀장 배치 확정 후 실제 팀원의
///   **이름·등급·투입 날짜만** 보입니다. 연락처와 내부 일당은 비공개입니다.
class TeamJobsSection extends ConsumerWidget {
  const TeamJobsSection({super.key});

  static String _md(DateTime d) => '${d.month}/${d.day}';

  /// 팀 공고 지원 — **조건을 보여 주고 한 번 더 받은 뒤** 지원합니다.
  /// (2026-12-18 구름이 기술자 2차 검수 1: 지원 확인 단계)
  Future<void> _confirmApply(
    BuildContext context,
    WidgetRef ref,
    TeamJob job,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final textTheme = Theme.of(dialogContext).textTheme;
        return AlertDialog(
          backgroundColor: AppColors.navySurface,
          title: const Text('팀으로 지원할까요?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                job.siteName,
                key: const Key('team-apply-confirm-site'),
                style: textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '${job.employerName} · 공종 ${job.trade} · ${job.region}',
                style: textTheme.bodySmall,
              ),
              Text(
                '${_md(job.startDate)}~${_md(job.endDate)} · '
                '1인당 ${MoneyFormat.won(job.dailyWage)} × ${job.headcount}명 = '
                '총 ${MoneyFormat.won(job.totalAmount)}',
                key: const Key('team-apply-confirm-terms'),
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '지원할 때는 팀원 수가 업체에 보이지 않습니다. '
                '체결되면 팀원 배치로 이어집니다.',
                style: textTheme.bodySmall!.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('취소'),
            ),
            TextButton(
              key: const Key('team-apply-confirm-submit'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('팀으로 지원'),
            ),
          ],
        );
      },
    );
    if (ok != true || !context.mounted) return;

    final applied = ref.read(teamJobsProvider.notifier).apply(job.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          applied
              ? '팀 공고에 지원했습니다 · 팀원 수는 업체에 보이지 않습니다'
              : '이미 지원했거나 지원할 수 없는 공고입니다.',
        ),
      ),
    );
  }

  Future<void> _openPlacement(
    BuildContext context,
    WidgetRef ref,
    TeamJob job,
  ) async {
    final placedMembers = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _TeamPlacementSheet(job: job),
    );
    if (placedMembers == null || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('팀원 $placedMembers명 배치를 확정했습니다 · 팀원에게 알림을 보냈습니다')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final jobs = ref.watch(teamJobsProvider);
    final team = ref.watch(teamSettlementProvider);
    final members = team.where((m) => m.membership.isMember).toList();
    final calendar = ref.watch(teamCalendarProvider);
    final info = ref.watch(teamInfoProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '팀 공고',
          style: textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          '팀 공고 지원은 팀장 단독입니다. 지원할 때 등록 팀원 수는 업체에 보이지 않고, '
          '팀 금액은 1인당 일당 × 인원입니다.',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final job in jobs)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.navySurface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          job.siteName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall!.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xxs),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.n3,
                        ),
                        decoration: BoxDecoration(
                          color: _stageColor(job.stage).withValues(alpha: 0.16),
                          borderRadius: AppRadii.borderPill,
                        ),
                        child: Text(
                          job.stage.label,
                          style: textTheme.labelSmall!.copyWith(
                            color: _stageColor(job.stage),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    '${job.employerName} · 공종 ${job.trade} · ${job.region}',
                    style: textTheme.bodySmall,
                  ),
                  Text(
                    '${_md(job.startDate)}–${_md(job.endDate)} · '
                    '1인당 ${MoneyFormat.won(job.dailyWage)} × ${job.headcount}명 = '
                    '총 ${MoneyFormat.won(job.totalAmount)}',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  if (job.stage == TeamJobStage.open) ...[
                    SizedBox(
                      height: AppSpacing.xxl - AppSpacing.xs,
                      child: ElevatedButton.icon(
                        key: Key('team-job-apply-${job.id}'),
                        onPressed: () => _confirmApply(context, ref, job),
                        icon: const Icon(Icons.send_rounded, size: 16),
                        label: const Text(
                          '팀으로 지원',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ] else if (job.stage == TeamJobStage.applied) ...[
                    Text(
                      '업체가 체결을 확정하면 여기에서 팀원 달력 배치로 이어집니다.',
                      style: textTheme.bodySmall,
                    ),
                  ] else if (job.stage == TeamJobStage.hired) ...[
                    SizedBox(
                      height: AppSpacing.xxl - AppSpacing.xs,
                      child: OutlinedButton.icon(
                        key: Key('team-job-place-${job.id}'),
                        onPressed: () => _openPlacement(context, ref, job),
                        icon: const Icon(
                          Icons.calendar_month_outlined,
                          size: 16,
                        ),
                        label: const Text(
                          '달력에 팀원 배치',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ] else ...[
                    Text(
                      '달력에 팀원 배치를 확정했습니다 · 팀원에게 알림을 보냈고 '
                      '팀 정산에 반영됩니다.',
                      style: textTheme.bodySmall!.copyWith(
                        color: AppColors.success,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        _employerCard(context, jobs, members, calendar, info.currentLeader),
      ],
    );
  }

  Color _stageColor(TeamJobStage stage) => switch (stage) {
    TeamJobStage.open => AppColors.info,
    TeamJobStage.applied => AppColors.warning,
    TeamJobStage.hired => AppColors.gold,
    TeamJobStage.placed => AppColors.success,
  };

  /// 업체에 보이는 팀 카드 — 노출 범위 확인용 (스펙 3.3·1.5).
  Widget _employerCard(
    BuildContext context,
    List<TeamJob> jobs,
    List<TeamMember> members,
    TeamCalendarState calendar,
    String teamLeader,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final memberById = {for (final m in members) m.id: m};
    final placedContracts = calendar.contracts
        .where((c) => c.placementConfirmed)
        .toList()
        .reversed
        .toList();
    final hiredNotPlaced = jobs
        .where((j) => j.stage == TeamJobStage.hired)
        .toList();

    return Container(
      key: const Key('team-employer-card'),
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
            '업체에 보이는 팀 카드',
            style: textTheme.titleSmall!.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xxs),
          for (final j in hiredNotPlaced)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
              child: Text(
                '${j.siteName} · 팀(팀장 $teamLeader · ${j.headcount}명) · 배치 전',
                style: textTheme.bodySmall!.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          for (final c in placedContracts.take(3)) ...[
            Text(
              '${c.siteName} · 팀장 $teamLeader · ${c.headcount}명',
              style: textTheme.bodySmall!.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Wrap(
              spacing: AppSpacing.xxs,
              runSpacing: AppSpacing.xxs,
              children: [
                for (final entry in _memberDates(
                  calendar,
                  c.id,
                  memberById,
                ).entries)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.n3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.chipBackground,
                      borderRadius: AppRadii.borderPill,
                    ),
                    child: Text(
                      '${entry.key} · ${entry.value}',
                      style: textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
          ],
          Text(
            '체결 직후에는 팀(팀장·인원수)만 보이고, 팀장 배치 확정 후에는 '
            '이름·등급·투입 날짜만 보입니다. 연락처와 내부 일당은 업체에 보이지 않습니다.',
            style: textTheme.labelSmall!.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }

  /// 배치된 팀원의 '이름 · 등급' → 'M/D, M/D' 요약 (연락처·일당 없음)
  Map<String, String> _memberDates(
    TeamCalendarState calendar,
    String contractId,
    Map<String, TeamMember> memberById,
  ) {
    final datesByMember = <String, Set<DateTime>>{};
    for (final a in calendar.assignments) {
      if (a.jobId != contractId) continue;
      final m = memberById[a.memberId];
      if (m == null) continue;
      datesByMember.putIfAbsent(a.memberId, () => <DateTime>{}).add(a.day);
    }
    final out = <String, String>{};
    for (final entry in datesByMember.entries) {
      final m = memberById[entry.key]!;
      final days = entry.value.toList()..sort();
      final label = days.map((d) => '${d.month}/${d.day}').take(3).join(', ');
      final more = days.length > 3 ? ' 외 ${days.length - 3}일' : '';
      out['${m.name} · ${m.techTier.isEmpty ? m.trade : m.techTier}'] =
          '$label$more';
    }
    return out;
  }
}

/// 팀원 배치 시트 — 팔레트(팀원 색)로 달력 날짜를 칠하고 [확정].
class _TeamPlacementSheet extends ConsumerStatefulWidget {
  const _TeamPlacementSheet({required this.job});

  final TeamJob job;

  @override
  ConsumerState<_TeamPlacementSheet> createState() =>
      _TeamPlacementSheetState();
}

class _TeamPlacementSheetState extends ConsumerState<_TeamPlacementSheet> {
  late DateTime _month;
  String _selectedMemberId = '';
  final Map<String, Set<DateTime>> _paint = <String, Set<DateTime>>{};
  String? _error;

  @override
  void initState() {
    super.initState();
    _month = DateTime(widget.job.startDate.year, widget.job.startDate.month);
    final calendar = ref.read(teamCalendarProvider);
    for (final a in calendar.assignments) {
      if (a.jobId == widget.job.id && a.memberId.isNotEmpty) {
        _paint.putIfAbsent(a.memberId, () => <DateTime>{}).add(a.day);
      }
    }
    final members = ref
        .read(teamSettlementProvider)
        .where((m) => m.membership.isMember)
        .toList();
    if (members.isNotEmpty) _selectedMemberId = members.first.id;
  }

  static DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  int get _totalDays => _paint.values.fold<int>(0, (s, d) => s + d.length);

  Future<void> _toggleDay(DateTime day) async {
    if (_selectedMemberId.isEmpty) return;
    final d = _dayOnly(day);
    final set = _paint.putIfAbsent(_selectedMemberId, () => <DateTime>{});
    if (set.contains(d)) {
      setState(() {
        set.remove(d);
        _error = null;
      });
      return;
    }
    // 중복 투입 경고 (스펙 3.3) — 그 팀원이 그날 다른 팀 현장에 이미 배정돼 있으면
    // 경고하고, 그래도 넣을지는 팀장에게 묻습니다.
    final clash = ref
        .read(teamCalendarProvider)
        .assignments
        .where(
          (a) =>
              a.jobId != widget.job.id &&
              a.memberId == _selectedMemberId &&
              a.day == d,
        )
        .toList();
    if (clash.isNotEmpty) {
      final member = ref
          .read(teamSettlementProvider)
          .firstWhere((m) => m.id == _selectedMemberId);
      final force = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('같은 날 다른 현장에 배정돼 있습니다'),
          content: Text(
            '${member.name} 님이 ${d.month}/${d.day}에 ${clash.first.siteName}에 이미 들어가 있습니다.\n'
            '그래도 이 현장에 넣으시겠어요?',
          ),
          actions: [
            TextButton(
              key: const Key('place-clash-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('취소'),
            ),
            TextButton(
              key: const Key('place-clash-force'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('그래도 넣기'),
            ),
          ],
        ),
      );
      if (force != true || !mounted) return;
    }
    setState(() {
      set.add(d);
      _error = null;
    });
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
  }

  Widget _dayCell({
    required int index,
    required int startOffset,
    required int daysInMonth,
    required Map<String, TeamMember> memberById,
    required TextTheme textTheme,
  }) {
    final dayNum = index - startOffset + 1;
    if (dayNum < 1 || dayNum > daysInMonth) {
      return const SizedBox.shrink();
    }
    final day = DateTime(_month.year, _month.month, dayNum);
    final colors = <int>[];
    for (final entry in _paint.entries) {
      if (!entry.value.contains(day)) continue;
      final m = memberById[entry.key];
      if (m == null) continue;
      if (!colors.contains(m.memberColorIndex)) {
        colors.add(m.memberColorIndex);
      }
    }
    return GestureDetector(
      key: Key('place-day-$dayNum'),
      onTap: () => _toggleDay(day),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.n3),
        decoration: BoxDecoration(
          color: AppColors.navySurface,
          borderRadius: AppRadii.borderSm,
          border: Border.all(color: AppColors.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('$dayNum', style: textTheme.labelSmall),
            const SizedBox(height: AppSpacing.hairline),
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
      ),
    );
  }

  void _confirm() {
    if (_totalDays == 0) {
      setState(() => _error = '달력에 팀원을 먼저 칠해 주세요.');
      return;
    }
    final notifier = ref.read(teamCalendarProvider.notifier);
    final profiles = {
      for (final m in ref.read(teamSettlementProvider))
        if (m.membership.isMember) m.id: m,
    };
    final count = notifier.placeTeam(
      job: widget.job,
      memberDays: _paint,
      memberProfiles: profiles,
    );
    if (count == 0) {
      setState(() => _error = '달력에 팀원을 먼저 칠해 주세요.');
      return;
    }
    ref.read(teamJobsProvider.notifier).markPlaced(widget.job.id);
    final memberCount = _paint.values.where((s) => s.isNotEmpty).length;
    ref
        .read(teamActivityProvider.notifier)
        .log(
          '${widget.job.siteName} · 팀원 $memberCount명 배치 확정',
          kind: TeamActivityKind.placement,
        );
    Navigator.of(context).pop(memberCount);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final members = ref
        .watch(teamSettlementProvider)
        .where((m) => m.membership.isMember)
        .toList();
    final memberById = {for (final m in members) m.id: m};
    final firstDay = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final startOffset = firstDay.weekday % 7;
    final cellCount = ((startOffset + daysInMonth + 6) ~/ 7) * 7;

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
              '팀원 배치 · ${widget.job.siteName}',
              style: textTheme.titleMedium!.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '물감(팀원 색)을 고르고 달력 날짜를 눌러 칠합니다. 확정하면 팀원에게 '
              '알림만 가고 수락·거절은 없습니다. 팀원 달력과 팀 정산에 바로 반영됩니다.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final m in members)
                  GestureDetector(
                    key: Key('place-member-${m.id}'),
                    onTap: () => setState(() => _selectedMemberId = m.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: AppSpacing.n6,
                      ),
                      decoration: BoxDecoration(
                        color: _selectedMemberId == m.id
                            ? SiteColorPalette.at(
                                m.memberColorIndex,
                              ).withValues(alpha: 0.28)
                            : AppColors.chipBackground,
                        borderRadius: AppRadii.borderPill,
                        border: Border.all(
                          color: _selectedMemberId == m.id
                              ? SiteColorPalette.at(m.memberColorIndex)
                              : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: AppSpacing.xs,
                            height: AppSpacing.xs,
                            decoration: BoxDecoration(
                              color: SiteColorPalette.at(m.memberColorIndex),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xxs),
                          Text(m.name, style: textTheme.labelMedium),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                IconButton(
                  key: const Key('place-prev'),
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
                  key: const Key('place-next'),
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
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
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
                                index: week * 7 + col,
                                startOffset: startOffset,
                                daysInMonth: daysInMonth,
                                memberById: memberById,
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
            Text(
              '칠한 날 $_totalDays일'
              '${_selectedMemberId.isEmpty ? '' : ' · 물감 ${memberById[_selectedMemberId]?.name ?? ''}'}',
              style: textTheme.bodySmall,
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                _error!,
                style: textTheme.bodySmall!.copyWith(color: AppColors.error),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: AppSpacing.xxl,
              child: ElevatedButton(
                key: const Key('place-confirm'),
                onPressed: _confirm,
                child: const Text(
                  '배치 확정',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
