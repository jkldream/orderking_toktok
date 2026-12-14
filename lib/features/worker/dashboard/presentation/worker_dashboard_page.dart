import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/shared/widgets/placeholder_page.dart';

class WorkerDashboardPage extends ConsumerWidget {
  const WorkerDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const PlaceholderPage(
      title: '기술자 대시보드',
      description: '출역 캘린더, 안심 서류 3종(신분증/통장/안전교육) 등록.',
      icon: Icons.engineering_outlined,
    );
  }
}
