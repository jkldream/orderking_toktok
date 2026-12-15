import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/constants/app_font_sizes.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/common/notifications/presentation/notification_page.dart';
import 'package:order_king/features/settings/presentation/settings_page.dart';
import 'package:order_king/shared/providers/mode_provider.dart';

/// 오더킹 통합 상단바.
///
/// - 왼쪽: 브랜드 (누르면 첫 메뉴로)
/// - 오른쪽: 업체/기술자 전환, 알림, 설정
/// - 메뉴 이동은 아래 탭바와 스와이프가 담당하므로 여기에는 탭 줄이 없습니다.
class AppHeader extends ConsumerWidget {
  const AppHeader({
    super.key,
    this.showModeSwitcher = true,
    this.showNotification = true,
    this.showSettings = true,
    this.onBrandTap,
    this.onBack,
  });

  /// false면 모드 토글 숨김 (특수 화면용)
  final bool showModeSwitcher;

  /// false면 알림 종 숨김
  final bool showNotification;

  /// false면 설정 톱니 숨김
  final bool showSettings;

  /// 브랜드를 눌렀을 때 (기본: 첫 메뉴로)
  final VoidCallback? onBrandTap;

  /// 있으면 브랜드 자리에 뒤로가기 화살표를 둡니다.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(modeProvider);
    final textTheme = Theme.of(context).textTheme;
    final badgeCount = ref.watch(notificationBadgeCountProvider);

    return Material(
      color: AppColors.darkNavy,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xs,
            AppSpacing.xs,
            AppSpacing.sm,
            AppSpacing.xs,
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              // 폰 폭(360dp)에서도 넘치지 않게 — 좁으면 브랜드 글자를 접습니다.
              final compact = box.maxWidth < 420;
              final iconSize = compact ? 40.0 : 44.0;

              return Row(
                children: [
                  if (onBack != null)
                    IconButton(
                      tooltip: '뒤로',
                      onPressed: onBack,
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: AppColors.textPrimary,
                    ),
                  Expanded(
                    child: GestureDetector(
                      onTap: onBrandTap,
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: AppColors.gold,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.grid_view_rounded,
                                size: 15,
                                color: AppColors.textOnGold,
                              ),
                            ),
                            if (!compact) ...[
                              const SizedBox(width: AppSpacing.xs),
                              Flexible(
                                child: Text(
                                  '오더킹',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.titleLarge!.copyWith(
                                    fontSize: AppFontSizes.brand,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (showModeSwitcher)
                    ModeSwitcher(
                      current: mode,
                      onChanged: (next) =>
                          ref.read(modeProvider.notifier).setMode(next),
                    ),
                  if (showNotification) ...[
                    const SizedBox(width: AppSpacing.xxs),
                    IconButton(
                      tooltip: '공지&알림',
                      style: IconButton.styleFrom(
                        minimumSize: Size(iconSize, iconSize),
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => Scaffold(
                            appBar: AppBar(title: const Text('공지 & 알림')),
                            body: const NotificationPage(),
                          ),
                        ),
                      ),
                      icon: Badge(
                        isLabelVisible: badgeCount > 0,
                        label: Text('$badgeCount'),
                        child: const Icon(Icons.notifications_outlined),
                      ),
                    ),
                  ],
                  if (showSettings)
                    IconButton(
                      tooltip: '설정',
                      style: IconButton.styleFrom(
                        minimumSize: Size(iconSize, iconSize),
                        padding: EdgeInsets.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const SettingsPage()),
                      ),
                      icon: const Icon(Icons.settings_outlined),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// 업체 / 기술자 모드 토글
class ModeSwitcher extends ConsumerWidget {
  const ModeSwitcher({
    super.key,
    required this.current,
    required this.onChanged,
  });

  final AppMode current;
  final ValueChanged<AppMode> onChanged;

  static const _visibleModes = [AppMode.order, AppMode.worker];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = current == AppMode.worker ? AppMode.worker : AppMode.order;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.n3),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderPill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: _visibleModes.map((mode) {
          final isOn = mode == active;
          return GestureDetector(
            onTap: () => onChanged(mode),
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.n10,
                vertical: AppSpacing.n6,
              ),
              decoration: BoxDecoration(
                color: isOn ? AppColors.gold : Colors.transparent,
                borderRadius: AppRadii.borderPill,
              ),
              child: Text(
                mode.label,
                style: Theme.of(context).textTheme.labelMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: isOn ? AppColors.textOnGold : AppColors.textSecondary,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
