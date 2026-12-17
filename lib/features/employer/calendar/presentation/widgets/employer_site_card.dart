import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/site_edit_bottom_sheet.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/providers/nav_provider.dart';
import 'package:order_king/shared/widgets/ok_chip.dart';

/// 무지개 대가리 + 아코디언 상세 미니 대시보드
///
/// 채용으로 배치된 인력(계약)이 있으면 현장 이름 아래에 한 줄로 먼저 보여 줍니다.
/// — 채용하면 이 현장·날짜에 그 기술자가 들어온 것이 여기서 바로 보입니다.
class EmployerSiteCard extends ConsumerWidget {
  const EmployerSiteCard({
    super.key,
    required this.site,
    required this.expanded,
    required this.onToggle,
    required this.onAddProcess,
    required this.onDispatch,
    required this.onUpdate,
    required this.onColorChange,
    required this.onDelete,
    this.onRequestPayment,
    this.readOnly = false,
  });

  final EmployerSiteMock site;
  final bool expanded;

  /// 관리자 열람용 — 수정·공종추가·인력배치·삭제 버튼을 숨깁니다.
  final bool readOnly;
  final VoidCallback onToggle;
  final VoidCallback onAddProcess;
  final VoidCallback onDispatch;
  final void Function({
    required String siteName,
    required String address,
    required String clientName,
    required String clientPhone,
  })
  onUpdate;
  final ValueChanged<int> onColorChange;
  final VoidCallback onDelete;

  /// 입금 확인을 기다리는 현장([EmployerSiteMock.awaitingPayment])에서만 불립니다.
  /// null이면 '입금 확인 요청' 버튼을 그리지 않습니다. (관리자 열람용)
  final VoidCallback? onRequestPayment;

  static final _won = NumberFormat('#,###');

  Color get _accent => SiteColorPalette.at(site.colorIndex);

  Future<void> _openEditSheet(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return SiteEditBottomSheet(
          site: site,
          // 같은 이름의 **다른** 현장이 있으면 저장 전에 한 번 더 묻습니다.
          isNameTaken: (name) => ref
              .read(employerSitesProvider)
              .sites
              .any((s) => s.id != site.id && s.siteName.trim() == name.trim()),
          onSave:
              ({
                required siteName,
                required address,
                required clientName,
                required clientPhone,
              }) {
                onUpdate(
                  siteName: siteName,
                  address: address,
                  clientName: clientName,
                  clientPhone: clientPhone,
                );
              },
          onColorChange: onColorChange,
          onRequestDelete: () {
            Navigator.of(sheetContext).pop();
            onDelete();
          },
        );
      },
    );
  }

  /// 이 현장의 구인 공고 — 현장이 들고 있는 공고 id 우선, 없으면 **같은 현장 이름**의
  /// 공고를 씁니다. (채용으로 현장이 생길 때 공고와 같은 이름으로 만들어집니다)
  JobPostingMock? _linkedJob(List<JobPostingMock> jobs) {
    if (site.jobId.isNotEmpty) {
      for (final job in jobs) {
        if (job.id == site.jobId) return job;
      }
    }
    for (final job in jobs) {
      if (job.siteName == site.siteName) return job;
    }
    return null;
  }

  /// 인맥 탭으로 — '인맥 N명 수락' 칩이 가리키는 사람들이 쌓인 곳.
  void _openContactsTab(WidgetRef ref) {
    final menus = homeMenusFor(ref.read(modeProvider));
    final index = menus.indexWhere((menu) => menu.id == 'contacts');
    if (index < 0) return;
    ref.read(navIndexProvider.notifier).select(index);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final placements = ref
        .watch(contractsProvider)
        .where((c) => c.siteId == site.id)
        .toList();

    // '오늘 투입'도 인력배치 화면과 **같은 계약**(contractsProvider)에서 셉니다.
    // — 현장의 정적 목업 숫자가 아니라 실제 배치된 인력 중 오늘 나오는 사람.
    final today = DateTime.now();
    final todayPlacements = placements
        .where(
          (c) =>
              !c.noShow &&
              c.days.any(
                (d) =>
                    d.year == today.year &&
                    d.month == today.month &&
                    d.day == today.day,
              ),
        )
        .toList();

    // 구인 — 누를 곳이 있는 칩만 그립니다.
    // '지원자 N명 대기'는 그 현장 공고의 **아직 정리되지 않은 지원**(지원·제안 보냄) 수입니다.
    final job = _linkedJob(ref.watch(jobBoardJobsProvider));
    final waiting = job == null
        ? 0
        : ref
              .watch(applicationsProvider)
              .where((a) => a.jobId == job.id && a.status.isOpen)
              .length;
    final onOpenApplicants = readOnly || job == null || waiting <= 0
        ? null
        : () => context.push('/jobs/${job.id}/applicants');
    final onOpenContacts = readOnly || site.acceptedContacts <= 0
        ? null
        : () => _openContactsTab(ref);

    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onToggle,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(width: AppSpacing.xs, color: _accent),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        site.siteName,
                        // 긴 현장명은 두 줄까지 줄바꿈하고 그 뒤는 말줄임 —
                        // 옆의 수정 아이콘·배지를 밀어내거나 잘리지 않게 합니다.
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall,
                      ),
                    ),
                    GestureDetector(
                      onTap: readOnly ? null : () => _openEditSheet(context, ref),
                      behavior: HitTestBehavior.opaque,
                      child: readOnly
                          ? const SizedBox.shrink()
                          : Tooltip(
                              message: '현장명 수정',
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.xxs),
                                child: Icon(
                                  Icons.edit_outlined,
                                  size: AppSpacing.iconMd,
                                  color: AppColors.gold,
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    OkChip(label: site.lifecycleBadge),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${DateFormat('M/d').format(site.startDate)}'
                  ' ~ ${DateFormat('M/d').format(site.endDate)}'
                  ' · (${site.elapsedDays}일/${site.totalDays}일)',
                  style: textTheme.bodySmall,
                ),
                // 현장명 수정 / 현장 삭제 — 접지 않아도 바로 보이는 자리.
                // (구름이 2차 검수 추가: 현장명 수정 버튼·현장 삭제 버튼 필요)
                if (!readOnly) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Row(
                    children: [
                      _CardActionButton(
                        key: const ValueKey('site-edit-button'),
                        icon: Icons.edit_outlined,
                        label: '현장명 수정',
                        onPressed: () => _openEditSheet(context, ref),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      _CardActionButton(
                        key: const ValueKey('site-delete-button'),
                        icon: Icons.delete_outline,
                        label: '현장 삭제',
                        color: AppColors.error,
                        onPressed: onDelete,
                      ),
                    ],
                  ),
                ],
                if (site.hasProcesses) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  _ProcessSummaryRow(processes: site.processes),
                ],
                if (placements.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    '배치 · ${placements.map((c) => '${c.workerName}'
                        '(${DateFormat('M/d').format(c.startDate)}'
                        '~${DateFormat('M/d').format(c.endDate)})').join(', ')}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall!.copyWith(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.fastOutSlowIn,
                  alignment: Alignment.topCenter,
                  clipBehavior: Clip.hardEdge,
                  child: expanded
                      ? _MiniDashboard(
                          site: site,
                          readOnly: readOnly,
                          onAddProcess: onAddProcess,
                          onDispatch: onDispatch,
                          onRequestPayment: onRequestPayment,
                          onOpenApplicants: onOpenApplicants,
                          onOpenContacts: onOpenContacts,
                          waitingApplicants: waiting,
                          todayPlacements: todayPlacements,
                          wonFormat: _won,
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 현장 카드의 작은 동작 버튼 — [현장명 수정] · [현장 삭제]
class _CardActionButton extends StatelessWidget {
  const _CardActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final tone = color ?? AppColors.textSecondary;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: AppSpacing.iconSm, color: tone),
      label: Text(
        label,
        style: textTheme.labelSmall!.copyWith(color: tone),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xxs,
        ),
        side: BorderSide(color: AppColors.divider),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

class _ProcessSummaryRow extends StatelessWidget {
  const _ProcessSummaryRow({required this.processes});

  final List<SiteProcessMock> processes;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final names = processes.map((p) => p.name).join(', ');
    return Text.rich(
      TextSpan(
        style: textTheme.labelSmall,
        children: [
          TextSpan(
            text: '공종',
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.gold,
              fontWeight: FontWeight.bold,
            ),
          ),
          TextSpan(text: ': $names'),
        ],
      ),
    );
  }
}

class _MiniDashboard extends StatelessWidget {
  const _MiniDashboard({
    required this.site,
    required this.onAddProcess,
    required this.onDispatch,
    required this.wonFormat,
    required this.waitingApplicants,
    this.todayPlacements = const [],
    this.onRequestPayment,
    this.onOpenApplicants,
    this.onOpenContacts,
    this.readOnly = false,
  });

  final EmployerSiteMock site;
  final bool readOnly;
  final VoidCallback onAddProcess;
  final VoidCallback onDispatch;
  final VoidCallback? onRequestPayment;

  /// 그 현장 공고의 대기 지원자 수 — 0이면 칩을 그리지 않습니다.
  final int waitingApplicants;

  /// 오늘 이 현장에 배치된 계약(인력) — '오늘 투입' 숫자의 유일한 재료.
  final List<ContractMock> todayPlacements;

  /// '지원자 N명 대기' → 지원자 관리 · '인맥 N명 수락' → 인맥 탭 (없으면 칩 숨김)
  final VoidCallback? onOpenApplicants;
  final VoidCallback? onOpenContacts;
  final NumberFormat wonFormat;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final spendRatio = site.budgetWon <= 0
        ? 0.0
        : (site.spentWon / site.budgetWon).clamp(0.0, 1.0);
    final todayLabel = DateFormat('MM.dd').format(DateTime.now());
    final inProgress = todayPlacements.isNotEmpty;
    final trade = todayPlacements.isNotEmpty
        ? todayPlacements.first.trade
        : (site.activeTrade.isEmpty ? '-' : site.activeTrade);
    final seniorToday = todayPlacements.where((c) => c.techTier == '기공').length;
    final midToday = todayPlacements.where((c) => c.techTier == '준공').length;
    final juniorToday = todayPlacements.where((c) => c.techTier == '초공').length;
    final unknownToday = todayPlacements
        .where((c) => !const {'기공', '준공', '초공'}.contains(c.techTier))
        .length;
    final headParts = [
      if (seniorToday > 0) '기공 $seniorToday',
      if (midToday > 0) '준공 $midToday',
      if (juniorToday > 0) '초공 $juniorToday',
      if (unknownToday > 0) '기술자 $unknownToday',
    ];
    final headLine = headParts.isEmpty ? '투입 없음' : headParts.join(' · ');

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(),
          const SizedBox(height: AppSpacing.sm),
          // 1. 액션 — 관리자 열람에서는 버튼을 숨긴다.
          if (!readOnly)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onAddProcess,
                    child: const Text('+ 공종 스케줄'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: ElevatedButton(
                    onPressed: site.hasProcesses ? onDispatch : null,
                    child: const Text('인력배치'),
                  ),
                ),
              ],
            ),
          // 입금 확인을 기다리는 현장 — 기술자에게 확인을 요청하는 자리.
          if (!readOnly &&
              site.awaitingPayment &&
              onRequestPayment != null) ...[
            const SizedBox(height: AppSpacing.xs),
            OutlinedButton.icon(
              onPressed: onRequestPayment,
              icon: const Icon(
                Icons.payments_outlined,
                size: AppSpacing.iconMd,
              ),
              label: const Text('입금 확인 요청'),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          // 2. 오늘 요약
          Text('오늘', style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _StatBox(
                  title: '오늘 투입',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trade,
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.hairline),
                      Text(headLine, style: textTheme.labelSmall),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _StatBox(
                  title: '진행',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${site.elapsedDays}/${site.totalDays}일',
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        inProgress ? '투입중' : '대기',
                        style: textTheme.labelSmall?.copyWith(
                          color: inProgress
                              ? AppColors.gold
                              : AppColors.textTertiary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          // 3. 인력·비용
          Text('인력 · 비용', style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          _StatBox(
            title: '총 투입 품수',
            child: site.totalManDaysPlanned <= 0
                ? Text('-', style: textTheme.labelSmall)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '합계 ${site.totalManDaysPlanned}품',
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        '기공 ${site.seniorManDaysActual}/${site.seniorManDaysPlanned}품'
                        ' · ${site.manDaysSharePercent(site.seniorManDaysPlanned)}%',
                        style: textTheme.labelSmall,
                      ),
                      Text(
                        '준공 ${site.midManDaysActual}/${site.midManDaysPlanned}품'
                        ' · ${site.manDaysSharePercent(site.midManDaysPlanned)}%',
                        style: textTheme.labelSmall,
                      ),
                      Text(
                        '초공 ${site.juniorManDaysActual}/${site.juniorManDaysPlanned}품'
                        ' · ${site.manDaysSharePercent(site.juniorManDaysPlanned)}%',
                        style: textTheme.labelSmall,
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: AppSpacing.xs),
          _StatBox(
            title: '노무비',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '지출 ${wonFormat.format(site.spentWon)} / '
                  '${site.budgetWon > 0 ? '예산 ${wonFormat.format(site.budgetWon)}' : '예산 미정'}',
                  style: textTheme.labelSmall,
                ),
                const SizedBox(height: AppSpacing.xxs),
                ClipRRect(
                  borderRadius: AppRadii.borderXs,
                  child: LinearProgressIndicator(
                    value: spendRatio,
                    minHeight: AppSpacing.xs,
                    backgroundColor: AppColors.navyOverlay,
                    color: AppColors.gold,
                  ),
                ),
                if (site.laborCostsByTrade.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  for (final row in site.laborCostsByTrade.take(3))
                    Text(
                      '${row.trade} ${wonFormat.format(row.won)}',
                      style: textTheme.labelSmall,
                    ),
                ],
                if (site.topTradeShares.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '비중 Top 3',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  _ShareStackBar(shares: site.topTradeShares),
                  const SizedBox(height: AppSpacing.xxs),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xxs,
                    children: [
                      for (final s in site.topTradeShares)
                        Text(
                          '${s.trade} ${s.percent}%',
                          style: textTheme.labelSmall,
                        ),
                      if (site.topTradeShares.fold<int>(
                            0,
                            (a, e) => a + e.percent,
                          ) <
                          100)
                        Text(
                          '기타 ${100 - site.topTradeShares.fold<int>(0, (a, e) => a + e.percent)}%',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (site.hasProcesses) ...[
            const SizedBox(height: AppSpacing.xl),
            // 4. 공종 일정표
            Text('공종 일정표 · ${site.totalDays}일', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            _ProcessGantt(site: site),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xxs,
              children: [
                for (var i = 0; i < site.processes.length; i++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: AppSpacing.statusDot,
                        height: AppSpacing.statusDot,
                        decoration: BoxDecoration(
                          color: SiteColorPalette.forProcess(
                            site.processes[i].name,
                            orderIndex: i,
                            colorOverrideArgb:
                                site.processes[i].colorOverrideArgb,
                          ),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xxs),
                      Text(
                        '${site.processes[i].name} '
                        '${DateFormat('MM.dd').format(site.processes[i].startDate)}'
                        '-${DateFormat('MM.dd').format(site.processes[i].endDate)}',
                        style: textTheme.labelSmall,
                      ),
                    ],
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: AppSpacing.hairline,
                      height: AppSpacing.iconSm,
                      color: AppColors.textPrimary,
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    Text(
                      '오늘 ($todayLabel)',
                      style: textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            // 5. 투입 확인
            Text('공종별 인원 투입 확인', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                for (var i = 0; i < site.processes.length; i++)
                  _ProcessConfirmChip(
                    key: ValueKey<String>(
                      'process-confirm-${site.processes[i].name}',
                    ),
                    name: site.processes[i].name,
                    confirmed: site.confirmedProcessNames.contains(
                      site.processes[i].name,
                    ),
                    color: SiteColorPalette.forProcess(
                      site.processes[i].name,
                      orderIndex: i,
                      colorOverrideArgb: site.processes[i].colorOverrideArgb,
                    ),
                    // 공종별 투입 인원은 인력배치 화면에서 봅니다.
                    onTap: readOnly ? null : onDispatch,
                  ),
              ],
            ),
          ],
          // 6. 구인 (부가) — 누를 곳이 있는 칩만 남깁니다.
          if (onOpenApplicants != null || onOpenContacts != null) ...[
            const SizedBox(height: AppSpacing.xl),
            Text(
              '구인',
              style: textTheme.titleSmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              children: [
                if (onOpenApplicants != null)
                  OkChip(
                    key: const ValueKey<String>('site-applicants-chip'),
                    label: '지원자 $waitingApplicants명 대기',
                    onTap: onOpenApplicants,
                  ),
                if (onOpenContacts != null)
                  OkChip(
                    key: const ValueKey<String>('site-contacts-chip'),
                    label: '인맥 ${site.acceptedContacts}명 수락',
                    onTap: onOpenContacts,
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          // 7. 현장 일지 — 날짜별 메모 한 줄 (스펙 2.1.1)
          _WorkLogSection(site: site, readOnly: readOnly),
        ],
      ),
    );
  }
}

/// 현장 일지 — 날짜별 메모 한 줄, v1은 텍스트만 (`project_work_logs`)
class _WorkLogSection extends ConsumerStatefulWidget {
  const _WorkLogSection({required this.site, required this.readOnly});

  final EmployerSiteMock site;
  final bool readOnly;

  @override
  ConsumerState<_WorkLogSection> createState() => _WorkLogSectionState();
}

class _WorkLogSectionState extends ConsumerState<_WorkLogSection> {
  final _controller = TextEditingController();
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _add() {
    ref
        .read(workLogsProvider.notifier)
        .add(siteId: widget.site.id, date: _date, memo: _controller.text);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final logs = ref.watch(workLogsProvider);
    final rows = logs.where((l) => l.siteId == widget.site.id).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('현장 일지', style: textTheme.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        if (rows.isEmpty)
          Text(
            '아직 적어 둔 메모가 없습니다.',
            style: textTheme.labelSmall!.copyWith(
              color: AppColors.textTertiary,
            ),
          )
        else
          for (final log in rows.take(5))
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
              child: Text(
                '${DateFormat('M/d').format(log.date)} · ${log.memo}',
                style: textTheme.labelSmall,
              ),
            ),
        if (!widget.readOnly) ...[
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              OutlinedButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: widget.site.startDate.subtract(
                      const Duration(days: 30),
                    ),
                    lastDate: widget.site.endDate.add(const Duration(days: 90)),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                ),
                child: Text(DateFormat('M/d').format(_date)),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: TextField(
                  controller: _controller,
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: '한 줄 메모',
                  ),
                  onSubmitted: (_) => _add(),
                ),
              ),
              IconButton(
                onPressed: _add,
                icon: const Icon(Icons.add_circle_outline),
                color: AppColors.gold,
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.navyElevated,
        borderRadius: AppRadii.borderSm,
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          child,
        ],
      ),
    );
  }
}

class _ProcessGantt extends StatelessWidget {
  const _ProcessGantt({required this.site});

  final EmployerSiteMock site;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final span = site.totalDays.clamp(1, 9999);
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    final siteStart = DateTime(
      site.startDate.year,
      site.startDate.month,
      site.startDate.day,
    );
    final todayOffset = todayOnly.difference(siteStart).inDays;
    final todayRatio = (todayOffset / span).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              DateFormat('yyyy.MM.dd').format(site.startDate),
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            Text(
              DateFormat('yyyy.MM.dd').format(site.endDate),
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        SizedBox(
          height: AppSpacing.xl,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.navyOverlay,
                        borderRadius: AppRadii.borderXs,
                      ),
                    ),
                  ),
                  for (var i = 0; i < site.processes.length; i++)
                    _ganttBar(
                      width: w,
                      span: span,
                      siteStart: siteStart,
                      process: site.processes[i],
                      orderIndex: i,
                    ),
                  Positioned(
                    left: (w * todayRatio) - AppSpacing.hairline,
                    top: 0,
                    bottom: 0,
                    child: Container(
                      width: AppSpacing.hairline * 2,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _ganttBar({
    required double width,
    required int span,
    required DateTime siteStart,
    required SiteProcessMock process,
    required int orderIndex,
  }) {
    final pStart = DateTime(
      process.startDate.year,
      process.startDate.month,
      process.startDate.day,
    );
    final pEnd = DateTime(
      process.endDate.year,
      process.endDate.month,
      process.endDate.day,
    );
    final startOff = pStart.difference(siteStart).inDays.clamp(0, span);
    final endOff = pEnd.difference(siteStart).inDays.clamp(0, span - 1) + 1;
    final left = width * (startOff / span);
    final barW = width * ((endOff - startOff).clamp(1, span) / span);

    return Positioned(
      left: left,
      width: barW,
      top: AppSpacing.sm,
      height: AppSpacing.sm,
      child: Container(
        decoration: BoxDecoration(
          color: SiteColorPalette.forProcess(
            process.name,
            orderIndex: orderIndex,
            colorOverrideArgb: process.colorOverrideArgb,
          ),
          borderRadius: AppRadii.borderXs,
        ),
      ),
    );
  }
}

class _ProcessConfirmChip extends StatelessWidget {
  const _ProcessConfirmChip({
    super.key,
    required this.name,
    required this.confirmed,
    required this.color,
    this.onTap,
  });

  final String name;
  final bool confirmed;
  final Color color;

  /// 누르면 그 현장의 인력배치 화면 — 공종별 투입 인원을 그 자리에서 봅니다.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final chip = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: confirmed
            ? color.withValues(alpha: 0.25)
            : AppColors.chipBackground,
        borderRadius: AppRadii.borderSm,
        border: Border.all(color: confirmed ? color : AppColors.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            confirmed ? Icons.check_box : Icons.check_box_outline_blank,
            size: AppSpacing.iconMd,
            color: confirmed ? color : AppColors.textTertiary,
          ),
          const SizedBox(width: AppSpacing.xxs),
          Text(name, style: textTheme.labelMedium),
          if (onTap != null) ...[
            const SizedBox(width: AppSpacing.n3),
            Icon(
              Icons.chevron_right_rounded,
              size: AppSpacing.iconMd,
              color: AppColors.textTertiary,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return chip;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: chip,
    );
  }
}

class _ShareStackBar extends StatelessWidget {
  const _ShareStackBar({required this.shares});

  final List<({String trade, int percent})> shares;

  @override
  Widget build(BuildContext context) {
    final used = shares.fold<int>(0, (a, e) => a + e.percent);
    final other = (100 - used).clamp(0, 100);

    return ClipRRect(
      borderRadius: AppRadii.borderXs,
      child: SizedBox(
        height: AppSpacing.md,
        child: Row(
          children: [
            for (final s in shares)
              if (s.percent > 0)
                Expanded(
                  flex: s.percent,
                  child: ColoredBox(color: AppColors.colorForProcess(s.trade)),
                ),
            if (other > 0)
              Expanded(
                flex: other,
                child: ColoredBox(color: AppColors.disabled),
              ),
          ],
        ),
      ),
    );
  }
}
