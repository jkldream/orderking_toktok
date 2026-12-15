import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/start/application/start_gate_provider.dart';
import 'package:order_king/features/start/presentation/start_page.dart';

/// 앱의 입구 — 시작 화면을 지나갔는지에 따라 [child](홈) 또는 [StartPage]를 그립니다.
///
/// 화면 구조를 크게 바꾸지 않으려고 라우터 대신 이 자리에서만 갈라 줍니다.
/// (홈 안의 이동·알림에서 화면 열기는 지금 그대로 동작합니다)
class StartGate extends ConsumerWidget {
  const StartGate({super.key, required this.child});

  /// 시작 화면을 지난 뒤에 보여 줄 화면 (홈)
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(startGateProvider);

    return switch (status) {
      StartGateStatus.loading => const _StartSplash(),
      StartGateStatus.start => const StartPage(),
      StartGateStatus.home => child,
    };
  }
}

/// 저장된 값을 읽는 아주 짧은 동안 — 흰 화면 대신 앱 배경만 깔아 둡니다.
class _StartSplash extends StatelessWidget {
  const _StartSplash();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.darkNavy,
      child: const Center(
        child: SizedBox(
          width: AppSpacing.lg,
          height: AppSpacing.lg,
          child: CircularProgressIndicator(strokeWidth: AppSpacing.hairline),
        ),
      ),
    );
  }
}
