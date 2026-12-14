import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/features/common/job_board/presentation/job_board_page.dart';
import 'package:order_king/features/employer/calendar/presentation/employer_calendar_page.dart';
import 'package:order_king/features/employer/contacts/presentation/employer_contacts_page.dart';
import 'package:order_king/features/my/presentation/my_page.dart';
import 'package:order_king/features/worker/contacts/presentation/worker_contacts_page.dart';
import 'package:order_king/features/worker/dashboard/presentation/worker_dashboard_page.dart';
import 'package:order_king/features/worker/team/presentation/team_management_page.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/providers/nav_provider.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:order_king/shared/widgets/ok_fab.dart';

/// 모드별 메뉴를 좌우 스와이프로 넘기는 홈.
///
/// - 업체 모드: 스케줄 · 구인 · 인맥 · My (네 개)
/// - 기술자 모드: 일감 · 내 스케줄 · 인맥 · 팀 · My (다섯 개)
/// - 스와이프: [PageView]가 메뉴를 넘깁니다. (달력 안에서 밀어도 같습니다)
/// - 탭: 아래 탭바가 같은 [PageController]를 움직입니다.
/// - 월 이동은 달력 상단 ‹ › 버튼만 씁니다. (달력은 가로 제스처를 잡지 않음)
/// - 모드를 바꾸면 메뉴 개수가 달라지므로, 보던 메뉴의 이름표(id)를 따라 옮기고
///   페이지 컨트롤러를 새 자리로 곧장 맞춥니다.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  late final PageController _controller =
      PageController(initialPage: ref.read(navIndexProvider));

  /// 모드 전환 중에는 탭 애니메이션 대신 그 자리로 곧장 옮깁니다.
  bool _snapInsteadOfAnimate = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 모드에 맞는 화면 목록 — 순서는 [homeMenusFor]와 같아야 합니다.
  List<Widget> _pages(AppMode mode) {
    final isWorker = mode == AppMode.worker;
    return isWorker
        ? const [
            JobBoardPage(),
            WorkerDashboardPage(),
            WorkerContactsPage(),
            TeamManagementPage(),
            MyPage(),
          ]
        : const [
            EmployerCalendarPage(),
            JobBoardPage(),
            EmployerContactsPage(),
            MyPage(),
          ];
  }

  /// 모드가 바뀌었을 때: 보던 메뉴의 이름표(id)를 새 목록에서 찾아 자리를 옮깁니다.
  /// (없으면 같은 번호, 그것도 넘치면 마지막 메뉴)
  void _onModeChanged(AppMode previous, AppMode next) {
    final oldMenus = homeMenusFor(previous);
    final newMenus = homeMenusFor(next);
    final oldIndex = ref.read(navIndexProvider).clamp(0, oldMenus.length - 1);
    final id = oldMenus[oldIndex].id;
    final found = newMenus.indexWhere((menu) => menu.id == id);
    final target = found >= 0
        ? found
        : oldIndex.clamp(0, newMenus.length - 1);

    _snapInsteadOfAnimate = true;
    ref.read(navIndexProvider.notifier).syncTo(target);
    _snapInsteadOfAnimate = false;

    // 새 메뉴 목록으로 다시 그려진 다음 프레임에 페이지를 맞춥니다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final current = _controller.page?.round();
      if (current == target) return;
      _controller.jumpToPage(target);
    });
  }

  @override
  Widget build(BuildContext context) {
    // 모드 전환 → 메뉴 개수가 달라지므로 인덱스·페이지를 다시 맞춘다.
    ref.listen<AppMode>(modeProvider, (previous, next) {
      if (previous == null || previous == next) return;
      _onModeChanged(previous, next);
    });

    // 탭에서 온 이동 → 페이지 애니메이션
    ref.listen<int>(navIndexProvider, (previous, next) {
      if (_snapInsteadOfAnimate) return;
      if (!_controller.hasClients) return;
      final menus = homeMenusFor(ref.read(modeProvider));
      final target = next.clamp(0, menus.length - 1);
      final current = _controller.page?.round() ?? _controller.initialPage;
      if (current == target) return;
      _controller.animateToPage(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });

    final mode = ref.watch(modeProvider);
    final menus = homeMenusFor(mode);
    final index = ref.watch(navIndexProvider).clamp(0, menus.length - 1);

    return Scaffold(
      backgroundColor: AppColors.darkNavy,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppHeader(
            onBrandTap: () => ref.read(navIndexProvider.notifier).select(0),
          ),
          Expanded(
            child: PageView(
              controller: _controller,
              onPageChanged: (i) =>
                  ref.read(navIndexProvider.notifier).fromSwipe(i),
              children: [
                for (final page in _pages(mode)) _KeepAlivePage(child: page),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) =>
            ref.read(navIndexProvider.notifier).select(i),
        destinations: [
          for (final menu in menus)
            NavigationDestination(
              icon: Icon(menu.icon),
              selectedIcon: Icon(menu.activeIcon),
              label: menu.label,
            ),
        ],
      ),
      // 구인공고 등록은 업체 모드 '구인' 탭에만 있습니다.
      floatingActionButton: mode == AppMode.order && menus[index].id == 'jobs'
          ? OkFab(
              label: '구인공고 추가',
              onPressed: () => context.push('/jobs/register'),
            )
          : null,
    );
  }
}

/// 스와이프로 지나간 메뉴의 상태(고른 달, 펼친 카드)를 잃지 않게 붙잡아 둡니다.
class _KeepAlivePage extends StatefulWidget {
  const _KeepAlivePage({required this.child});

  final Widget child;

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
