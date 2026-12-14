import 'package:flutter/material.dart';
import 'package:order_king/shared/widgets/app_header.dart';

/// 일반 화면용 페이지 프레임.
///
/// 상단바([AppHeader]) + 본문만 감싸 주면 됩니다.
/// 등록·로그인처럼 헤더가 필요 없으면 이 위젯을 쓰지 말고 [Scaffold]만 쓰면 됩니다.
class OkPageScaffold extends StatelessWidget {
  const OkPageScaffold({
    super.key,
    required this.body,
    this.floatingActionButton,
    this.showModeSwitcher = true,
    this.showNotification = true,
    this.showSettings = true,
    this.onBrandTap,
  });

  final Widget body;
  final Widget? floatingActionButton;
  final bool showModeSwitcher;
  final bool showNotification;
  final bool showSettings;
  final VoidCallback? onBrandTap;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppHeader(
            showModeSwitcher: showModeSwitcher,
            showNotification: showNotification,
            showSettings: showSettings,
            onBrandTap: onBrandTap,
          ),
          Expanded(child: body),
        ],
      ),
      floatingActionButton: floatingActionButton,
    );
  }
}
