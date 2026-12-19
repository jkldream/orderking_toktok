import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/router/home_link.dart';
import 'package:order_king/core/router/home_url_sync.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/presentation/job_board_page.dart';
import 'package:order_king/features/employer/calendar/presentation/employer_calendar_page.dart';
import 'package:order_king/features/employer/contacts/presentation/employer_contacts_page.dart';
import 'package:order_king/features/my/presentation/my_page.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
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
/// - 기술자 모드: 일감 · 내 스케줄 · 팀 · 인맥 · My (다섯 개)
/// - 스와이프: [PageView]가 메뉴를 넘깁니다. (달력 안에서 밀어도 같습니다)
/// - 탭: 아래 탭바가 같은 [PageController]를 움직입니다.
/// - 월 이동은 달력 상단 ‹ › 버튼만 씁니다. (달력은 가로 제스처를 잡지 않음)
/// - **모드를 바꾸면 그 모드의 첫 탭으로 갑니다** (스펙 0.2·3장).
///   업체는 `스케줄`(0), 기술자는 `일감`(0) — 2026-12-17 구름이 1차 검수 0-2.
/// - **탭·모드가 바뀌면 브라우저 주소도 함께 바뀝니다** (`/home?mode=...&tab=...`).
///   주소로 들어오면(북마크·공유·뒤로 가기) 그 탭으로 열립니다 (0-1).
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key, this.link});

  /// 주소에서 읽은 모드·탭 — 없으면 마지막 모드와 첫 탭을 따릅니다.
  final HomeLink? link;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  late final PageController _controller;

  /// 모드 전환 중에는 탭 애니메이션 대신 그 자리로 곧장 옮깁니다.
  bool _snapInsteadOfAnimate = false;

  /// 주소를 읽어 화면을 맞추는 동안에는 주소를 다시 쓰지 않습니다(되먹임 방지).
  bool _applyingLink = false;

  /// 탭·주소 때문에 우리가 페이지를 옮기는 중이면 그 페이지 번호.
  /// 이때 지나가는 페이지는 사용자의 스와이프가 아니므로 무시합니다.
  int? _programmaticPage;

  /// 브라우저 주소에 마지막으로 적어 둔 위치 — 같은 값을 두 번 쓰지 않습니다.
  String? _lastLocation;

  /// 라우터(GoRouter)의 라우터 델리게이트 — 서브 화면이 닫혀 홈으로 돌아오는 것을 듣습니다.
  GoRouterDelegate? _routerDelegate;

  /// 서브 화면(imperative push)이 닫혀 홈으로 돌아오면 주소창을 지금 탭 주소로
  /// 다시 적습니다 — 안 그러면 주소가 `/home`만 남아 새로고침 시 탭을 잃습니다
  /// (2026-12-19 정다현 님 피클 P2-4).
  /// 서브 화면(imperative push)이 열려 있었는지
  bool _subRouteActive = false;

  void _onRouteChanged() {
    // 라우터가 주소를 보고한 뒤(프레임 뒤)에 맞춥니다 — 순서가 엇걸려 `/home`으로
    // 덮이지 않게.
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncHomeUrl());
  }

  void _syncHomeUrl() {
    if (!mounted) return;
    final router = GoRouter.of(context);
    final pushed =
        router.routerDelegate.currentConfiguration.matches.last
            is ImperativeRouteMatch;
    if (pushed) {
      _subRouteActive = true;
      return;
    }
    if (!_subRouteActive) return;
    _subRouteActive = false;
    final mode = ref.read(modeProvider);
    final menus = homeMenusFor(mode);
    final tab = ref.read(navIndexProvider).clamp(0, menus.length - 1);
    final location = HomeLink.locationFor(mode, tab);
    _lastLocation = location;
    ref.read(homeUrlSyncProvider).update(location, replace: true);
  }

  @override
  void initState() {
    super.initState();
    // 스펙 1.1 (v1.9.0): 앱을 열면 스케줄·대시보드가 아니라 **구인구직 게시판**이
    // 먼저 보입니다. 업체는 구인(1), 기술자는 일감(0) — [defaultHomeTabFor].
    final AppMode mode = widget.link?.mode ?? ref.read(modeProvider);
    final int initialTab =
        (widget.link?.tab ?? defaultHomeTabFor(mode));
    _controller = PageController(initialPage: initialTab);
    // 첫 프레임 뒤에 주소·탭 상태를 맞춥니다 (빌드 중 프로바이더 변경 금지).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _applyLink(widget.link);
      // 서브 화면이 닫혀 홈으로 돌아올 때 주소를 다시 맞추기 위해 듣습니다.
      try {
        _routerDelegate = GoRouter.of(context).routerDelegate;
        _routerDelegate!.addListener(_onRouteChanged);
      } catch (_) {
        // 라우터가 없는 테스트 트리에서는 그냥 넘어갑니다.
      }
      // 스펙 1.4: 한쪽만 확인하고 상대가 3일 무응답이면 자동 확정입니다.
      // 앱을 열 때 한 번 돌려, 기한이 지난 계약을 확정으로 넘깁니다(없으면 아무 일 없음).
      ref.read(contractsProvider.notifier).autoConfirmDue();
      // 팀 정산도 같은 3일 규칙입니다(스펙 3.3).
      ref.read(teamSettlementProvider.notifier).autoConfirmDue();
    });
    // 처음 열 때도 주소에 지금 모드·탭을 적어 둡니다 — 그대로 북마크·공유할 수 있게.
    // (처음 한 번은 지금 기록을 덮어씁니다: 뒤로 가기로 빈 화면에 가지 않게)
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _writeUrl(replace: _lastLocation == null),
    );
  }

  @override
  void didUpdateWidget(HomeShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.link == oldWidget.link) return;
    final link = widget.link;
    // 주소가 바뀌어 다시 그려지는 중에는 프로바이더를 바꿀 수 없으므로
    // (Tried to modify a provider while the widget tree was building)
    // 이 프레임이 끝난 뒤에 상태를 맞춥니다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _applyLink(link);
    });
  }

  @override
  void dispose() {
    _routerDelegate?.removeListener(_onRouteChanged);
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
            TeamManagementPage(),
            WorkerContactsPage(),
            MyPage(),
          ]
        : const [
            EmployerCalendarPage(),
            JobBoardPage(),
            EmployerContactsPage(),
            MyPage(),
          ];
  }

  /// 주소 → 상태. (북마크·공유 링크·뒤로 가기로 들어왔을 때)
  ///
  /// 주소에 탭이 적혀 있으면 그 탭을 그대로 존중합니다. 없으면 **게시판**
  /// ([defaultHomeTabFor]) — 앱을 열었을 때의 첫 화면입니다 (스펙 1.1).
  void _applyLink(HomeLink? link) {
    _applyingLink = true;
    final mode = link?.mode;
    if (mode != null && ref.read(modeProvider) != mode) {
      ref.read(modeProvider.notifier).setMode(mode);
    }
    final menus = homeMenusFor(ref.read(modeProvider));
    final int tab = link?.tab ?? defaultHomeTabFor(ref.read(modeProvider));
    final int target = tab.clamp(0, menus.length - 1);
    // 주소에서 온 값(mode·tab이 적힌 주소)은 그대로 '이미 적힌 주소'로 기억합니다.
    // (되쓰기 방지. 주소에 아무것도 없던 첫 진입은 곧바로 적어 둡니다)
    if (link != null && (link.mode != null || link.tab != null)) {
      _lastLocation = HomeLink.locationFor(ref.read(modeProvider), target);
    }
    _snapInsteadOfAnimate = true;
    ref.read(navIndexProvider.notifier).syncTo(target);
    _snapInsteadOfAnimate = false;
    _applyingLink = false;

    // 첫 빌드·주소 변경 모두, 다음 프레임에 페이지를 그 자리로 옮깁니다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      if (_controller.page?.round() == target) return;
      _controller.jumpToPage(target);
    });
  }

  /// 상태 → 주소. 탭·모드가 바뀔 때마다 브라우저 주소를 맞춥니다.
  ///
  /// 라우터를 다시 태우지 않고 주소만 남깁니다([HomeUrlSync]).
  /// 그래야 탭 애니메이션과 화면 상태(스크롤·고른 날짜)가 끊기지 않습니다.
  void _writeUrl({bool replace = false}) {
    if (!mounted || _applyingLink) return;
    final mode = ref.read(modeProvider);
    final menus = homeMenusFor(mode);
    final tab = ref.read(navIndexProvider).clamp(0, menus.length - 1);
    final location = HomeLink.locationFor(mode, tab);
    if (location == _lastLocation) return;
    _lastLocation = location;
    ref.read(homeUrlSyncProvider).update(location, replace: replace);
  }

  /// 모드가 바뀌었을 때: 그 모드의 **첫 탭**으로 갑니다.
  /// (예전에는 같은 이름표를 가진 메뉴를 따라가서, 기술자로 바꾸면
  ///  '일감'이 아니라 '내 스케줄'로 갔습니다 — 검수 0-2)
  void _onModeChanged(AppMode previous, AppMode next) {
    final menus = homeMenusFor(next);
    // 주소에 이미 이 모드의 탭이 적혀 있으면 그 탭을 따릅니다(깊은 링크).
    // 아니면 그 모드의 **첫 화면 = 게시판**으로 갑니다 (스펙 1.1, v1.9.0).
    final linkTab = widget.link?.mode == next ? widget.link?.tab : null;
    final target = (linkTab ?? defaultHomeTabFor(next)).clamp(0, menus.length - 1);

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
    // 모드 전환 → 메뉴 개수가 달라지므로 첫 탭으로 맞춘다.
    ref.listen<AppMode>(modeProvider, (previous, next) {
      if (previous == null || previous == next) return;
      _onModeChanged(previous, next);
      _writeUrl();
    });

    // 탭에서 온 이동 → 페이지 애니메이션 + 주소 갱신
    ref.listen<int>(navIndexProvider, (previous, next) {
      if (previous == next) return;
      _writeUrl();
      if (_snapInsteadOfAnimate) return;
      if (!_controller.hasClients) return;
      final menus = homeMenusFor(ref.read(modeProvider));
      final target = next.clamp(0, menus.length - 1);
      final current = _controller.page?.round() ?? _controller.initialPage;
      if (current == target) return;
      // 우리가 옮기는 동안에는 지나가는 페이지를 '스와이프'로 읽지 않습니다.
      // (지나가는 페이지가 탭을 되돌려 놓는 것을 막습니다)
      _programmaticPage = target;
      _programmaticPage = target;
      _controller
          .animateToPage(
            target,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            _programmaticPage = null;
            // 애니메이션이 중간에 끊기면(다시 그려질 때) 마지막에 제자리로 맞춥니다.
            if (!mounted || !_controller.hasClients) return;
            if (_controller.page?.round() != target) {
              _controller.jumpToPage(target);
            }
          });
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
              onPageChanged: (i) {
                if (_programmaticPage != null) return;
                ref.read(navIndexProvider.notifier).fromSwipe(i);
              },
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
