import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/shared/widgets/placeholder_page.dart';

class WorkerRankingPage extends ConsumerWidget {
  const WorkerRankingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const PlaceholderPage(
      title: '워커 랭킹',
      description: '평점 8.0 이상 검증된 워커를 검색합니다.\n플랫폼 성숙기(3개월 후)에 메인으로 승격됩니다.',
      icon: Icons.leaderboard_outlined,
    );
  }
}
