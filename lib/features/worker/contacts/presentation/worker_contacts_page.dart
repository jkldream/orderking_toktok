import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/shared/widgets/placeholder_page.dart';

class WorkerContactsPage extends ConsumerWidget {
  const WorkerContactsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const PlaceholderPage(
      title: '기술자 인맥',
      description: '나를 등록한 단골 소장님 통계 및 알림.',
      icon: Icons.favorite_outline,
    );
  }
}
