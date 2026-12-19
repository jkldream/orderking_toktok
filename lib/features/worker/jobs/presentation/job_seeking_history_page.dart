import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/router/home_link.dart';
import 'package:order_king/features/worker/jobs/application/worker_job_board_provider.dart';
import 'package:order_king/features/worker/jobs/presentation/widgets/worker_job_status_panel.dart';
import 'package:order_king/features/worker/team/application/team_role_provider.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/providers/nav_provider.dart';

/// 기술자 — **구인구직** 전체 화면 (2026-12-19 확정).
///
/// `개인` 탭과 `팀` 탭의 **`구인구직`** 버튼이 각각 [scope]로 이 화면을 엽니다.
/// - [JobSeekingScope.personal] — 개인으로 지원·체결·입금대기·완료한 건만
/// - [JobSeekingScope.team] — 우리 팀으로 지원·체결·입금대기·완료한 건 + 팀 관련 현황
///
/// 알림('체결 요청'·'채용 확정')에서 깊이 들어올 때도 이 화면이 열리고,
/// `?jobId=…`로 온 공고의 줄이 금색으로 강조됩니다.
class JobSeekingHistoryPage extends ConsumerWidget {
  const JobSeekingHistoryPage({
    super.key,
    this.highlightJobId = '',
    this.scope = JobSeekingScope.personal,
  });

  /// 알림에서 들어올 때 강조할 공고 — 그 '체결 요청' 줄을 금색으로 폅니다.
  final String highlightJobId;

  /// 어느 범위로 [JobSeekingScope.personal] · [JobSeekingScope.team] — 같은 4단계 화면을 범위만 바꿔 씁니다.
  final JobSeekingScope scope;

  /// 뒤로 — 이전 화면이 있으면 닫고, 주소로 바로 들어온 경우(새로고침)엔 홈으로.
  void _goBack(BuildContext context, WidgetRef ref) {
    if (context.canPop()) {
      context.pop();
      return;
    }
    final mode = ref.read(modeProvider);
    final menus = homeMenusFor(mode);
    final index = menus.indexWhere((m) => m.id == 'jobs');
    final tab = index < 0 ? 0 : index;
    ref.read(navIndexProvider.notifier).select(tab);
    context.go(HomeLink.locationFor(mode, tab));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final isTeam = scope == JobSeekingScope.team;

    return Scaffold(
      backgroundColor: AppColors.darkNavy,
      appBar: AppBar(
        backgroundColor: AppColors.navySurface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: '뒤로',
          onPressed: () => _goBack(context, ref),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Text(scope.title),
        actions: [
          TextButton(
            onPressed: () {
              // 일감 탭으로 돌아갑니다. (모드에 따라 자리 번호가 다름)
              final menus = homeMenusFor(ref.read(modeProvider));
              final index = menus.indexWhere((m) => m.id == 'jobs');
              final tab = index < 0 ? 0 : index;
              ref.read(navIndexProvider.notifier).select(tab);
              if (context.canPop()) {
                Navigator.of(context).maybePop();
              } else {
                // 주소로 바로 들어온 경우(새로고침·북마크) — 홈으로 이동합니다.
                context.go(HomeLink.locationFor(ref.read(modeProvider), tab));
              }
            },
            child: const Text('일감 둘러보기'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                0,
              ),
              child: Text(
                isTeam
                    ? '우리 팀으로 지원·체결한 공고와 팀 계약의 진행 상태만 모았습니다. '
                          '개인 건은 [개인] 탭의 구인·구직에서 봅니다.'
                    : '개인으로 지원·체결·입금 확인한 건만 모았습니다. '
                          '팀 건은 [팀] 탭의 구인·구직에서 봅니다. '
                          '입금 확인은 [개인] 탭 달력과 같은 계약이라, '
                          '한쪽에서 확인하면 다른 쪽도 함께 바뀝니다.',
                style: textTheme.bodySmall,
              ),
            ),
            if (isTeam) const _TeamScopeSummary(),
            Expanded(
              child: WorkerJobStatusPanel(
                fullPage: true,
                scope: scope,
                highlightJobId: highlightJobId,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 팀 구인구직 위의 **팀 관련 현황** 한 줄 — 우리 팀 이름·팀원 수·팀 계약·팀 공고.
///
/// 팀 미소속이면 팀 구인구직이 비어 있다는 안내만 보여 줍니다.
class _TeamScopeSummary extends ConsumerWidget {
  const _TeamScopeSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final role = ref.watch(workerTeamRoleProvider);
    final info = ref.watch(teamInfoProvider);
    final memberCount = ref
        .watch(teamSettlementProvider)
        .where((m) => m.membership.isMember)
        .length;
    final contracts = ref.watch(teamCalendarProvider).contracts;
    final jobs = ref.watch(teamJobsProvider);
    final today = DateTime.now();
    final ongoing = contracts.where((c) => c.isOngoingOn(today)).length;
    final applied = jobs.where((j) => j.stage == TeamJobStage.applied).length;
    final placed = jobs.where((j) => j.stage == TeamJobStage.placed).length;

    final String title;
    final String detail;
    if (role == WorkerTeamRole.none) {
      title = '팀 미소속';
      detail = '아직 팀에 속해 있지 않습니다 · [팀] 탭에서 팀을 만들거나 초대를 수락하면 팀 구인·구직 현황이 채워집니다.';
    } else {
      title = '${info.name} · ${role.label}';
      detail =
          '팀원 $memberCount명 · 팀 계약 ${contracts.length}건(진행 중 $ongoing) · '
          '팀 공고 ${jobs.length}건(지원 $applied · 배치 완료 $placed)';
    }

    return Container(
      key: const Key('team-jobseek-summary'),
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        0,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: textTheme.labelMedium!.copyWith(
              color: AppColors.gold,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.hairline),
          Text(detail, style: textTheme.labelSmall),
        ],
      ),
    );
  }
}
