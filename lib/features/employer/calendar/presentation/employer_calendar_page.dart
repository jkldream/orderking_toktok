import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_month_calendar.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_site_card.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/first_run_guide_card.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/site_add_sheet.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/site_delete_confirm_sheet.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/site_quick_add_bar.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';

/// 업체 모드 첫 탭 — 스케줄(캘린더 + 현장 카드)
class EmployerCalendarPage extends ConsumerWidget {
  const EmployerCalendarPage({super.key, this.readOnly = false});

  /// 관리자 열람용 — 추가/수정/삭제 버튼을 숨깁니다.
  final bool readOnly;

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    String siteId,
    String siteName,
  ) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SiteDeleteConfirmSheet(siteName: siteName),
    );
    if (ok != true || !context.mounted) return;
    ref.read(employerSitesProvider.notifier).deleteSite(siteId);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('삭제됨: $siteName')),
    );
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
    ref.read(employerSitesProvider.notifier).addSite(name);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('현장을 등록했습니다: $name')),
    );
  }

  /// 입금 확인을 기다리는 현장 — 기술자에게 확인을 요청하고 알림을 남깁니다.
  /// (같은 현장을 다시 눌러도 알림은 한 줄만 남습니다)
  void _requestPayment(
    BuildContext context,
    WidgetRef ref,
    EmployerSiteMock site,
  ) {
    final created = ref.read(notificationCenterProvider.notifier).emit(
          id: 'payment-request-${site.id}',
          kind: AlertKind.paymentConfirm,
          title: '${site.siteName} 입금 확인 요청',
          body: '입금 확인을 요청했습니다 · 기술자 확인을 기다립니다',
          targetRoute: 'schedule',
          actionLabel: '스케줄 보기',
        );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          created == null ? '이미 입금 확인을 요청했습니다.' : '입금 확인 요청을 보냈습니다.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(employerSitesProvider);
    final notifier = ref.read(employerSitesProvider.notifier);
    final textTheme = Theme.of(context).textTheme;

    final weekday = const ['월', '화', '수', '목', '금', '토', '일']
        [state.selectedDate.weekday - 1];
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
                  sites: state.sites,
                  onSelectDate: notifier.selectDate,
                  onShiftMonth: notifier.shiftMonth,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (!readOnly) SiteQuickAddBar(onAdd: notifier.addSite),
              const SizedBox(height: AppSpacing.md),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Text(
                  '$dayLabel 현장',
                  style: textTheme.titleSmall,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              // 현장이 하나도 없을 때 — 빈 화면 대신 안내 + [현장 등록]
              if (state.sites.isEmpty)
                SizedBox(
                  height: AppSpacing.xxl * 3 + AppSpacing.lg,
                  child: OkEmptyState(
                    message: '등록된 현장이 없습니다.',
                    hint: '현장을 등록하면 달력에 막대로 서고,\n'
                        '공정별 인력과 노임이 그 위에서 계산됩니다.',
                    icon: Icons.apartment_rounded,
                    actionLabel: readOnly ? null : '현장 등록',
                    onAction: readOnly ? null : () => _addSite(context, ref),
                  ),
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
                    onUpdate: ({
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
                    onDelete: () => _confirmDelete(
                      context,
                      ref,
                      site.id,
                      site.siteName,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
