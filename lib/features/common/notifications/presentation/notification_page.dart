import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/shared/widgets/placeholder_page.dart';

class NotificationPage extends ConsumerWidget {
  const NotificationPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const PlaceholderPage(
      title: '공지 & 알림',
      description: '체결, 구직, 평가, 패널티 등 플랫폼 알림을 확인합니다.',
      icon: Icons.notifications_active_outlined,
    );
  }
}
