import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_month_calendar.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_site_card.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/site_delete_confirm_sheet.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/site_quick_add_bar.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/shared/models/ui_models.dart';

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
              if (state.sitesOnSelectedDay.isEmpty)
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
