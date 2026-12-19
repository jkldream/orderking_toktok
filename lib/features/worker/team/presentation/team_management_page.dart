import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/common/notifications/application/notification_time.dart';
import 'package:order_king/features/common/contacts/presentation/widgets/contact_filter_widgets.dart';
import 'package:order_king/features/common/applications/application/application_models.dart'
    show UnpaidClaimState;
import 'package:order_king/core/constants/app_font_sizes.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/self_identity.dart';
import 'package:order_king/features/worker/team/application/team_role_provider.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_tab_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';
import 'package:order_king/features/worker/team/presentation/widgets/team_dashboard_section.dart';
import 'package:order_king/features/worker/team/presentation/widgets/team_jobs_section.dart';
import 'package:order_king/features/worker/team/presentation/widgets/team_leave_section.dart';
import 'package:order_king/features/worker/team/presentation/widgets/team_month_calendar_section.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';

/// 팀 정산 — 팀장 확인 → 팀원 확인 2단계.
///
/// 1) 팀장이 '정산 확인'을 누르면  → 팀원 확인 대기
/// 2) 팀원 확인 자리를 누르면      → 확인 완료
///
/// 팀 소속은 정산 상태와 별개입니다(2026-12-15 확정):
/// 팀장이 초대장을 보내고 상대가 오케이해야 팀원이 됩니다.
/// 팀원은 언제든 스스로 나갈 수 있고, 팀장은 언제든 내보낼 수 있습니다.
/// **수락해서 팀원이 된 사람만** 정산 합계에 들어갑니다.
class TeamManagementPage extends ConsumerWidget {
  const TeamManagementPage({super.key});

  static String _won(int v) {
    final s = v.abs().toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '${buf.toString()}원';
  }

  static String _poom(double p) =>
      p == p.roundToDouble() ? p.toInt().toString() : p.toString();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();

    // **팀 탭은 내 팀 상태에 따라 스스로 가릅니다** (2026-12-19 확정).
    // 스펙 0.3: user_id == team_leader_id → 팀장, 비어 있음 → 미소속, 다르면 팀원.
    // 팀장/팀원을 손으로 고르는 전환 토글은 없습니다.
    final role = ref.watch(workerTeamRoleProvider);
    final info = ref.watch(teamInfoProvider);
    final invites = ref.watch(teamInvitesProvider);
    final inviteNotifier = ref.read(teamInvitesProvider.notifier);
    if (role == WorkerTeamRole.none) {
      return _teamlessSetup(
        context,
        ref,
        info: info,
        invites: invites,
        inviteNotifier: inviteNotifier,
        textTheme: textTheme,
      );
    }
    final memberView = role == WorkerTeamRole.member;

    final team = ref.watch(teamSettlementProvider);
    final notifier = ref.read(teamSettlementProvider.notifier);
    final calendar = ref.watch(teamCalendarProvider);

    // 정산은 수락해서 팀원이 된 사람만 — 초대 대기·나감·내보냄은 빠집니다.
    // 내 계정이 섞여 들어와도 정산·목록에서 빼 둡니다 (검수 3).
    final members = team
        .where((m) => m.membership.isMember && !isMySelfName(m.name))
        .toList();
    // 일수·금액은 **팀 달력 배정**에서 셉니다 — 팀원별 'N일'과 같은 함수·같은 값.
    // 달력에서 달을 넘기면 그 달 기준으로 함께 바뀝니다 (2026-12-19 통일).
    final month = ref.watch(teamCalendarMonthProvider);
    final monthName = month.year == now.year
        ? '${month.month}월'
        : '${month.year}년 ${month.month}월';
    final isCurrentMonth = month.year == now.year && month.month == now.month;
    final figures = <String, TeamMemberFigures>{
      for (final m in team)
        m.id: teamMemberFigures(m, calendar, today: now, month: month),
    };
    final invitedCount = team
        .where((m) => m.membership == TeamMembership.invited)
        .length;
    final total = members.fold<int>(
      0,
      (s, m) => s + (figures[m.id]?.amount ?? 0),
    );
    final doneCount = members.where((m) => m.stage == PayStage.memberOk).length;
    final doneSum = members
        .where((m) => m.stage == PayStage.memberOk)
        .fold<int>(0, (s, m) => s + (figures[m.id]?.amount ?? 0));
    final anyBefore = members.any((m) => m.stage == PayStage.before);
    final allDone = members.isNotEmpty && doneCount == members.length;
    // 팀원도 초대 대기도 없을 때 — 빈 상태 안내를 보여 줍니다.
    final isEmptyTeam = members.isEmpty && invitedCount == 0;

    final tab = ref.watch(teamTabProvider);
    // 팀원이 아닌 사람(초대 대기·나감·내보냄) — [팀원] 하위 탭에 상태로만 보여 줍니다.
    final nonMembers = team.where((m) => !m.membership.isMember).toList();

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            key: const Key('team-scroll'),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              // 하단 고정 요약바(정산 탭·팀장 화면)가 마지막 카드와 붙어 가리지 않도록
              // 목록 끝에 여유를 둡니다 (2026-12-19 정다현 님 피클 P3).
              tab == TeamTab.settlement && !isEmptyTeam && !memberView
                  ? AppSpacing.xxl
                  : AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '팀',
                        style: textTheme.headlineSmall!.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xxs),
                      // 팀원 수만 제목 옆에 작게 — 월·초대 수는 다른 자리에서 보입니다 (2026-12-19 확정).
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                        child: Text(
                          '(팀원 ${members.length}명)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall,
                        ),
                      ),
                      const Spacer(),
                      // 구인·구직 현황 별도 페이지 진입 — 개인 탭의 같은 버튼과 통일 (2026-12-19 확정)
                      _jobSeekingButton(context),
                    ],
                  ),
                ),

                // 팀원 화면(공유 비대칭, 스펙 3.3)은 역할에 따라 자동으로 열립니다 —
                // 수동 전환 토글 없음 (2026-12-19 확정).
                if (memberView) ...[
                  Container(
                    key: const Key('team-member-view-banner'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.info.withValues(alpha: 0.12),
                      borderRadius: AppRadii.borderMd,
                      border: Border.all(
                        color: AppColors.info.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      '팀원 화면 — 팀장 현장 일정과 내 일정·내 정산은 보이고, '
                      '업체에서 받는 단가·총액, 다른 팀원 단가, 업체 담당자 연락처는 가려집니다.',
                      style: textTheme.labelSmall!.copyWith(
                        color: AppColors.info,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                // 워커 `개인`·`팀` 모두 월 달력을 맨 위에 — 업체 `현장` 탭과 같은 구조
                // (2026-12-18 확정 검수안 4 — 예전에는 하위 `일정` 탭 안에만 있었다).
                TeamMonthCalendarSection(readOnly: memberView),
                const SizedBox(height: AppSpacing.sm),
                // 달력 아래에는 선택한 날짜의 팀 배치/상세(달력 안 현장 박스)에 이어
                // 하위 탭이 바로 이어집니다. 현황 박스는 별도 페이지로 옮겼습니다 (2026-12-19 확정).
                _subTabBar(context, ref, tab),
                const SizedBox(height: AppSpacing.sm),
                _teamSummaryCard(context, info),
                const SizedBox(height: AppSpacing.sm),

                // ── 정산 ────────────────────────────────────────────
                if (tab == TeamTab.settlement) ...[
                  if (isEmptyTeam)
                    const OkEmptyState(
                      message: '아직 팀원이 없습니다.',
                      hint:
                          '[공고·초대]에서 함께 일하는 사람을 부르면, '
                          '수락한 사람부터 이번 달 정산에 들어갑니다.',
                      icon: Icons.groups_outlined,
                    )
                  else if (memberView) ...[
                    // 팀원 화면 — 내 일정·내 일당·내 정산만 (다른 팀원 단가·총액은 가림)
                    _memberSelfSettlement(
                      context,
                      ref,
                      self: members.first,
                      figures: figures[members.first.id]!,
                      now: now,
                      monthName: monthName,
                      isCurrentMonth: isCurrentMonth,
                    ),
                  ] else ...[
                    _progressCard(
                      context,
                      memberCount: members.length,
                      doneCount: doneCount,
                      anyBefore: anyBefore,
                      allDone: allDone,
                      onConfirmAll: notifier.confirmAllLeader,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    for (final m in members) ...[
                      _memberCard(
                        context,
                        member: m,
                        figures: figures[m.id]!,
                        now: now,
                        onLeaderConfirm: () => notifier.confirmLeader(m.id),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xxs,
                      ),
                      child: Text(
                        '합계는 날짜마다 그날의 일당으로 계산합니다. (월 중간에 일당이 바뀌면 날짜별 금액이 다릅니다)\n'
                        '팀장이 정산을 확인하면 ‘팀원 확인 대기’가 되고, 팀원이 확인하면 ‘확인 완료’로 끝납니다. '
                        '팀장 확인 뒤 3일 동안 팀원이 확인하지 않으면 자동 확인 완료가 됩니다.\n'
                        '돈을 못 받았으면 팀원이 [미입금 이의 제기]를 누릅니다 — '
                        '바로 미지불이 아니라 팀장 알림 + 3일 유예 뒤에도 미해결일 때 미지불로 표시됩니다.\n'
                        '팀원별 내부 일당 수정과 내보내기는 [팀원] 탭에서 합니다.',
                        style: textTheme.bodySmall,
                      ),
                    ),
                  ],
                ],

                // ── 팀원 ────────────────────────────────────────────
                if (tab == TeamTab.members) ...[
                  if (memberView) ...[
                    // 팀원 화면 — 이름·등급·근무일만 (다른 팀원 단가는 가림)
                    Text(
                      '팀원 목록 (단가 비공개)',
                      style: textTheme.titleSmall!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    for (final m in members)
                      Padding(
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
                              Expanded(
                                child: Text(
                                  '${m.name} · ${m.techTier.isEmpty ? m.trade : m.techTier}',
                                  style: textTheme.titleSmall,
                                ),
                              ),
                              Text(
                                '근무 ${figures[m.id]?.days ?? 0}일',
                                style: textTheme.labelSmall!.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '다른 팀원의 단가와 내부 일당 수정은 팀원 화면에 보이지 않습니다.',
                      style: textTheme.bodySmall,
                    ),
                  ] else ...[
                    TeamDashboardSection(
                      onRemove: (member) =>
                          _confirmRemove(context, notifier, member),
                    ),
                    if (nonMembers.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        '팀원이 아닌 사람',
                        style: textTheme.titleSmall!.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      for (final m in nonMembers) _nonMemberRow(context, m),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xxs,
                      ),
                      child: Text(
                        '한 번에 1팀에만 소속할 수 있고, 초대는 7일 뒤 만료됩니다. '
                        '팀원은 언제든 스스로 팀을 나갈 수 있고(팀원 화면의 ‘팀 나가기’), '
                        '팀장은 여기서 내보낼 수 있습니다.',
                        style: textTheme.bodySmall,
                      ),
                    ),
                  ],
                ],

                // ── 공고·초대 ────────────────────────────────────────
                if (tab == TeamTab.jobs) ...[
                  TeamJobsSection(readOnly: memberView),
                  const SizedBox(height: AppSpacing.lg),
                  if (!memberView) ...[
                    // 받은 초대 — **나에게** 온 팀 초대. 수락하면 그 팀의 팀원이 되고,
                    // 팀장에게 '수락했습니다' 알림이 남습니다. 이미 들어간 팀은 여기서 나갑니다.
                    if (invites.isNotEmpty) ...[
                      _inviteSectionHeader(context, invites),
                      for (final invite in invites) ...[
                        _inviteCard(context, ref, invite, inviteNotifier),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ],
                    // 팀원 초대 — 초대 자리는 **여기 한 곳**입니다.
                    SizedBox(
                      height: AppSpacing.xxl,
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const Key('team-invite-button'),
                        onPressed: () =>
                            _openInviteSheet(context, notifier, team),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.gold,
                          side: BorderSide(color: AppColors.gold),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadii.borderSm,
                          ),
                        ),
                        icon: const Icon(
                          Icons.person_add_alt_1_rounded,
                          size: AppSpacing.iconMd,
                        ),
                        label: const Text(
                          '팀원 초대',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xxs,
                      ),
                      child: Text(
                        '초대장을 보내면 상대는 ‘초대 대기’가 되고, 수락하면 그때부터 정산에 들어갑니다.',
                        style: textTheme.bodySmall,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    // 나가기·해산 — 팀장은 여기서 위임/해산, 팀원은 받은 초대 카드에서 나갑니다.
                    const TeamLeaveSection(),
                  ] else
                    _memberTeamCard(context, ref, info),
                ],
              ],
            ),
          ),
        ),
        if (tab == TeamTab.settlement && !isEmptyTeam && !memberView)
          _totalBar(
            context,
            total: total,
            doneCount: doneCount,
            doneSum: doneSum,
            monthName: monthName,
            isCurrentMonth: isCurrentMonth,
          ),
      ],
    );
  }

  /// 구인·구직 현황 별도 페이지 진입 버튼 — 팀 범위(`scope=team`)로 엽니다.
  /// `개인` 탭의 `구인·구직 현황` 버튼과 같은 아이콘·버튼 패턴 (2026-12-19 확정).
  Widget _jobSeekingButton(BuildContext context) {
    return TextButton.icon(
      key: const Key('team-status-button'),
      onPressed: () => context.push('/jobs/my-applications?scope=team'),
      style: TextButton.styleFrom(
        minimumSize: const Size(0, AppSpacing.xl),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: AppColors.gold,
      ),
      icon: const Icon(Icons.assignment_outlined, size: AppSpacing.iconSm),
      label: const Text(
        '구인·구직 현황',
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }

  /// 팀장/팀원 수동 전환 토글(`team-view-mode-bar`)은 2026-12-19 확정으로 없앴습니다 —
  /// 팀 탭은 `workerTeamRoleProvider`(user_id == team_leader_id)로 스스로 가릅니다.

  /// **팀 미소속** — 팀 만들기 / 팀 합류(받은 초대 수락) 설정 화면 (2026-12-19 확정).
  ///
  /// 내 팀 상태가 비어 있을 때(팀장도 팀원도 아님, 또는 팀 해산 뒤) 팀 탭에 바로 뜹니다.
  Widget _teamlessSetup(
    BuildContext context,
    WidgetRef ref, {
    required TeamInfo info,
    required List<TeamInvite> invites,
    required TeamInviteNotifier inviteNotifier,
    required TextTheme textTheme,
  }) {
    final shown = invites.where((i) => !i.isMember).toList();
    final waitingCount = shown.where((i) => i.isWaiting).length;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            key: const Key('team-scroll'),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Text(
                    '팀',
                    style: textTheme.headlineSmall!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  key: const Key('team-setup-card'),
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
                        info.disbanded ? '팀이 해산되었습니다' : '아직 팀에 속해 있지 않습니다',
                        style: textTheme.titleSmall!.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        info.disbanded
                            ? '계약·정산 기록은 그대로 남아 있습니다. 새 팀을 만들어 다시 시작할 수 있습니다.'
                            : '팀을 만들면 팀장이 됩니다. 받은 초대를 수락하면 그 팀의 팀원이 됩니다. '
                                  '한 번에 1팀에만 소속할 수 있습니다.',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      SizedBox(
                        height: AppSpacing.xxl - AppSpacing.xs,
                        child: ElevatedButton.icon(
                          key: const Key('team-create-button'),
                          onPressed: () => _createTeam(context, ref),
                          icon: const Icon(Icons.group_add_outlined, size: 18),
                          label: const Text(
                            '팀 만들기',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (shown.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '받은 초대',
                          style: textTheme.titleSmall!.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xxs),
                        Text(
                          waitingCount > 0
                              ? '$waitingCount건 답을 기다립니다'
                              : '답한 초대만 있습니다',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  for (final invite in shown) ...[
                    _inviteCard(context, ref, invite, inviteNotifier),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ] else
                  Text(
                    '받은 팀 초대가 없습니다. 팀을 만들거나 팀장이 보낸 초대를 기다려 주세요.',
                    style: textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 팀 만들기 — 팀 이름을 받아 새 팀을 만들면 내가 팀장이 됩니다.
  Future<void> _createTeam(BuildContext context, WidgetRef ref) async {
    final name = await showTeamCreateDialog(context);
    if (name == null || name.isEmpty || !context.mounted) return;
    final ok = ref.read(teamInfoProvider.notifier).createTeam(name);
    if (!ok) return;
    // 팀을 만들면 내가 팀장 — user_id == team_leader_id (내 닉네임).
    ref.read(cachedTeamLeaderIdProvider.notifier).becomeLeader();
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$name 팀을 만들었습니다')));
  }

  /// 팀원 화면 [공고·초대] — 내 팀 정보와 `팀 나가기`.
  /// 팀원은 언제든 스스로 팀을 나갈 수 있고, 나가면 그 순간 팀 미소속이 됩니다.
  Widget _memberTeamCard(BuildContext context, WidgetRef ref, TeamInfo info) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      key: const Key('team-member-team-card'),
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
            '내 팀 · ${info.name}',
            style: textTheme.titleSmall!.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '팀장 ${info.currentLeader} · 팀원으로 소속되어 있습니다. '
            '팀원은 언제든 스스로 팀을 나갈 수 있고, 나가면 이번 달 정산에서 빠집니다.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          SizedBox(
            height: AppSpacing.xxl - AppSpacing.xs,
            child: OutlinedButton.icon(
              key: const Key('team-member-leave-button'),
              onPressed: () => _confirmMemberLeave(context, ref, info),
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
              icon: const Icon(Icons.exit_to_app_rounded, size: 18),
              label: const Text(
                '팀 나가기',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmMemberLeave(
    BuildContext context,
    WidgetRef ref,
    TeamInfo info,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('팀을 나갈까요?'),
        content: Text('${info.name} 팀에서 나갑니다.\n이번 달 정산에서 빠집니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('나가기'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final inviteNotifier = ref.read(teamInvitesProvider.notifier);
    final current = inviteNotifier.currentMembership;
    if (current != null) inviteNotifier.leave(current.id);
    // 팀원에서 빠지면 team_leader_id 캐시가 비어 팀 미소속 화면으로 돌아갑니다.
    ref.read(cachedTeamLeaderIdProvider.notifier).leaveTeam();
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${info.name} 팀을 나갔습니다')));
  }

  /// 팀원 화면 정산 — **내 일당·내 출역·내 정산 합계만** (다른 팀원 단가·총액은 가림).
  Widget _memberSelfSettlement(
    BuildContext context,
    WidgetRef ref, {
    required TeamMember self,
    required TeamMemberFigures figures,
    required DateTime now,
    required String monthName,
    required bool isCurrentMonth,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final stageLabel = switch (self.stage) {
      PayStage.before => '팀장 확인 대기',
      PayStage.leaderOk => '팀원 확인 대기',
      PayStage.memberOk => '확인 완료',
    };
    final claim = self.unpaidClaimStateOn(now);
    // 내 이름은 내 프로필 닉네임으로 보여 줍니다 — 목업 팀원 이름(김성호)이
    // 그대로 뜨던 문제 (2026-12-19 다현 검수 5).
    final myName = isMySelfName(self.name)
        ? self.name
        : Mocks.myProfile.nickname;
    return Container(
      key: const Key('team-member-self-settlement'),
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
            '내 정산 — $myName · ${self.techTier.isEmpty ? self.trade : self.techTier}',
            style: textTheme.titleSmall!.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '${isCurrentMonth ? '이번 달' : monthName} 출역 ${figures.days}일 · 하루 품수 ${_poom(figures.poomPerDay)}품 · '
            '내 일당 ${_won(self.dailyWage)}',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '내 정산 합계 ${_won(figures.amount)}',
            key: const Key('team-member-self-amount'),
            style: textTheme.titleSmall!.copyWith(
              color: AppColors.gold,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text('상태 · $stageLabel', style: textTheme.bodySmall),
          // 팀원 확인은 팀원 화면에서만 누릅니다 — 팀장 화면에는 이 버튼이 없습니다
          // (2026-12-19 다현 검수 4).
          if (self.stage == PayStage.leaderOk) ...[
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              height: AppSpacing.xxl,
              child: ElevatedButton.icon(
                key: const Key('team-member-self-confirm'),
                onPressed: () => ref
                    .read(teamSettlementProvider.notifier)
                    .confirmMember(self.id),
                icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                label: const Text(
                  '팀원 확인',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
          // 미입금 이의 제기 — 팀원이 팀장에게 하는 일이라 **팀원 본인 화면(`내 정산`)에서만**
          // 누릅니다. 팀장 화면의 팀원 카드에는 상태만 보입니다 (2026-12-19 재검수 10).
          if (claim == UnpaidClaimState.none && self.canClaimUnpaid(now)) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '돈을 못 받았으면 이의를 제기합니다 · 팀장 알림 + 3일 유예',
                    style: textTheme.labelSmall!.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
                TextButton(
                  key: const Key('team-member-self-claim'),
                  onPressed: () => ref
                      .read(teamSettlementProvider.notifier)
                      .claimUnpaid(self.id),
                  child: const Text('미입금 이의 제기'),
                ),
              ],
            ),
          ],
          if (claim == UnpaidClaimState.grace) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '이의 제기함 · 3일 유예 (${self.unpaidGraceDaysLeft(now)}일 남음) · '
                    '아직 미지불 표시는 없습니다',
                    key: const Key('team-member-self-claim-grace'),
                    style: textTheme.labelSmall!.copyWith(
                      color: AppColors.warning,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  key: const Key('team-member-self-withdraw'),
                  onPressed: () => ref
                      .read(teamSettlementProvider.notifier)
                      .withdrawUnpaidClaim(self.id),
                  child: const Text('이의 철회'),
                ),
              ],
            ),
          ],
          if (claim == UnpaidClaimState.confirmed) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              '미지불 · 3일 유예가 지났습니다. 팀장에게 바로 연락해 주세요.',
              key: const Key('team-member-self-unpaid'),
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Text(
            '팀원 화면에서는 내 일정·내 일당·내 정산만 보입니다. '
            '업체에서 받는 단가·총액, 다른 팀원의 단가, 업체 담당자 연락처는 가려집니다.',
            style: textTheme.labelSmall!.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }

  /// 하위 탭 줄 — [정산 | 팀원 | 일정 | 공고·초대].
  ///
  /// 하위 탭 줄 — [정산 | 팀원 | 공고·초대].
  ///
  /// 인맥의 파일 책갈피 탭(ContactBookmarkTabs) 패턴으로 통일 (2026-12-19).
  Widget _subTabBar(BuildContext context, WidgetRef ref, TeamTab current) {
    return ContactBookmarkTabs(
      key: const Key('team-sub-tabs'),
      tabs: [
        for (final tab in TeamTab.values)
          ContactBookmarkTab(
            key: Key('team-tab-${tab.name}'),
            label: tab.label,
            selected: tab == current,
            color: tab == current ? AppColors.gold : AppColors.textTertiary,
            onTap: () => ref.read(teamTabProvider.notifier).state = tab,
          ),
      ],
    );
  }

  /// 팀원이 아닌 사람 한 줄 — 초대 대기 / 나감 / 내보냄 (상태만 보여 줍니다).
  Widget _nonMemberRow(BuildContext context, TeamMember member) {
    final textTheme = Theme.of(context).textTheme;
    final (label, color) = switch (member.membership) {
      TeamMembership.member => ('팀원', AppColors.textSecondary),
      TeamMembership.invited => ('초대 대기', AppColors.warning),
      TeamMembership.left => ('나감', AppColors.textTertiary),
      TeamMembership.removed => ('내보냄', AppColors.error),
    };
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
            Expanded(
              child: Text(
                '${member.name} · ${member.trade}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.n5,
              ),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.16),
                borderRadius: AppRadii.borderPill,
              ),
              child: Text(
                label,
                style: textTheme.labelSmall!.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 팀 기능 v1 전원 무료 표기 + 내 팀 정보 (스펙 1.11·3.3).
  /// 유료 전환용 기한 필드는 [TeamInfo.freeUntil]·[TeamInfo.premiumExpiresAt]에
  /// 확보해 두었습니다.
  Widget _teamSummaryCard(BuildContext context, TeamInfo info) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      key: const Key('team-free-event-banner'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.goldSoft,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.celebration_outlined,
            size: AppSpacing.iconMd,
            color: AppColors.gold,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '오픈 이벤트 무료 이용 중 — 팀 기능 포함 전원 무료',
                  style: textTheme.bodySmall!.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.hairline),
                Text(
                  info.isActive
                      ? '${info.name} · 팀장 ${info.currentLeader} · 한 번에 1팀'
                      : '${info.name} · 해산됨',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall!.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 팀원 초대 — 아직 팀에 없는 사람 중에서 고릅니다.
  ///
  /// 상대가 수락하는 것은 흉내내지 않습니다. 여기서는 초대장을 보낸 사실과
  /// '초대 대기' 상태까지만 남깁니다. (수락은 상대 계정에서 일어나는 일)
  Future<void> _openInviteSheet(
    BuildContext context,
    TeamSettlementNotifier notifier,
    List<TeamMember> team,
  ) async {
    // 초대 후보에서 **나 자신**은 빼고 보여 줍니다 (2026-12-18 검수 3).
    final candidates = Mocks.teamInviteCandidates
        .where(
          (c) =>
              !isMySelfName(c.name) &&
              !isMySelfPhone(c.phone) &&
              !team.any(
                (m) =>
                    m.name == c.name &&
                    (m.membership == TeamMembership.member ||
                        m.membership == TeamMembership.invited),
              ),
        )
        .toList();

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.xxs,
                ),
                child: Text(
                  '팀원 초대',
                  style: textTheme.titleMedium!.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: Text(
                  '초대장을 보내면 상대는 ‘초대 대기’가 됩니다. 상대가 수락하면 팀원이 되고, 그때부터 정산에 들어갑니다.',
                  style: textTheme.bodySmall,
                ),
              ),
              if (candidates.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    '초대할 수 있는 사람이 없습니다. 인맥에 있는 사람은 모두 팀에 있습니다.',
                    style: textTheme.bodySmall,
                  ),
                )
              else
                for (final candidate in candidates)
                  ListTile(
                    title: Text(candidate.name),
                    subtitle: Text(
                      '${candidate.trade} · ${candidate.techTier} · '
                      '일당 ${_won(candidate.dailyWage)}',
                    ),
                    trailing: TextButton(
                      onPressed: () {
                        final sent = notifier.invite(candidate);
                        Navigator.of(sheetContext).pop();
                        if (!sent || !context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('${candidate.name} 님에게 팀 초대를 보냈습니다'),
                          ),
                        );
                      },
                      child: const Text('초대'),
                    ),
                  ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        );
      },
    );
  }

  /// 팀장이 팀원을 내보낼 때 — 한 번 확인하고 진행합니다.
  Future<void> _confirmRemove(
    BuildContext context,
    TeamSettlementNotifier notifier,
    TeamMember member,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('팀에서 내보낼까요?'),
        content: Text(
          '${member.name} 님은 이번 달 정산에서 빠집니다.\n'
          '내보낸 뒤에도 다시 초대할 수 있습니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('내보내기'),
          ),
        ],
      ),
    );
    if (ok == true) notifier.removeMember(member.id);
  }

  /// '받은 초대 N건' — 초대가 있을 때만 나오는 구역 제목
  Widget _inviteSectionHeader(BuildContext context, List<TeamInvite> invites) {
    final textTheme = Theme.of(context).textTheme;
    final waiting = invites.where((i) => i.isWaiting).length;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '받은 초대',
            style: textTheme.titleSmall!.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            waiting > 0 ? '$waiting건 답을 기다립니다' : '답한 초대만 있습니다',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  /// 받은 초대 한 장 — [수락]이면 그 팀의 팀원, 팀원이면 [팀 나가기].
  Widget _inviteCard(
    BuildContext context,
    WidgetRef ref,
    TeamInvite invite,
    TeamInviteNotifier notifier,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final expired = invite.isWaiting && invite.isExpiredAt(DateTime.now());
    final (statusLabel, statusColor) = expired
        ? ('만료됨', AppColors.textTertiary)
        : switch (invite.status) {
            TeamInviteStatus.waiting => ('받은 초대', AppColors.warning),
            TeamInviteStatus.member => ('팀원', AppColors.success),
            TeamInviteStatus.declined => ('거절함', AppColors.textTertiary),
            TeamInviteStatus.left => ('나감 · 본인 탈퇴', AppColors.textTertiary),
            TeamInviteStatus.expired => ('만료됨', AppColors.textTertiary),
          };

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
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
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  invite.leaderName.substring(0, 1),
                  style: textTheme.titleSmall!.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${invite.leaderName} · ${invite.teamName}',
                      style: textTheme.titleSmall!.copyWith(
                        fontSize: AppFontSizes.body,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.hairline),
                    Text(
                      '${invite.trade}${invite.techTier.isEmpty ? '' : ' · ${invite.techTier}'} · '
                      '일당 ${_won(invite.dailyWage)}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.n5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.16),
                  borderRadius: AppRadii.borderPill,
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.55),
                  ),
                ),
                child: Text(
                  statusLabel,
                  style: textTheme.labelSmall!.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _inviteNote(invite, expired: expired),
            style: textTheme.bodySmall,
          ),
          if ((invite.isWaiting && !expired) || invite.isMember) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                if (invite.isMember) ...[
                  Expanded(
                    child: Text(
                      invite.answeredAt == null
                          ? '이 팀의 팀원입니다.'
                          : '${invite.answeredAt!.month}/${invite.answeredAt!.day} 수락 · 이 팀의 팀원입니다.',
                      style: textTheme.bodySmall,
                    ),
                  ),
                  TextButton.icon(
                    key: ValueKey<String>('invite-leave-${invite.id}'),
                    onPressed: () =>
                        _confirmLeaveInvite(context, notifier, invite),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textTertiary,
                      minimumSize: const Size(AppSpacing.zero, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                    ),
                    icon: const Icon(
                      Icons.exit_to_app_rounded,
                      size: AppSpacing.iconSm,
                    ),
                    label: const Text(
                      '팀 나가기',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ] else ...[
                  const Spacer(),
                  SizedBox(
                    height: 40,
                    child: TextButton(
                      key: ValueKey<String>('invite-decline-${invite.id}'),
                      onPressed: () =>
                          _declineInvite(context, notifier, invite),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        side: BorderSide(color: AppColors.divider),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.borderSm,
                        ),
                      ),
                      child: const Text(
                        '거절',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  SizedBox(
                    height: 40,
                    child: FilledButton(
                      key: ValueKey<String>('invite-accept-${invite.id}'),
                      onPressed: () =>
                          _acceptInvite(context, ref, notifier, invite),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.gold,
                        foregroundColor: AppColors.textOnGold,
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadii.borderSm,
                        ),
                      ),
                      child: const Text(
                        '수락',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// 초대 카드의 한 줄 설명 — 상태마다 다른 말
  String _inviteNote(TeamInvite invite, {bool expired = false}) {
    if (expired) {
      return '초대가 만료되었습니다 (보낸 날부터 7일). 다시 초대가 오면 그때 답할 수 있습니다.';
    }
    return switch (invite.status) {
      TeamInviteStatus.waiting =>
        '${relativeTimeLabel(invite.sentAt)} 도착 · 7일 뒤 만료 · 수락하면 이번 달 정산에 들어갑니다.',
      TeamInviteStatus.member =>
        '${invite.teamName} 팀원입니다. 나가면 이번 달 정산에서 빠집니다.',
      TeamInviteStatus.declined => '초대를 거절했습니다. 다시 초대가 오면 그때 답할 수 있습니다.',
      TeamInviteStatus.left => '본인 탈퇴로 나갔습니다. 이번 달 정산 합계에서 빠집니다.',
      TeamInviteStatus.expired =>
        '초대가 만료되었습니다 (보낸 날부터 7일). 다시 초대가 오면 그때 답할 수 있습니다.',
    };
  }

  void _acceptInvite(
    BuildContext context,
    WidgetRef ref,
    TeamInviteNotifier notifier,
    TeamInvite invite,
  ) {
    final blocked = notifier.acceptBlockReason(invite.id);
    if (blocked != null) {
      notifier.accept(invite.id); // 만료 초대는 상태를 만료됨으로 정리
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(blocked)));
      return;
    }
    final done = notifier.accept(invite.id);
    if (!done || !context.mounted) return;
    // 초대를 수락하면 그 팀의 팀원 — 팀장이 나와 다르므로 팀원 화면이 바로 열립니다
    // (user_id != team_leader_id, 스펙 0.3).
    ref
        .read(cachedTeamLeaderIdProvider.notifier)
        .becomeMember(invite.leaderName);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${invite.teamName} 팀원이 되었습니다')));
  }

  void _declineInvite(
    BuildContext context,
    TeamInviteNotifier notifier,
    TeamInvite invite,
  ) {
    final done = notifier.decline(invite.id);
    if (!done || !context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${invite.teamName} 초대를 거절했습니다')));
  }

  /// 팀 나가기 — 한 번 확인하고 나갑니다. (까닭은 '본인 탈퇴'로 남습니다)
  Future<void> _confirmLeaveInvite(
    BuildContext context,
    TeamInviteNotifier notifier,
    TeamInvite invite,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('팀을 나갈까요?'),
        content: Text(
          '${invite.teamName} 팀에서 나갑니다.\n'
          '이번 달 정산 합계에서 빠집니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('나가기'),
          ),
        ],
      ),
    );
    if (ok == true) notifier.leave(invite.id);
  }

  Widget _progressCard(
    BuildContext context, {
    required int memberCount,
    required int doneCount,
    required bool anyBefore,
    required bool allDone,
    required VoidCallback onConfirmAll,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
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
              Text('확인 진행', style: textTheme.bodySmall),
              const Spacer(),
              Text(
                '$doneCount / $memberCount 확인 완료',
                style: textTheme.labelMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: allDone ? AppColors.success : AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: memberCount == 0 ? 0 : doneCount / memberCount,
              minHeight: 8,
              backgroundColor: AppColors.chipBackground,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.success),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: anyBefore ? onConfirmAll : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.textOnGold,
                disabledBackgroundColor: AppColors.disabled,
                disabledForegroundColor: AppColors.disabledText,
                shape: RoundedRectangleBorder(borderRadius: AppRadii.borderSm),
              ),
              icon: const Icon(Icons.done_all_rounded, size: 18),
              label: Text(anyBefore ? '전체 정산 확인' : '팀장 확인 완료'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _memberCard(
    BuildContext context, {
    required TeamMember member,
    required TeamMemberFigures figures,
    required DateTime now,
    required VoidCallback onLeaderConfirm,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final isMember = member.membership.isMember;
    final claim = member.unpaidClaimStateOn(now);
    final (label, color) = switch (member.stage) {
      PayStage.before => ('정산 전', AppColors.textSecondary),
      PayStage.leaderOk => ('팀원 확인 대기', AppColors.info),
      PayStage.memberOk => (
        member.autoConfirmed ? '확인 완료 · 3일 자동' : '확인 완료',
        AppColors.success,
      ),
    };
    // 소속 상태는 정산 상태와 별개 배지로 보여 줍니다.
    final (membershipLabel, membershipColor) = switch (member.membership) {
      TeamMembership.member => ('팀원', AppColors.textSecondary),
      TeamMembership.invited => ('초대 대기', AppColors.warning),
      TeamMembership.left => ('나감', AppColors.textTertiary),
      TeamMembership.removed => ('내보냄', AppColors.error),
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(
          color: member.stage == PayStage.memberOk && isMember
              ? AppColors.success.withValues(alpha: 0.55)
              : AppColors.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: (isMember ? color : membershipColor).withValues(
                    alpha: 0.18,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  member.name.substring(0, 1),
                  style: textTheme.titleSmall!.copyWith(
                    color: isMember ? color : membershipColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${member.name} · ${member.trade}',
                      style: textTheme.titleSmall!.copyWith(
                        fontSize: AppFontSizes.body,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.hairline),
                    // 합계는 '날짜마다 그날의 일당'을 더한 값입니다. 한 줄에
                    // 곱셈으로 적으면 일당이 섞였을 때 숫자가 안 맞아 보이므로,
                    // 여기서는 일한 날수·품수·일당을 나란히 적습니다.
                    Text(
                      '${figures.days}일 · ${_poom(figures.poomPerDay)}품 · '
                      '일당 ${_won(member.dailyWage)}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              // 소속 배지 — 초대 대기 / 팀원 / 나감 / 내보냄
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.n5,
                ),
                decoration: BoxDecoration(
                  color: membershipColor.withValues(alpha: 0.16),
                  borderRadius: AppRadii.borderPill,
                  border: Border.all(
                    color: membershipColor.withValues(alpha: 0.55),
                  ),
                ),
                child: Text(
                  membershipLabel,
                  style: textTheme.labelSmall!.copyWith(
                    color: membershipColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Divider(height: 1, color: AppColors.divider),
          const SizedBox(height: AppSpacing.sm),
          if (isMember) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('합계', style: textTheme.bodySmall),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  _won(figures.amount),
                  style: textTheme.titleMedium!.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
                // 정산 2단계 배지 — 소속 배지와 따로
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.n5,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    borderRadius: AppRadii.borderPill,
                  ),
                  child: Text(
                    label,
                    style: textTheme.labelSmall!.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: _stageButton(
                    label: member.stage == PayStage.before ? '정산 확인' : '팀장 확인됨',
                    enabled: member.stage == PayStage.before,
                    filled: false,
                    onTap: onLeaderConfirm,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                // 팀원 확인은 팀원 화면에서만 누릅니다 — 팀장 화면에서는 팀장이
                // 대신 누를 수 있는 버튼을 없애고 진행 상태 배지만 보여 줍니다
                // (2026-12-19 다현 검수 4).
                Expanded(child: _memberConfirmBadge(context, member: member)),
              ],
            ),
            if (member.stage == PayStage.leaderOk) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                member.autoConfirmAt == null
                    ? '팀원 확인 대기'
                    : '3일 뒤 자동 확인 완료 · '
                          '${member.autoConfirmAt!.month}/${member.autoConfirmAt!.day}까지 '
                          '(${member.daysUntilAutoConfirm(now)}일 남음)',
                style: textTheme.labelSmall!.copyWith(
                  color: AppColors.info,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            if (member.stage == PayStage.memberOk && member.autoConfirmed) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '팀원이 3일 동안 확인하지 않아 자동 확인 완료되었습니다.',
                style: textTheme.labelSmall!.copyWith(
                  color: AppColors.success,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            // 미입금 이의 제기 — 팀원이 팀장에게 하는 일입니다 (스펙 3.3·1.4).
            // 팀장 화면의 팀원 카드에는 **상태만** 보여 주고 누르는 버튼은 두지 않습니다 —
            // 누르는 자리는 팀원 본인 화면(`내 정산`)입니다 (2026-12-19 재검수 10).
            if (claim == UnpaidClaimState.grace) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '팀원이 미입금 이의를 제기했습니다 · 3일 유예 '
                '(${member.unpaidGraceDaysLeft(now)}일 남음) · '
                '아직 미지불 표시는 없습니다',
                key: Key('team-claim-grace-${member.id}'),
                style: textTheme.labelSmall!.copyWith(
                  color: AppColors.warning,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            if (claim == UnpaidClaimState.confirmed) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '미지불 · 3일 유예가 지났습니다. 팀원에게 바로 연락해 주세요.',
                key: Key('team-unpaid-${member.id}'),
                style: textTheme.labelSmall!.copyWith(
                  color: AppColors.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            // 내보내기는 [팀원] 하위 탭에서 합니다 — 정산 카드는 정산만 보여 줍니다.
          ] else
            Text(switch (member.membership) {
              TeamMembership.invited =>
                '초대장을 보냈습니다. 상대가 오케이하면 팀원이 되고, 그때부터 정산에 들어갑니다.',
              TeamMembership.left =>
                member.leftReason.isEmpty
                    ? '스스로 팀을 나갔습니다. 이번 달 정산 합계에서 빠집니다.'
                    : '${member.leftReason} — 이번 달 정산 합계에서 빠집니다.',
              TeamMembership.removed =>
                member.leftReason.isEmpty
                    ? '팀장이 내보냈습니다. 이번 달 정산 합계에서 빠집니다.'
                    : '${member.leftReason} — 이번 달 정산 합계에서 빠집니다.',
              TeamMembership.member => '',
            }, style: textTheme.bodySmall),
        ],
      ),
    );
  }

  /// 팀장 화면의 `팀원 확인` 자리 — 누를 수 있는 버튼이 아니라 진행 상태 배지입니다.
  /// (팀원 확인은 팀원 화면에서만 — 2026-12-19 다현 검수 4)
  Widget _memberConfirmBadge(
    BuildContext context, {
    required TeamMember member,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final (label, color) = switch (member.stage) {
      PayStage.before => ('② 팀원 확인 · 팀장 확인 뒤', AppColors.textTertiary),
      PayStage.leaderOk => ('② 팀원 확인 대기', AppColors.info),
      PayStage.memberOk => (
        member.autoConfirmed ? '② 자동 확인 완료' : '② 확인 완료',
        AppColors.success,
      ),
    };
    return Container(
      key: Key('team-member-confirm-badge-${member.id}'),
      height: 46,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadii.borderSm,
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.labelMedium!.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _stageButton({
    required String label,
    required bool enabled,
    required bool filled,
    required VoidCallback onTap,
  }) {
    final background = enabled
        ? (filled ? AppColors.gold : Colors.transparent)
        : AppColors.navyElevated;
    final foreground = enabled
        ? (filled ? AppColors.textOnGold : AppColors.textPrimary)
        : AppColors.disabledText;

    return SizedBox(
      height: 46,
      child: TextButton(
        onPressed: enabled ? onTap : null,
        style: TextButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: AppColors.navyElevated,
          disabledForegroundColor: AppColors.disabledText,
          side: BorderSide(
            color: enabled && !filled ? AppColors.gold : Colors.transparent,
          ),
          shape: RoundedRectangleBorder(borderRadius: AppRadii.borderSm),
        ),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _totalBar(
    BuildContext context, {
    required int total,
    required int doneCount,
    required int doneSum,
    required String monthName,
    required bool isCurrentMonth,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${isCurrentMonth ? '이번 달' : monthName} 총 지급액 (팀원)',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.hairline),
              Text(
                _won(total),
                style: textTheme.headlineSmall!.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('확인 완료 $doneCount건', style: textTheme.bodySmall),
              const SizedBox(height: AppSpacing.hairline),
              Text(
                _won(doneSum),
                style: textTheme.titleSmall!.copyWith(color: AppColors.success),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
