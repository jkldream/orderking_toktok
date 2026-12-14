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

/// 다섯 메뉴를 좌우 스와이프로 넘기는 홈.
///
/// - 스와이프: [PageView]가 메뉴를 넘깁니다. (달력 안에서 밀어도 같습니다)
/// - 탭: 아래 탭바가 같은 [PageController]를 움직입니다.
/// - 월 이동은 달력 상단 ‹ › 버튼만 씁니다. (달력은 가로 제스처를 잡지 않음)
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  late final PageController _controller =
      PageController(initialPage: ref.read(navIndexProvider));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<Widget> _pages(AppMode mode) {
    final isWorker = mode == AppMode.worker;
    return [
      isWorker ? const WorkerDashboardPage() : const EmployerCalendarPage(),
      const JobBoardPage(),
      isWorker ? const WorkerContactsPage() : const EmployerContactsPage(),
      const TeamManagementPage(),
      const MyPage(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    // 탭에서 온 이동 → 페이지 애니메이션
    ref.listen<int>(navIndexProvider, (previous, next) {
      if (!_controller.hasClients) return;
      final current = _controller.page?.round() ?? _controller.initialPage;
      if (current == next) return;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });

    final index = ref.watch(navIndexProvider);
    final mode = ref.watch(modeProvider);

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
          for (final menu in homeMenus)
            NavigationDestination(
              icon: Icon(menu.icon),
              selectedIcon: Icon(menu.activeIcon),
              label: menu.label,
            ),
        ],
      ),
      floatingActionButton: index == 1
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
