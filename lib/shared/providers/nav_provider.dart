import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 아래 메뉴 5개 — 좌우 스와이프와 탭이 같은 순서를 씁니다.
class HomeMenu {
  const HomeMenu({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

const homeMenus = <HomeMenu>[
  HomeMenu(
    label: '스케줄',
    icon: Icons.calendar_month_outlined,
    activeIcon: Icons.calendar_month,
  ),
  HomeMenu(
    label: '구인',
    icon: Icons.work_outline_rounded,
    activeIcon: Icons.work_rounded,
  ),
  HomeMenu(
    label: '인맥',
    icon: Icons.people_outline_rounded,
    activeIcon: Icons.people_rounded,
  ),
  HomeMenu(
    label: '팀',
    icon: Icons.groups_outlined,
    activeIcon: Icons.groups_rounded,
  ),
  HomeMenu(
    label: 'My',
    icon: Icons.person_outline_rounded,
    activeIcon: Icons.person_rounded,
  ),
];

/// 지금 보고 있는 메뉴 번호.
final navIndexProvider = StateNotifierProvider<NavIndexNotifier, int>((ref) {
  return NavIndexNotifier();
});

class NavIndexNotifier extends StateNotifier<int> {
  NavIndexNotifier() : super(0);

  /// 탭·버튼으로 고를 때
  void select(int index) {
    final next = index.clamp(0, homeMenus.length - 1);
    if (next != state) state = next;
  }

  /// 스와이프로 넘어왔을 때 — 같은 값이면 다시 그리지 않습니다.
  void fromSwipe(int index) {
    final next = index.clamp(0, homeMenus.length - 1);
    if (next != state) state = next;
  }
}
