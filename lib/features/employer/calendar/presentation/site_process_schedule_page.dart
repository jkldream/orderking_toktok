import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_month_calendar.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/process_schedule_panel.dart';

/// 공정 스케줄 전체화면 — 상단 뒤로가기만 (인력배치와 동일 패턴)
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
                Text(
                  '공정 색상 선택',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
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

  /// 추후 로직: 선택된 공정과 공정별 날수를 공간별(주거/상업/전체) 폼 양식으로 저장.
  /// 매번 처음부터 스케줄을 만들지 않도록, 사용자가 저장한 날수 형태 템플릿으로 재사용한다.
  void _onSaveProcessForm() {
    // TODO(process-form): 선택 공정 + 공정별 dayKeys 개수(날수)를
    // 현재 공간 필터(전체/주거공간/상업공간) 키로 로컬·서버에 저장하는 로직 구현.
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('공정 폼 저장은 추후 연동됩니다.'),
      ),
    );
  }

  void _onConfirm() {
    _confirmed = true;
    ref.read(employerSitesProvider.notifier).saveProcessSchedule();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('공정 스케줄이 확정되었습니다.')),
    );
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
                            Text('공정 스케줄', style: textTheme.titleLarge),
                            Text(
                              site?.siteName ?? session?.siteName ?? '',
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
