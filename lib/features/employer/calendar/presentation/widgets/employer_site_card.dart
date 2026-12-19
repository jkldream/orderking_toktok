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
import 'package:order_king/features/employer/calendar/application/employer_site_contracts.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/site_edit_bottom_sheet.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/providers/nav_provider.dart';
import 'package:order_king/shared/widgets/ok_chip.dart';

/// 현장 카드·상세가 함께 쓰는 **한 벌의 숫자** — 품수·노무비·진행률.
///
/// 목업의 고정 숫자(`elapsedDays`·`spentWon`·`*ManDaysActual`)를 쓰지 않고
/// 날짜·공종 계획·계약·품수 장부에서 다시 셉니다. 그래야 현장 카드·인력배치·
/// 달력이 같은 값을 보여 줍니다 (구름이 검수: 품수·진행률·비용 불일치).
class SiteMetrics {
  const SiteMetrics({
    required this.today,
    required this.phase,
    required this.elapsedDays,
    required this.remainingDays,
    required this.progressPercent,
    required this.plannedLaborWon,
    required this.plannedMaterialWon,
    required this.actualLaborWon,
    required this.plannedPoom,
    required this.actualPoom,
    required this.plannedPoomByGrade,
    required this.actualPoomByGrade,
  });

  factory SiteMetrics.of({
    required EmployerSiteMock site,
    required List<ContractMock> contracts,
    required PoomLedgerNotifier poom,
    required DateTime today,
  }) {
    final day = DateTime(today.year, today.month, today.day);
    double actualPoomOfGrade(String grade) {
      var total = 0.0;
      for (final contract in contracts) {
        if (contract.techTier != grade) continue;
        for (final workDay in contract.days) {
          if (workDay.isAfter(day)) continue;
          total += poom.poomFor(contract, workDay);
        }
      }
      return total;
    }

    var actualLabor = 0;
    for (final contract in contracts) {
      for (final workDay in contract.days) {
        if (workDay.isAfter(day)) continue;
        actualLabor += (poom.poomFor(contract, workDay) * contract.dailyWage)
            .round();
      }
    }

    final plannedByGrade = <String, int>{
      for (final grade in ['기공', '준공', '초공']) grade: site.plannedPoomOf(grade),
    };
    final actualByGrade = <String, double>{
      for (final grade in ['기공', '준공', '초공']) grade: actualPoomOfGrade(grade),
    };

    return SiteMetrics(
      today: day,
      phase: site.phaseOn(day),
      elapsedDays: site.elapsedDaysOn(day),
      remainingDays: site.remainingDaysOn(day),
      progressPercent: site.progressPercentOn(day),
      plannedLaborWon: site.plannedLaborWon,
      plannedMaterialWon: site.plannedMaterialWon,
      actualLaborWon: actualLabor,
      plannedPoom: plannedByGrade.values.fold<int>(0, (a, b) => a + b),
      actualPoom: actualByGrade.values.fold<double>(0, (a, b) => a + b),
      plannedPoomByGrade: plannedByGrade,
      actualPoomByGrade: actualByGrade,
    );
  }

  final DateTime today;
  final SitePhase phase;
  final int elapsedDays;
  final int remainingDays;
  final int progressPercent;

  /// 계획 인건비 (공종별 인원 × 일당 × 일수)
  final int plannedLaborWon;

  /// 계획 자재비
  final int plannedMaterialWon;

  /// 실집행 노무비 — **오늘까지** 일한 계약의 품수 × 일당
  final int actualLaborWon;

  /// 계획 품수 합
  final int plannedPoom;

  /// 실적 품수 합 (오늘까지)
  final double actualPoom;

  final Map<String, int> plannedPoomByGrade;
  final Map<String, double> actualPoomByGrade;

  /// 예산 = 계획 인건비 + 자재비
  int get budgetWon => plannedLaborWon + plannedMaterialWon;
}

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
    this.onCloseSite,
    this.onReopenSite,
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

  /// [현장 마감] / [마감 취소] — 편집 시트 안에서 부릅니다 (추가 검수 7·13).
  final VoidCallback? onCloseSite;
  final VoidCallback? onReopenSite;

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
          // 마감·마감 취소도 **편집 시트 안**에서 — 카드 겉면을 깔끔히 (추가 검수 13)
          onToggleClosed: () {
            Navigator.of(sheetContext).pop();
            if (site.isClosed) {
              onReopenSite?.call();
            } else {
              onCloseSite?.call();
            }
          },
        );
      },
    );
  }

  /// 배치 줄에 찍을 이름 — 개인 계약은 이름, **팀원 배치(비공개 계약)는 이름이
  /// 비공개(스펙 3.3)** 라 등급으로 구분합니다(예: `기공 팀원`).
  /// (2026-12-19 구름이 검수 3 — 봉담 카드처럼 팀 배치만 있는 현장은 날짜만 나열됐습니다)
  static String _placementName(ContractMock c) {
    final name = c.workerName.trim();
    if (name.isNotEmpty) return name;
    final tier = c.techTier.trim();
    return tier.isEmpty ? '팀원' : '$tier 팀원';
  }

  /// 배치 줄 문구 — 같은 이름·같은 기간이 겹치면 `기공 팀원 2명(12/16~12/21)`처럼 묶습니다.
  static String _placementSummary(List<ContractMock> placements) {
    final groups = <(String, DateTime, DateTime), int>{};
    for (final c in placements) {
      final key = (_placementName(c), c.startDate, c.endDate);
      groups.update(key, (v) => v + 1, ifAbsent: () => 1);
    }
    return groups.entries
        .map((e) {
          final (name, start, end) = e.key;
          // 팀원 배치는 등급만 보이므로 1명이어도 인원을 붙입니다 — `기공 팀원 2명`,
          // `준공 팀원 1명` (2026-12-19 조민2 검수 5). 개인 계약은 이름이 곧 한 사람이라
          // 1명일 때는 이름만, 2명 이상 묶일 때만 인원을 붙입니다.
          final teamLabel = name.endsWith('팀원');
          final count = (e.value > 1 || teamLabel) ? ' ${e.value}명' : '';
          return '$name$count(${DateFormat('M/d').format(start)}'
              '~${DateFormat('M/d').format(end)})';
        })
        .join(', ');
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
    // 개인 계약 + **팀원 배치(비공개 계약)** — 인력배치·체킹 표와 같은 묶음이라
    // 계획/실적 품수·오늘 투입이 화면마다 어긋나지 않습니다 (검수 5).
    final placements = ref
        .watch(employerSiteContractsProvider(site.id))
        .toList();

    // '오늘 투입'도 인력배치 화면과 **같은 계약**(contractsProvider)에서 셉니다.
    // — 현장의 정적 목업 숫자가 아니라 실제 배치된 인력 중 오늘 나오는 사람.
    final poomState = ref.watch(poomLedgerProvider.notifier);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final metrics = SiteMetrics.of(
      site: site,
      contracts: placements,
      poom: poomState,
      today: today,
    );
    // 업체가 입금 확인을 기다리는 현장 — 계약의 정산 단계로 판단하고,
    // 저장된 표시(awaitingPayment)도 함께 봅니다. (목업 현장 중 정산 대기로 표시된 곳)
    final awaitingPayment =
        site.awaitingPayment ||
        placements.any(
          (c) => c.settlementOn(today) == ContractSettlement.paymentDue,
        );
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
    // '지원자 N명 대기'는 그 현장 공고의 지원자 수 계산 하나만 씁니다 (지원자 수 불일치 수정).
    final job = _linkedJob(ref.watch(jobBoardJobsProvider));
    final counts = job == null
        ? JobApplicantCounts.empty
        : ref.watch(applicationsProvider.notifier).countsForJob(job.id);
    final onOpenApplicants = readOnly || job == null || counts.total <= 0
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
        // 2026-12-19 구름이 검수 2 — 카드(제목 포함)를 누르면 **인력배치 페이지**로 갑니다.
        // 상세 펼치기/접기는 오른쪽의 화살표 버튼(`site-expand-toggle`)으로 합니다.
        onTap: onDispatch,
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
                      key: const ValueKey('site-edit-button'),
                      onTap: readOnly
                          ? null
                          : () => _openEditSheet(context, ref),
                      behavior: HitTestBehavior.opaque,
                      child: readOnly
                          ? const SizedBox.shrink()
                          : Tooltip(
                              message: '현장 정보 수정 · 삭제 · 마감',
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
                    OkChip(label: site.statusLabelOn(today)),
                    // 상세 펼치기/접기 — 카드 탭은 인력배치로 가므로 여기서 엽니다.
                    IconButton(
                      key: const ValueKey('site-expand-toggle'),
                      tooltip: expanded ? '상세 접기' : '상세 펼치기',
                      onPressed: onToggle,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: AppSpacing.xl,
                        minHeight: AppSpacing.xl,
                      ),
                      icon: Icon(
                        expanded
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: AppSpacing.iconMd,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${DateFormat('M/d').format(site.startDate)}'
                  ' ~ ${DateFormat('M/d').format(site.endDate)}'
                  ' · (${metrics.elapsedDays}일/${site.totalDays}일)',
                  style: textTheme.bodySmall,
                ),
                if (site.hasProcesses) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  _ProcessSummaryRow(processes: site.processes),
                  const SizedBox(height: AppSpacing.hairline),
                  // 인력배치에서 저장한 인원·일당을 아코디언 박스에 간략히 (검수 15)
                  _DispatchSummaryRow(site: site),
                ],
                if (placements.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    '배치 · ${_placementSummary(placements)}',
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
                          metrics: metrics,
                          readOnly: readOnly,
                          awaitingPayment: awaitingPayment,
                          onAddProcess: onAddProcess,
                          onDispatch: onDispatch,
                          onRequestPayment: onRequestPayment,
                          onOpenApplicants: onOpenApplicants,
                          onOpenContacts: onOpenContacts,
                          waitingApplicants: counts.total,
                          waitingOnly: counts.waiting,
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

/// 인력배치 요약 한 줄 — 등급별 인원과 일당 (아코디언 박스 간략 표시, 검수 15).
///
/// 인력배치 페이지에서 인원·일당을 고치면 이 줄도 같은 값으로 바뀝니다.
class _DispatchSummaryRow extends StatelessWidget {
  const _DispatchSummaryRow({required this.site});

  final EmployerSiteMock site;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final parts = <String>[];
    for (final grade in const ['기공', '준공', '초공']) {
      var headcount = 0;
      var wage = 0;
      for (final p in site.processes) {
        final h = switch (grade) {
          '기공' => p.seniorHeadcount,
          '준공' => p.midHeadcount,
          _ => p.juniorHeadcount,
        };
        final w = switch (grade) {
          '기공' => p.seniorWageWon,
          '준공' => p.midWageWon,
          _ => p.juniorWageWon,
        };
        if (h > 0) {
          headcount += h;
          if (w > wage) wage = w;
        }
      }
      if (headcount > 0) {
        parts.add('$grade $headcount명 ${(wage / 10000).round()}만');
      }
    }
    if (parts.isEmpty) return const SizedBox.shrink();
    // 2026-12-19 재검수(조민2 참고) — 360px에서 `초` / `공 1명 20만`처럼 단어 중간에
    // 줄이 바뀌지 않도록, 각 등급 항목을 **하나의 Text**로 묶어 Wrap 자식으로 둡니다.
    // 줄바꿈은 항목과 항목 사이에서만 일어납니다.
    return Wrap(
      key: const ValueKey('site-dispatch-summary'),
      spacing: AppSpacing.xxs,
      runSpacing: 0,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          '인력배치 합계(전체 공종)',
          style: textTheme.labelSmall?.copyWith(
            color: AppColors.gold,
            fontWeight: FontWeight.bold,
          ),
        ),
        for (var i = 0; i < parts.length; i++)
          Text(
            i == 0 ? ': ${parts[i]}' : '· ${parts[i]}',
            style: textTheme.labelSmall,
            softWrap: false,
          ),
      ],
    );
  }
}

class _MiniDashboard extends StatelessWidget {
  const _MiniDashboard({
    required this.site,
    required this.metrics,
    required this.onAddProcess,
    required this.onDispatch,
    required this.wonFormat,
    required this.waitingApplicants,
    required this.waitingOnly,
    this.todayPlacements = const [],
    this.onRequestPayment,
    this.onOpenApplicants,
    this.onOpenContacts,
    this.awaitingPayment = false,
    this.readOnly = false,
  });

  final EmployerSiteMock site;

  /// 카드·상세·인력배치가 같은 값을 쓰도록 한 곳에서 센 숫자 (품수·노무비·진행률)
  final SiteMetrics metrics;

  /// 입금 확인을 기다리는 날이 있는 현장인가 — 계약의 정산 단계로 계산합니다.
  final bool awaitingPayment;
  final bool readOnly;
  final VoidCallback onAddProcess;
  final VoidCallback onDispatch;
  final VoidCallback? onRequestPayment;

  /// 그 현장 공고의 지원자 수 — 0이면 칩을 그리지 않습니다.
  final int waitingApplicants;

  /// 그중 아직 답을 기다리는 수 (지원·제안 보냄)
  final int waitingOnly;

  /// 오늘 이 현장에 배치된 계약(인력) — '오늘 투입' 숫자의 유일한 재료.
  final List<ContractMock> todayPlacements;

  /// '지원자 N명 대기' → 지원자 관리 · '인맥 N명 수락' → 인맥 탭 (없으면 칩 숨김)
  final VoidCallback? onOpenApplicants;
  final VoidCallback? onOpenContacts;
  final NumberFormat wonFormat;

  static String _poom(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  static int _share(double actual, int planned) {
    if (planned <= 0) return 0;
    final percent = (actual / planned * 100).round();
    return percent > 100 ? 100 : percent;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final budget = metrics.budgetWon;
    final spendRatio = budget <= 0
        ? 0.0
        : (metrics.actualLaborWon / budget).clamp(0.0, 1.0);
    final todayLabel = DateFormat('MM.dd').format(metrics.today);
    final inProgress = metrics.phase == SitePhase.inProgress;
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
      if (unknownToday > 0) '워커 $unknownToday',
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
          if (!readOnly && awaitingPayment && onRequestPayment != null) ...[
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
          // 2. 오늘 요약 — 카드의 숫자는 이 현장 **전체 공종 합계**입니다
          // (공종 하나만 보는 인력배치 화면과 기준이 다르므로 제목에 밝힙니다 — 검수 4).
          Text('오늘 · 전체 공종 합계', style: textTheme.titleSmall),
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
                        '${metrics.elapsedDays}/${site.totalDays}일',
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        '${metrics.phase.label} · ${metrics.progressPercent}%',
                        style: textTheme.labelSmall?.copyWith(
                          color: inProgress
                              ? AppColors.gold
                              : (metrics.phase == SitePhase.ended ||
                                        metrics.phase == SitePhase.closed
                                    ? AppColors.success
                                    : AppColors.textTertiary),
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
            child: metrics.plannedPoom <= 0
                ? Text(
                    '공종 상세 설정에서 필요 인원을 넣으면 계획 품수가 잡힙니다.',
                    style: textTheme.labelSmall,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '계획 ${metrics.plannedPoom}품 · '
                        '실적 ${_poom(metrics.actualPoom)}품',
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      for (final grade in ['기공', '준공', '초공'])
                        Text(
                          '$grade ${_poom(metrics.actualPoomByGrade[grade] ?? 0)}/'
                          '${metrics.plannedPoomByGrade[grade] ?? 0}품'
                          ' · ${_share(metrics.actualPoomByGrade[grade] ?? 0, metrics.plannedPoomByGrade[grade] ?? 0)}%',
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
                  '실집행 ${wonFormat.format(metrics.actualLaborWon)} / '
                  '${budget > 0 ? '예산 ${wonFormat.format(budget)}' : '예산 미정'}',
                  style: textTheme.labelSmall,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '계획 인건비 ${wonFormat.format(metrics.plannedLaborWon)}'
                  ' + 자재비 ${wonFormat.format(metrics.plannedMaterialWon)}',
                  style: textTheme.labelSmall!.copyWith(
                    color: AppColors.textSecondary,
                  ),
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
                  Text(
                    '공종별 계획 인건비',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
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
                    label: waitingOnly > 0
                        ? '지원자 $waitingApplicants명 · 대기 $waitingOnly'
                        : '지원자 $waitingApplicants명',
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
