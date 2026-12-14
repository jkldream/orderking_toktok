import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/shared/widgets/placeholder_page.dart';

class ApplicantManagementPage extends ConsumerWidget {
  const ApplicantManagementPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const PlaceholderPage(
      title: '구인관리',
      description: '지원자 체결 제의, 입금확인, 인맥 평판 일괄 관리.\n정산 라이프사이클의 원스톱 대시보드입니다.',
      icon: Icons.manage_accounts_outlined,
    );
  }
}
