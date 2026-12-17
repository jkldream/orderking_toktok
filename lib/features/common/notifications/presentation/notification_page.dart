import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/common/notifications/application/notification_time.dart';
import 'package:order_king/features/worker/dashboard/application/worker_schedule_notifier.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/providers/nav_provider.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';

/// 공지 & 알림 — 종을 누르면 열리는 목록.
///
/// - 위: '안 읽음 N건' + '모두 읽음'
/// - 오늘 / 이전으로 나눠 최근 것이 위로
/// - 안 읽은 것은 굵게 + 점
/// - 항목을 누르면 읽음 처리하고 [AppNotification.targetRoute]의 화면으로 갑니다.
///   (팀 → 기술자 팀 탭, 입금 확인 → 스케줄, 채용 제안 → 일감)
///
/// 알림을 만드는 일은 없습니다. 만들기는 [NotificationCenter.emit] 한 곳만.
class NotificationPage extends ConsumerWidget {
  const NotificationPage({super.key});

  /// 항목을 누르면 — 읽음 처리 후 그 화면으로.
  ///
  /// 메뉴는 경로가 아니라 [HomeShell]의 PageView라서, 아래 탭을 고르는 것과
  /// 같은 방법([navIndexProvider])으로 옮깁니다. 팀은 기술자 모드에만 있으므로
  /// 필요하면 모드까지 바꿔 줍니다.
  void _openTarget(
    BuildContext context,
    WidgetRef ref,
    NotificationCenter center,
    AppNotification notification,
  ) {
    center.markRead(notification.id);

    final route = notification.targetRoute;
    final path = notification.targetPath;
    final navNotifier = ref.read(navIndexProvider.notifier);
    final modeNotifier = ref.read(modeProvider.notifier);
    final currentMode = ref.read(modeProvider);
    final router = GoRouter.of(context);

    // 기술자 '내 스케줄'의 그 날짜 — 메뉴(탭)를 옮기고 그 날을 골라 둡니다.
    // (업체가 '입금 확인 요청'을 보내면 `/worker/schedule?date=2026-12-18`이 옵니다)
    if (path.startsWith(_workerSchedulePath)) {
      _openWorkerSchedule(context, ref, path);
      return;
    }

    // 메뉴보다 깊은 화면(내 지원 현황·지원자 관리) — 알림 목록 **위로** 그 화면을 엽니다.
    // (목록을 닫고 같은 순간에 열면 새 화면이 입력을 받지 못합니다. 뒤로 가면 알림 목록)
    if (path.isNotEmpty) {
      final targetMode = path.startsWith('/jobs/my-applications')
          ? AppMode.worker
          : path.startsWith('/jobs/')
          ? AppMode.order
          : currentMode;
      if (targetMode != currentMode) modeNotifier.setMode(targetMode);
      router.push(path);
      return;
    }

    Navigator.of(context).maybePop();

    if (route.isEmpty) return;

    // 팀은 기술자 모드에만 있는 메뉴입니다.
    final targetMode = route == 'team' ? AppMode.worker : currentMode;
    final menus = homeMenusFor(targetMode);
    final index = menus.indexWhere((menu) => menu.id == route);
    if (index < 0) return;

    if (targetMode == currentMode) {
      navNotifier.select(index);
      return;
    }

    // 모드를 바꾸면 홈이 '보던 자리'를 따라 옮기므로, 그다음 프레임에 고릅니다.
    modeNotifier.setMode(targetMode);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => navNotifier.select(index),
    );
  }

  /// 기술자 '내 스케줄'로 가리키는 알림 경로 — 날짜가 함께 옵니다.
  static const String _workerSchedulePath = '/worker/schedule';

  /// 알림 목록을 닫고 기술자 모드의 '내 스케줄' 그 날짜를 펼칩니다.
  void _openWorkerSchedule(BuildContext context, WidgetRef ref, String path) {
    final raw = Uri.tryParse(path)?.queryParameters['date'];
    final day = raw == null ? null : DateTime.tryParse(raw);

    Navigator.of(context).maybePop();

    final modeNotifier = ref.read(modeProvider.notifier);
    final navNotifier = ref.read(navIndexProvider.notifier);
    final currentMode = ref.read(modeProvider);

    void selectDay() {
      if (day != null) {
        ref.read(workerScheduleProvider.notifier).selectDate(day);
      }
      final menus = homeMenusFor(AppMode.worker);
      final index = menus.indexWhere((menu) => menu.id == 'schedule');
      if (index >= 0) navNotifier.select(index);
    }

    if (currentMode == AppMode.worker) {
      selectDay();
      return;
    }
    // 모드를 바꾸면 홈이 '보던 자리'를 따라 옮기므로, 그다음 프레임에 고릅니다.
    modeNotifier.setMode(AppMode.worker);
    WidgetsBinding.instance.addPostFrameCallback((_) => selectDay());
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final center = ref.watch(notificationCenterProvider);
    final isWorker = ref.watch(modeProvider) == AppMode.worker;
    // 업체 화면에는 업체 알림만, 기술자 화면에는 기술자 알림만 (추가 검수 12).
    final items = center.itemsFor(isWorker: isWorker);
    final unread = center.unreadCountFor(isWorker: isWorker);
    final textTheme = Theme.of(context).textTheme;

    if (items.isEmpty) {
      return OkEmptyState(
        message: '새 알림이 없습니다',
        hint: isWorker
            ? '지원·채용·팀 정산·입금 확인 소식이 오면 여기에 쌓입니다.'
            : '지원·제안·입금 확인 소식이 오면 여기에 쌓입니다.',
        icon: Icons.notifications_none_rounded,
      );
    }

    final now = DateTime.now();
    final todayItems = items
        .where((n) => isToday(n.createdAt, now: now))
        .toList();
    final pastItems = items
        .where((n) => !isToday(n.createdAt, now: now))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            0,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '안 읽음 $unread건',
                style: textTheme.labelMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: unread > 0
                      ? AppColors.gold
                      : AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: unread > 0 ? center.markAllRead : null,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.gold,
                  minimumSize: const Size(0, 40),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  '모두 읽음',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            children: [
              if (todayItems.isNotEmpty) ...[
                _sectionLabel(context, '오늘'),
                for (final n in todayItems)
                  _notificationTile(context, ref, center, n, now),
              ],
              if (pastItems.isNotEmpty) ...[
                _sectionLabel(context, '이전'),
                for (final n in pastItems)
                  _notificationTile(context, ref, center, n, now),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionLabel(BuildContext context, String label) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.sm,
        bottom: AppSpacing.xs,
        left: AppSpacing.xxs,
      ),
      child: Text(
        label,
        style: textTheme.labelSmall!.copyWith(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _notificationTile(
    BuildContext context,
    WidgetRef ref,
    NotificationCenter center,
    AppNotification notification,
    DateTime now,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final unread = !notification.read;
    final accent = _kindColor(notification.kind);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Material(
        color: unread ? AppColors.navyElevated : AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        child: InkWell(
          borderRadius: AppRadii.borderMd,
          onTap: () => _openTarget(context, ref, center, notification),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              borderRadius: AppRadii.borderMd,
              border: Border.all(
                color: unread
                    ? accent.withValues(alpha: 0.45)
                    : AppColors.divider,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: AppSpacing.xl,
                  height: AppSpacing.xl,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _kindIcon(notification.kind),
                    size: AppSpacing.iconMd,
                    color: accent,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              notification.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall!.copyWith(
                                fontWeight: unread
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: unread
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                          if (unread) ...[
                            const SizedBox(width: AppSpacing.xxs),
                            Container(
                              width: AppSpacing.xs,
                              height: AppSpacing.xs,
                              margin: const EdgeInsets.only(
                                top: AppSpacing.xxs,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.gold,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(notification.body, style: textTheme.bodySmall),
                      const SizedBox(height: AppSpacing.xxs),
                      Row(
                        children: [
                          Text(
                            relativeTimeLabel(notification.createdAt, now: now),
                            style: textTheme.labelSmall!.copyWith(
                              color: AppColors.textTertiary,
                            ),
                          ),
                          if (notification.actionLabel != null) ...[
                            const Spacer(),
                            Text(
                              notification.actionLabel!,
                              style: textTheme.labelSmall!.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _kindIcon(AlertKind kind) => switch (kind) {
    AlertKind.teamInvite => Icons.person_add_alt_1_rounded,
    AlertKind.hireOffer => Icons.work_outline_rounded,
    AlertKind.applicationReceived => Icons.assignment_ind_outlined,
    AlertKind.applicationHired => Icons.task_alt_rounded,
    AlertKind.applicationRejected => Icons.work_off_outlined,
    AlertKind.offerSent => Icons.outbox_rounded,
    AlertKind.offerReceived => Icons.how_to_reg_rounded,
    AlertKind.offerAccepted => Icons.handshake_outlined,
    AlertKind.offerDeclined => Icons.person_remove_outlined,
    AlertKind.offerClosed => Icons.block_rounded,
    AlertKind.paymentConfirm => Icons.payments_outlined,
    AlertKind.settlementConfirm => Icons.receipt_long_outlined,
    AlertKind.system => Icons.campaign_outlined,
  };

  Color _kindColor(AlertKind kind) => switch (kind) {
    AlertKind.teamInvite => AppColors.info,
    AlertKind.hireOffer => AppColors.gold,
    AlertKind.applicationReceived => AppColors.info,
    AlertKind.applicationHired => AppColors.success,
    AlertKind.applicationRejected => AppColors.error,
    AlertKind.offerSent => AppColors.info,
    AlertKind.offerReceived => AppColors.gold,
    AlertKind.offerAccepted => AppColors.success,
    AlertKind.offerDeclined => AppColors.textSecondary,
    AlertKind.offerClosed => AppColors.textSecondary,
    AlertKind.paymentConfirm => AppColors.success,
    AlertKind.settlementConfirm => AppColors.info,
    AlertKind.system => AppColors.textSecondary,
  };
}
