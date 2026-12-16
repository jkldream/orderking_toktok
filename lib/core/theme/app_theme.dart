import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';

/// 오더킹 테마 — 밝게/어둡게 두 벌.
/// 색은 모두 [OkPalette] 한 곳에서 오고, 페이지는 [AppColors]로 읽습니다.
abstract final class AppTheme {
  static ThemeData get light => of(OkPalette.light);

  static ThemeData get dark => of(OkPalette.dark);

  static ThemeData of(OkPalette p) {
    final baseText = _textTheme(p);

    final scheme = p.isDark
        ? ColorScheme.dark(
            primary: p.gold,
            onPrimary: p.textOnGold,
            secondary: p.goldMuted,
            onSecondary: p.textOnGold,
            tertiary: p.info,
            onTertiary: p.textPrimary,
            surface: p.surface,
            onSurface: p.textPrimary,
            error: p.error,
            onError: p.textPrimary,
            outline: p.divider,
          )
        : ColorScheme.light(
            primary: p.gold,
            onPrimary: p.textOnGold,
            secondary: p.goldMuted,
            onSecondary: p.textOnGold,
            tertiary: p.info,
            onTertiary: p.textPrimary,
            surface: p.surface,
            onSurface: p.textPrimary,
            error: p.error,
            onError: p.textOnGold,
            outline: p.divider,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: p.isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: p.bg,
      colorScheme: scheme,
      textTheme: baseText,
      primaryTextTheme: baseText,
      dividerTheme: DividerThemeData(color: p.divider, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: p.bg,
        foregroundColor: p.textPrimary,
        elevation: 0,
        titleTextStyle: baseText.titleLarge,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: p.gold,
        unselectedLabelColor: p.textSecondary,
        indicatorColor: p.gold,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.gold,
        foregroundColor: p.textOnGold,
        elevation: 4,
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.borderMd,
          side: BorderSide(color: p.divider),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.chipBg,
        selectedColor: p.gold,
        disabledColor: p.disabled,
        labelStyle: baseText.labelMedium!.copyWith(color: p.textPrimary),
        secondaryLabelStyle: baseText.labelMedium!.copyWith(
          color: p.textOnGold,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: AppRadii.borderPill),
        side: BorderSide.none,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.elevated,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: AppRadii.borderSm,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadii.borderSm,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadii.borderSm,
          borderSide: BorderSide(color: p.gold, width: 1.5),
        ),
        hintStyle: baseText.bodyMedium!.copyWith(color: p.textTertiary),
        labelStyle: baseText.bodyMedium!.copyWith(color: p.textSecondary),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.gold,
          foregroundColor: p.textOnGold,
          disabledBackgroundColor: p.disabled,
          disabledForegroundColor: p.disabledText,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: AppRadii.borderSm),
          textStyle: baseText.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        // 테두리도 상태를 따라갑니다. 금색으로 고정하면 누를 수 없는 단추가
        // 누를 수 있는 것처럼 보입니다. (지원자 관리의 '제안' 등)
        // styleFrom 의 side 는 상태와 상관없는 한 가지 테두리로 굳으므로
        // copyWith 로 상태별 테두리를 넣습니다.
        style:
            OutlinedButton.styleFrom(
              foregroundColor: p.gold,
              disabledForegroundColor: p.disabledText,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: AppRadii.borderSm),
              textStyle: baseText.labelLarge,
            ).copyWith(
              side: WidgetStateBorderSide.resolveWith(
                (states) => BorderSide(
                  color: states.contains(WidgetState.disabled)
                      ? p.disabled
                      : p.gold,
                ),
              ),
            ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.gold,
          disabledForegroundColor: p.disabledText,
          textStyle: baseText.labelLarge,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        modalBackgroundColor: p.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.elevated,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
        titleTextStyle: baseText.titleMedium,
        contentTextStyle: baseText.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.overlay,
        contentTextStyle: baseText.bodyMedium!.copyWith(color: p.textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.borderSm),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.textSecondary,
        textColor: p.textPrimary,
        titleTextStyle: baseText.titleSmall,
        subtitleTextStyle: baseText.bodySmall,
      ),
      iconTheme: IconThemeData(color: p.textSecondary),
      badgeTheme: BadgeThemeData(
        backgroundColor: p.error,
        textColor: p.textPrimary,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.goldSoft,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final on = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12.5,
            fontWeight: on ? FontWeight.w700 : FontWeight.w500,
            color: on ? p.gold : p.textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final on = states.contains(WidgetState.selected);
          return IconThemeData(size: 25, color: on ? p.gold : p.textSecondary);
        }),
      ),
    );
  }

  /// 앱 전용 텍스트 스케일
  static TextTheme _textTheme(OkPalette p) {
    final base = TextStyle(
      fontFamily: null,
      color: p.textPrimary,
      decoration: TextDecoration.none,
    );

    return TextTheme(
      displaySmall: base.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.25,
        color: p.gold,
      ),
      headlineMedium: base.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 1.3,
      ),
      headlineSmall: base.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ),
      titleLarge: base.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: p.gold,
      ),
      titleMedium: base.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      titleSmall: base.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      bodyLarge: base.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.45,
      ),
      bodyMedium: base.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: p.textSecondary,
      ),
      bodySmall: base.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: p.textTertiary,
      ),
      labelLarge: base.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.2,
      ),
      labelMedium: base.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.2,
      ),
      labelSmall: base.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.2,
        color: p.textTertiary,
      ),
    );
  }
}
