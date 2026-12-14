import 'package:flutter/material.dart';
import 'package:order_king/features/my/presentation/my_page.dart';
import 'package:order_king/shared/widgets/ok_page_scaffold.dart';

/// 업체 모드 My — 공통 [MyPage]를 그대로 씁니다. (모드에 따라 문구만 달라집니다)
class EmployerMyPage extends StatelessWidget {
  const EmployerMyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const OkPageScaffold(body: MyPage());
  }
}
