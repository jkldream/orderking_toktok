import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/features/admin/presentation/admin_employer_view_page.dart';
import 'package:order_king/features/admin/presentation/admin_page.dart';
import 'package:order_king/features/employer/calendar/presentation/site_dispatch_page.dart';
import 'package:order_king/features/employer/calendar/presentation/site_process_schedule_page.dart';
import 'package:order_king/features/employer/job_register/presentation/job_registration_page.dart';
import 'package:order_king/features/settings/presentation/settings_page.dart';
import 'package:order_king/shared/widgets/home_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

/// 앱 라우터.
///
/// 다섯 메뉴(스케줄·구인·인맥·팀·My)는 경로가 아니라 [HomeShell]의 PageView가
/// 맡습니다. 경로는 전체 화면으로 덮는 화면(등록·인력배치·공정·설정)만 둡니다.
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/',
        redirect: (context, state) => '/home',
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeShell(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsPage(),
      ),
      // 관리자 — My 맨 아래 '관리자' 행에서 들어갑니다. (숫자 네 자리 잠금)
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminPage(),
      ),
      // 관리자가 고른 업체 화면 — 읽기 전용
      GoRoute(
        path: '/admin/employer/:employerId',
        builder: (context, state) => AdminEmployerViewPage(
          employerId: state.pathParameters['employerId']!,
        ),
      ),
      GoRoute(
        path: '/jobs/register',
        builder: (context, state) => const JobRegistrationPage(),
      ),
      GoRoute(
        path: '/order/schedule/dispatch/:siteId',
        builder: (context, state) => SiteDispatchPage(
          siteId: state.pathParameters['siteId']!,
        ),
      ),
      GoRoute(
        path: '/order/schedule/process/:siteId',
        builder: (context, state) => SiteProcessSchedulePage(
          siteId: state.pathParameters['siteId']!,
        ),
      ),
    ],
  );
});
