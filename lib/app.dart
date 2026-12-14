import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/router/app_router.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/shared/providers/theme_mode_provider.dart';

class OrderKingApp extends ConsumerWidget {
  const OrderKingApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'Order King',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.of(OkPalette.light),
      darkTheme: AppTheme.of(OkPalette.dark),
      themeMode: themeMode,
      themeAnimationDuration: Duration.zero,
      routerConfig: router,
      builder: (context, child) {
        // 실제로 그려질 밝기에 맞춰 색 토큰을 맞춥니다.
        // (페이지들은 AppColors로 색을 읽으므로, 여기서 한 번 정해 둡니다)
        final isDark = Theme.of(context).brightness == Brightness.dark;
        AppColors.use(isDark ? OkPalette.dark : OkPalette.light);

        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            // 야외 가독성 — 어두운 화면에서는 글자를 조금 키웁니다.
            textScaler: TextScaler.linear(isDark ? 1.05 : 1.0),
          ),
          child: KeyedSubtree(
            key: ValueKey<bool>(isDark),
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}
