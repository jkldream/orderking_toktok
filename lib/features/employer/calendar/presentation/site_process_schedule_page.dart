import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_month_calendar.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/process_schedule_panel.dart';

/// 공종 스케줄 전체화면 — 상단 뒤로가기만 (인력배치와 동일 패턴)
class SiteProcessSchedulePage extends ConsumerStatefulWidget {
  const SiteProcessSchedulePage({super.key, required this.siteId});

  final String siteId;

  @override
  ConsumerState<SiteProcessSchedulePage> createState() =>
      _SiteProcessSchedulePageState();
}

class _SiteProcessSchedulePageState
    extends ConsumerState<SiteProcessSchedulePage> {
  String _spaceFilter = '전체';
  var _entered = false;
  var _confirmed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(employerSitesProvider.notifier)
          .enterProcessSchedule(widget.siteId);
      setState(() => _entered = true);
    });
  }

  Future<void> _pickColor(String processName) async {
    final picked = await showModalBottomSheet<Color>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('공종 색상 선택', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final c in AppColors.processColorSwatches)
                      InkWell(
                        onTap: () => Navigator.pop(context, c),
                        child: Container(
                          width: AppSpacing.xl,
                          height: AppSpacing.xl,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.textPrimary),
                          ),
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
    final notifier = ref.read(employerSitesProvider.notifier);
    notifier.selectProcessToPaint(processName);
    notifier.setProcessColor(processName, picked.toARGB32());
  }

  /// 공종 폼 저장 — 지금 칠한 공종(이름·시작/끝·색)을 그 현장에 적어 둡니다.
  ///
  /// 확정과 달리 화면에 남아 이어서 칠할 수 있고, 저장한 공종은 현장 카드의
  /// 공종 일정표와 달력 막대에 그대로 보입니다.
  /// (전에는 '추후 연동됩니다' 스낵바만 띄우고 아무것도 저장하지 않았습니다)
  void _onSaveProcessForm() {
    final saved = ref.read(employerSitesProvider.notifier).saveProcessForm();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved == 0
              ? '저장할 공종이 없습니다 · 달력에 먼저 공종을 칠해 주세요.'
              : '공종 폼을 저장했습니다 · 공종 $saved개',
        ),
      ),
    );
  }

  void _onConfirm() {
    _confirmed = true;
    ref.read(employerSitesProvider.notifier).saveProcessSchedule();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('공종 스케줄이 확정되었습니다.')));
    Navigator.of(context).maybePop();
  }

  void _exitIfNeeded() {
    if (_confirmed) return;
    final session = ref.read(employerSitesProvider).processSession;
    if (session != null && session.siteId == widget.siteId) {
      ref.read(employerSitesProvider.notifier).exitProcessSchedule();
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(employerSitesProvider);
    final notifier = ref.read(employerSitesProvider.notifier);
    final session = state.processSession;
    final site = state.siteById(widget.siteId);

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _exitIfNeeded();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xxs,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () {
                        ref
                            .read(employerSitesProvider.notifier)
                            .clearActiveProcess();
                        Navigator.of(context).maybePop();
                      },
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: notifier.clearActiveProcess,
                        behavior: HitTestBehavior.opaque,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('공종 스케줄', style: textTheme.titleLarge),
                            Text(
                              site?.siteName ?? session?.siteName ?? '',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (!_entered ||
                  session == null ||
                  session.siteId != widget.siteId)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                Expanded(
                  child: GestureDetector(
                    onTap: notifier.clearActiveProcess,
                    behavior: HitTestBehavior.deferToChild,
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                          ),
                          child: EmployerMonthCalendar(
                            focusedMonth: state.focusedMonth,
                            selectedDate: state.selectedDate,
                            sites: state.calendarSites,
                            processPaint: ProcessPaintOverlay(
                              drafts: session.drafts,
                              activeProcessName: session.activeProcessName,
                            ),
                            onSelectDate: notifier.selectDate,
                            onShiftMonth: notifier.shiftMonth,
                            onPaintDrag: notifier.paintDayAdd,
                            onPaintErase: notifier.paintDayRemove,
                            onOutsidePaintTap: notifier.clearActiveProcess,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        ProcessSchedulePanel(
                          session: session,
                          spaceFilter: _spaceFilter,
                          onSpaceFilterChanged: (v) =>
                              setState(() => _spaceFilter = v),
                          onSelectProcess: notifier.selectProcessToPaint,
                          onLongPressProcess: _pickColor,
                          onSaveForm: _onSaveProcessForm,
                          onConfirm: _onConfirm,
                          onDismissActive: notifier.clearActiveProcess,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
