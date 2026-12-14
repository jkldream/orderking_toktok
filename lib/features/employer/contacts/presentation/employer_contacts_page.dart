import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/shared/widgets/placeholder_page.dart';

class EmployerContactsPage extends ConsumerWidget {
  const EmployerContactsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const PlaceholderPage(
      title: '인맥',
      description: '에이스/예비/일반/제외 등급별 기술자 인맥 장부.\n구인공고 연동 제안이 가능합니다.',
      icon: Icons.contacts_outlined,
    );
  }
}
