import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_mode.dart';

/// 아래 메뉴 하나 — 좌우 스와이프와 탭이 같은 순서를 씁니다.
///
/// [id]는 화면이 자기 자리를 알아보는 이름표입니다 (예: 업체 '구인' 탭에서만
/// 구인공고 추가 버튼을 띄울 때). 모드를 바꾸면 스펙대로 **그 모드의 첫 탭**으로
/// 가므로, 모드를 건널 때 자리를 따라가지는 않습니다 (2026-12-17 검수 0-2).
class HomeMenu {
  const HomeMenu({
    required this.id,
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String id;
  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// 업체 모드 아래 메뉴 네 개 — 팀은 업체 모드에 없습니다.
/// (2026-12-18 확정 검수안: 현장 · 구인 · 인맥 · My)
const employerMenus = <HomeMenu>[
  HomeMenu(
    id: 'schedule',
    label: '현장',
    icon: Icons.calendar_month_outlined,
    activeIcon: Icons.calendar_month,
  ),
  HomeMenu(
    id: 'jobs',
    label: '구인',
    icon: Icons.work_outline_rounded,
    activeIcon: Icons.work_rounded,
  ),
  HomeMenu(
    id: 'contacts',
    label: '인맥',
    icon: Icons.people_outline_rounded,
    activeIcon: Icons.people_rounded,
  ),
  HomeMenu(
    id: 'my',
    label: 'My',
    icon: Icons.badge_outlined,
    activeIcon: Icons.badge_rounded,
  ),
];

/// 워커 모드 아래 메뉴 다섯 개 — 팀(팀 정산)은 워커 모드에 있습니다.
/// (2026-12-18 확정 검수안: 일감 · 개인 · 팀 · 인맥 · My)
/// `개인`은 안전모 아이콘, My는 사람 아이콘과 겹치지 않는 명함형 아이콘.
const workerMenus = <HomeMenu>[
  HomeMenu(
    id: 'jobs',
    label: '일감',
    icon: Icons.work_outline_rounded,
    activeIcon: Icons.work_rounded,
  ),
  HomeMenu(
    id: 'schedule',
    label: '개인',
    icon: Icons.engineering_outlined,
    activeIcon: Icons.engineering,
  ),
  HomeMenu(
    id: 'team',
    label: '팀',
    icon: Icons.groups_outlined,
    activeIcon: Icons.groups_rounded,
  ),
  HomeMenu(
    id: 'contacts',
    label: '인맥',
    icon: Icons.people_outline_rounded,
    activeIcon: Icons.people_rounded,
  ),
  HomeMenu(
    id: 'my',
    label: 'My',
    icon: Icons.badge_outlined,
    activeIcon: Icons.badge_rounded,
  ),
];

/// 모드마다 메뉴 개수가 다릅니다.
List<HomeMenu> homeMenusFor(AppMode mode) =>
    mode == AppMode.worker ? workerMenus : employerMenus;

/// 앱을 열었을 때 먼저 보여 줄 탭 — **구인구직 게시판** (스펙 1.1 첫 화면, v1.9.0).
///
/// - 기술자: 일감(0) — 그 자체가 게시판입니다.
/// - 업체: 구인(1) — 탭 순서는 스케줄·구인·인맥·My 그대로이고, 들어오는 자리만
///   게시판입니다. 모드를 바꿀 때도 같은 자리(게시판)로 갑니다.
int defaultHomeTabFor(AppMode mode) => mode == AppMode.worker ? 0 : 1;

/// 지금 보고 있는 메뉴 번호. 메뉴 목록은 모드에 따라 달라지므로
/// 범위를 넘는지 확인하는 일은 화면([homeMenusFor]를 아는 쪽)이 맡습니다.
final navIndexProvider = StateNotifierProvider<NavIndexNotifier, int>((ref) {
  return NavIndexNotifier();
});

class NavIndexNotifier extends StateNotifier<int> {
  NavIndexNotifier() : super(0);

  /// 탭·버튼으로 고를 때
  void select(int index) {
    final next = index < 0 ? 0 : index;
    if (next != state) state = next;
  }

  /// 스와이프로 넘어왔을 때 — 같은 값이면 다시 그리지 않습니다.
  void fromSwipe(int index) => select(index);

  /// 모드가 바뀌어 메뉴 목록이 달라졌을 때, 값만 새 자리로 옮깁니다.
  /// (화면 이동은 부르는 쪽이 직접 맞춥니다)
  void syncTo(int index) => select(index);
}
