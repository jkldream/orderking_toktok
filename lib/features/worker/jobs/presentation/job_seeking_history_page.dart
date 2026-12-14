import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/shared/widgets/placeholder_page.dart';

class JobSeekingHistoryPage extends ConsumerWidget {
  const JobSeekingHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const PlaceholderPage(
      title: '구인구직',
      description: '지원 현황, 체결 일감, 노무비 정산 영수 장부.',
      icon: Icons.receipt_long_outlined,
    );
  }
}
