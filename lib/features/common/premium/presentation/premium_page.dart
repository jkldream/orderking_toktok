import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/shared/widgets/placeholder_page.dart';

class PremiumPage extends ConsumerWidget {
  const PremiumPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const PlaceholderPage(
      title: '프리미엄',
      description: '멤버십 구독 및 코인 충전 스토어입니다.\n런칭 초기 3개월간 전 기능 무료 제공.',
      icon: Icons.diamond_outlined,
    );
  }
}
