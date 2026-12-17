import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_month_calendar.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_site_card.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/first_run_guide_card.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/site_add_sheet.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/process_palette_panel.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/site_delete_confirm_sheet.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/site_quick_add_bar.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';

/// 업체 모드 첫 탭 — 스케줄(캘린더 + 현장 카드)
class EmployerCalendarPage extends ConsumerWidget {
  const EmployerCalendarPage({super.key, this.readOnly = false});

  /// 관리자 열람용 — 추가/수정/삭제 버튼을 숨깁니다.
  final bool readOnly;

  /// 현장 삭제 — 진행 중인 계약이 있으면 막고, 열린 공고는 남는다고 알립니다.
  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    EmployerSiteMock site,
  ) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // 오늘이나 그 뒤까지 배치된 계약 = 진행 중 (지난 계약은 기록으로 남겨도 삭제 가능)
    final activeWorkers = ref
        .read(contractsProvider)
        .where((c) => c.siteId == site.id && !c.endDate.isBefore(today))
        .map((c) => c.workerName)
        .toSet()
        .toList();
    final openJobs = ref
        .read(jobBoardJobsProvider)
        .where(
          (j) =>
              j.status == JobPostStatus.open &&
              (j.id == site.jobId || j.siteName == site.siteName),
        )
        .map((j) => '${j.siteName} ${j.tradeName} ${j.round}차')
        .toList();

    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SiteDeleteConfirmSheet(
        siteName: site.siteName,
        blockingWorkers: activeWorkers,
        openJobs: openJobs,
      ),
    );
    if (ok != true || !context.mounted) return;
    ref.read(employerSitesProvider.notifier).deleteSite(site.id);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('삭제됨: ${site.siteName}')));
  }

  /// 같은 이름의 현장이 이미 있을 때 한 번 더 묻는 경고창.
  /// 그대로 추가하면 true. (없으면 묻지 않고 true)
  Future<bool> _confirmDuplicateSite(
    BuildContext context,
    WidgetRef ref,
    String name,
  ) async {
    if (!ref.read(employerSitesProvider).hasSiteNamed(name)) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('같은 이름의 현장이 있습니다'),
        content: Text(
          '"$name" 현장이 이미 등록되어 있습니다.\n'
          '같은 이름으로 새 현장을 또 추가할까요?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            key: const Key('duplicate-site-add'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('그래도 추가'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  /// 달력 아래 간편 추가 — 중복 현장명이면 확인한 뒤 팔레트를 엽니다.
  Future<void> _onQuickAdd(
    BuildContext context,
    WidgetRef ref,
    String name,
  ) async {
    final proceed = await _confirmDuplicateSite(context, ref, name);
    if (!proceed || !context.mounted) return;
    ref.read(employerSitesProvider.notifier).beginNewSiteDraft(name);
  }

  /// 빈 상태의 [현장 등록] — 이름 한 줄을 받아 현장을 만듭니다.
  /// (평소에는 달력 아래 간편 추가 줄로 바로 넣습니다)
  Future<void> _addSite(BuildContext context, WidgetRef ref) async {
    final name = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => const SiteAddSheet(),
    );
    if (name == null || !context.mounted) return;
    final proceed = await _confirmDuplicateSite(context, ref, name);
    if (!proceed || !context.mounted) return;
    ref.read(employerSitesProvider.notifier).addSite(name);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('현장을 등록했습니다: $name')));
  }

  /// 입금 확인을 기다리는 현장 — 기술자에게 확인을 요청하고 알림을 남깁니다.
  ///
  /// 요청은 **그 현장 계약에 적힙니다**(paymentRequestedAt) — 기술자 날짜 카드에
  /// '업체가 확인을 요청했습니다'로 보이고, 알림을 누르면 **기술자 모드의 그 날짜**로
  /// 갑니다. 아직 확인이 안 된 날이 있으면 그 첫 날을 가리킵니다.
  /// (같은 현장을 다시 눌러도 알림은 한 줄만 남습니다)
  void _requestPayment(
    BuildContext context,
    WidgetRef ref,
    EmployerSiteMock site,
  ) {
    final contracts = ref
        .read(contractsProvider)
        .where((c) => c.siteId == site.id)
        .toList();
    final unpaidDays = [
      for (final contract in contracts) ...contract.unpaidDays,
    ]..sort();
    final day = unpaidDays.isEmpty ? site.endDate : unpaidDays.first;

    ref.read(contractsProvider.notifier).markPaymentRequested(site.id);

    final created = ref
        .read(notificationCenterProvider.notifier)
        .emit(
          id: 'payment-request-${site.id}',
          kind: AlertKind.paymentConfirm,
          title: '${site.siteName} 입금 확인 요청',
          body: contracts.isEmpty
              ? '입금 확인을 요청했습니다 · 기술자 확인을 기다립니다'
              : '${day.month}/${day.day} 입금 확인을 요청했습니다 · 기술자 확인을 기다립니다',
          targetRoute: 'schedule',
          targetPath: contracts.isEmpty
              ? ''
              : '/worker/schedule?date=${_dayParam(day)}',
          actionLabel: contracts.isEmpty ? '스케줄 보기' : '입금 확인하러 가기',
          // 요청을 받는 쪽은 **기술자** — 업체 알림함에는 쌓지 않습니다.
          audience: AlertAudience.worker,
        );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          created == null ? '이미 입금 확인을 요청했습니다.' : '입금 확인 요청을 보냈습니다.',
        ),
      ),
    );
  }

  /// 알림에 실어 보내는 날짜 — `/worker/schedule?date=2026-12-18`
  static String _dayParam(DateTime day) =>
      '${day.year}-${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  /// 팔레트 [완료] — 새 현장은 첫날~마지막 날로 확정, 기존 현장은 공종 스케줄 저장.
  void _completePalette(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(employerSitesProvider.notifier);
    final session = ref.read(employerSitesProvider).processSession;
    if (session == null) return;

    // 날짜를 하나도 칠하지 않았으면 오늘 날짜로 저장하지 않고 막습니다.
    if (session.isNewSite && session.paintedDrafts.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('달력에서 날짜를 먼저 칠해 주세요.')));
      return;
    }

    if (session.isNewSite) {
      final site = notifier.finishNewSiteDraft();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            site == null
                ? '현장을 만들지 못했습니다.'
                : '${site.siteName} · ${site.startDate.month}/${site.startDate.day}'
                      '~${site.endDate.month}/${site.endDate.day} 공사 기간으로 확정했습니다.',
          ),
        ),
      );
    } else {
      notifier.saveProcessSchedule();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('공종 스케줄이 확정되었습니다.')));
    }
  }

  /// 시뮬레이션 → [구인공고] — 인원·일당을 그대로 넘겨 등록 폼을 엽니다.
  void _openJobPost(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(employerSitesProvider.notifier);
    final session = ref.read(employerSitesProvider).processSession;
    if (session == null) return;

    if (session.isNewSite && session.paintedDrafts.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('달력에서 날짜를 먼저 칠해 주세요.')));
      return;
    }

    // 공고로 넘기기 전에도 같은 필수값을 봅니다 (인원이 비면 공고도 올릴 수 없습니다).
    final blocking = session.blockingLabels;
    if (blocking.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('상세 설정을 채워 주세요: ${blocking.join(' · ')}'),
        ),
      );
      return;
    }

    EmployerSiteMock? site;
    if (session.isNewSite) {
      site = notifier.finishNewSiteDraft();
    } else {
      notifier.saveProcessSchedule();
      site = ref.read(employerSitesProvider).siteById(session.siteId);
    }
    if (site == null) return;

    final process = site.processes.isEmpty ? null : site.processes.first;
    ref.read(jobRegistrationPrefillProvider.notifier).state = JobPrefillData(
      siteId: site.id,
      siteName: site.siteName,
      trade: process?.name ?? site.activeTrade,
      startDate: site.startDate,
      endDate: site.endDate,
      senior: process?.seniorHeadcount ?? 0,
      mid: process?.midHeadcount ?? 0,
      junior: process?.juniorHeadcount ?? 0,
      seniorWageWon: process?.seniorWageWon ?? 250000,
      midWageWon: process?.midWageWon ?? 200000,
      juniorWageWon: process?.juniorWageWon ?? 150000,
    );
    context.push('/jobs/register');
  }

  /// 팔레트 [취소] — 작성한 내용이 있으면 확인창을 거쳐 취소합니다.
  Future<void> _onCancelPalette(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(employerSitesProvider.notifier);
    final session = ref.read(employerSitesProvider).processSession;
    if (session == null) return;
    final hasWork =
        session.paintedDrafts.isNotEmpty || session.drafts.isNotEmpty;
    if (!hasWork) {
      notifier.exitProcessSchedule();
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('작성 취소'),
        content: const Text('작성 중인 내용을 취소할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('계속 작성'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('취소하기'),
          ),
        ],
      ),
    );
    if (ok == true) notifier.exitProcessSchedule();
  }

  /// 달력 아래 현장 색 범례에서 현장 이름을 누르면 —
  /// 그 현장의 날짜(이 달 안)로 이동해 현장 카드를 펼칩니다.
  /// 그래야 어느 날짜를 골라야 그 현장 카드(수정·삭제)가 보이는지 헤매지 않습니다.
  void _onSelectSite(BuildContext context, WidgetRef ref, String siteId) {
    final state = ref.read(employerSitesProvider);
    final site = state.siteById(siteId);
    if (site == null) return;
    final notifier = ref.read(employerSitesProvider.notifier);
    final monthStart = DateTime(
      state.focusedMonth.year,
      state.focusedMonth.month,
      1,
    );
    final monthEnd = DateTime(
      state.focusedMonth.year,
      state.focusedMonth.month + 1,
      0,
    );
    final day = site.startDate.isBefore(monthStart)
        ? monthStart
        : (site.startDate.isAfter(monthEnd) ? monthEnd : site.startDate);
    notifier.selectDate(day);
    notifier.toggleExpanded(siteId);
  }

  /// 공종을 고르지 않은 채 달력 날짜를 누르면 안내를 띄웁니다.
  void _onSelectDate(BuildContext context, WidgetRef ref, DateTime day) {
    final session = ref.read(employerSitesProvider).processSession;
    if (session != null && session.activeProcessName == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('먼저 아래에서 공종을 선택해 주세요.')));
      return;
    }
    ref.read(employerSitesProvider.notifier).selectDate(day);
  }

  void _onPaintDrag(BuildContext context, WidgetRef ref, DateTime day) {
    final session = ref.read(employerSitesProvider).processSession;
    if (session != null && session.activeProcessName == null) return;
    ref.read(employerSitesProvider.notifier).paintDayAdd(day);
  }

  /// 이미 칠한 날에서 드래그를 시작하면 그 날들을 지웁니다.
  void _onPaintErase(BuildContext context, WidgetRef ref, DateTime day) {
    final session = ref.read(employerSitesProvider).processSession;
    if (session != null && session.activeProcessName == null) return;
    ref.read(employerSitesProvider.notifier).paintDayRemove(day);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(employerSitesProvider);
    final notifier = ref.read(employerSitesProvider.notifier);
    final textTheme = Theme.of(context).textTheme;
    final session = state.processSession;
    final exceptionDays = ref.watch(
      poomLedgerProvider.select((s) => s.changedDayKeys),
    );

    final weekday = const [
      '월',
      '화',
      '수',
      '목',
      '금',
      '토',
      '일',
    ][state.selectedDate.weekday - 1];
    final dayLabel =
        '${state.selectedDate.month}월 ${state.selectedDate.day}일 ($weekday)';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            children: [
              // 첫 실행 안내 — 한 번만 뜨고, [알겠습니다]로 닫습니다.
              if (!readOnly) const FirstRunGuideCard(),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: EmployerMonthCalendar(
                  focusedMonth: state.focusedMonth,
                  selectedDate: state.selectedDate,
                  sites: state.calendarSites,
                  exceptionDays: exceptionDays,
                  processPaint: session == null
                      ? null
                      : ProcessPaintOverlay(
                          drafts: session.drafts,
                          activeProcessName: session.activeProcessName,
                        ),
                  onSelectDate: (day) => _onSelectDate(context, ref, day),
                  onShiftMonth: notifier.shiftMonth,
                  onSelectSite: (siteId) =>
                      _onSelectSite(context, ref, siteId),
                  onPaintDrag: session == null
                      ? null
                      : (day) => _onPaintDrag(context, ref, day),
                  onPaintErase: session == null
                      ? null
                      : (day) => _onPaintErase(context, ref, day),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              // 현장 추가 직후에는 **아래 영역만** 공종 팔레트로 바뀝니다.
              if (session != null)
                ProcessPalettePanel(
                  session: session,
                  onSelectTrade: notifier.selectProcessToPaint,
                  onDetailChanged:
                      ({
                        required processName,
                        senior,
                        mid,
                        junior,
                        seniorWageWon,
                        midWageWon,
                        juniorWageWon,
                        materialCostWon,
                      }) => notifier.updateDraftDetail(
                        processName: processName,
                        senior: senior,
                        mid: mid,
                        junior: junior,
                        seniorWageWon: seniorWageWon,
                        midWageWon: midWageWon,
                        juniorWageWon: juniorWageWon,
                        materialCostWon: materialCostWon,
                      ),
                  onApplyPreset: notifier.applyPresetTrades,
                  onSavePreset: (name) {
                    final trades = session.paintedDrafts
                        .map((d) => d.name)
                        .toList();
                    ref
                        .read(tradePresetsProvider.notifier)
                        .save(name: name, trades: trades);
                  },
                  onComplete: () => _completePalette(context, ref),
                  onCancel: () => _onCancelPalette(context, ref),
                  onOpenJobPost: () => _openJobPost(context, ref),
                )
              else ...[
                if (!readOnly)
                  SiteQuickAddBar(
                    onAdd: (name) => _onQuickAdd(context, ref, name),
                  ),
                const SizedBox(height: AppSpacing.md),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: Text('$dayLabel 현장', style: textTheme.titleSmall),
                ),
                const SizedBox(height: AppSpacing.xs),
                // 현장이 하나도 없을 때 — 빈 화면 대신 안내 + [현장 등록]
                if (state.sites.isEmpty)
                  OkEmptyState(
                    message: '등록된 현장이 없습니다.',
                    hint:
                        '현장을 등록하면 달력에 막대로 서고,\n'
                        '공종별 인력과 노임이 그 위에서 계산됩니다.',
                    icon: Icons.apartment_rounded,
                    actionLabel: readOnly ? null : '현장 등록',
                    onAction: readOnly ? null : () => _addSite(context, ref),
                  )
                else if (state.sitesOnSelectedDay.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      '이 날짜에 등록된 현장이 없습니다.',
                      style: textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  ...state.sitesOnSelectedDay.map(
                    (site) => EmployerSiteCard(
                      site: site,
                      readOnly: readOnly,
                      expanded: state.expandedSiteId == site.id,
                      onToggle: () => notifier.toggleExpanded(site.id),
                      onAddProcess: () =>
                          context.push('/order/schedule/process/${site.id}'),
                      onDispatch: () =>
                          context.push('/order/schedule/dispatch/${site.id}'),
                      onRequestPayment: readOnly
                          ? null
                          : () => _requestPayment(context, ref, site),
                      onUpdate:
                          ({
                            required siteName,
                            required address,
                            required clientName,
                            required clientPhone,
                          }) {
                            notifier.updateSiteDetails(
                              siteId: site.id,
                              siteName: siteName,
                              address: address,
                              clientName: clientName,
                              clientPhone: clientPhone,
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('현장 정보가 수정되었습니다.')),
                            );
                          },
                      onColorChange: (index) =>
                          notifier.setSiteColor(site.id, index),
                      onDelete: () => _confirmDelete(context, ref, site),
                      onCloseSite: () {
                        notifier.closeSite(site.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('${site.siteName} 현장을 마감했습니다.'),
                          ),
                        );
                      },
                      onReopenSite: () {
                        notifier.reopenSite(site.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('마감을 취소했습니다.')),
                        );
                      },
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
