import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/router/home_link.dart';
import 'package:order_king/features/admin/presentation/admin_employer_view_page.dart';
import 'package:order_king/features/admin/presentation/admin_page.dart';
import 'package:order_king/features/common/applications/presentation/contract_document_page.dart';
import 'package:order_king/features/employer/calendar/presentation/site_dispatch_page.dart';
import 'package:order_king/features/employer/calendar/presentation/site_process_schedule_page.dart';
import 'package:order_king/features/employer/company/presentation/company_info_page.dart';
import 'package:order_king/features/employer/job_manage/presentation/applicant_management_page.dart';
import 'package:order_king/features/employer/job_manage/presentation/employer_job_status_page.dart';
import 'package:order_king/features/employer/job_register/presentation/job_registration_page.dart';
import 'package:order_king/features/my/presentation/safety_docs_page.dart';
import 'package:order_king/features/my/presentation/tax_export_page.dart';
import 'package:order_king/features/my/presentation/terms_page.dart';
import 'package:order_king/features/my/presentation/withdraw_page.dart';
import 'package:order_king/features/settings/presentation/settings_page.dart';
import 'package:order_king/features/start/presentation/start_gate.dart';
import 'package:order_king/features/worker/jobs/application/worker_job_status.dart';
import 'package:order_king/features/worker/jobs/presentation/job_seeking_history_page.dart';
import 'package:order_king/features/worker/profile/presentation/worker_profile_page.dart';
import 'package:order_king/features/worker/team/presentation/team_dispatch_page.dart';
import 'package:order_king/shared/widgets/home_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

/// 앱 라우터.
///
/// 네·다섯 메뉴(업체: 스케줄·구인·인맥·My / 기술자: 일감·내 스케쥴·팀·인맥·My)는
/// 경로가 아니라 [HomeShell]의 PageView가 맡습니다.
/// 지금 보고 있는 모드·탭은 주소의 `?mode=...&tab=...` 에 함께 적혀,
/// 탭을 옮기면 주소가 바뀌고 북마크·공유·뒤로 가기가 됩니다 (0-1).
/// 경로는 전체 화면으로 덮는 화면(등록·인력배치·공종·설정)만 둡니다.
final routerProvider = Provider<GoRouter>((ref) {
  // 서브 화면으로 `context.push`한 주소가 브라우저 주소창에 그대로 보이게 합니다.
  // (기본값 false면 홈의 `#/home`으로 남아 새로고침하면 홈으로 돌아가고 주소가 엉뜨니다
  //  — 2026-12-19 정다현 님 피클 P2-4).
  GoRouter.optionURLReflectsImperativeAPIs = true;
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/home',
    routes: [
      GoRoute(path: '/', redirect: (context, state) => '/home'),
      GoRoute(
        path: '/home',
        // 시작 화면을 지났는지에 따라 홈 또는 시작 화면을 그립니다. (입구)
        // 주소의 `?mode=...&tab=...` 는 그대로 홈에 넘겨, 북마크·공유·뒤로 가기로
        // 그 탭이 바로 열리게 합니다 (0-1).
        builder: (context, state) =>
            StartGate(child: HomeShell(link: HomeLink.fromUri(state.uri))),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsPage(),
      ),
      // 세무 내보내기 — 정산 장부 CSV·표 미리보기 (업체·기술자 공통)
      GoRoute(
        path: '/my/tax-export',
        builder: (context, state) => const TaxExportPage(),
      ),
      // 안심 서류 안내 — 서버 미저장 원칙 (기술자)
      GoRoute(
        path: '/my/safety-docs',
        builder: (context, state) => const SafetyDocsPage(),
      ),
      // 약관 · 개인정보 · 동의 내역
      GoRoute(path: '/terms', builder: (context, state) => const TermsPage()),
      // 회원 탈퇴 — 진행 중 계약·미정산 보류, 30일 재가입 제한
      GoRoute(
        path: '/my/withdraw',
        builder: (context, state) => const WithdrawPage(),
      ),
      // 기술자 — 내 프로필 (기술자 모드 My > '내 프로필')
      GoRoute(
        path: '/worker/profile',
        builder: (context, state) => const WorkerProfilePage(),
      ),
      // 업체 — 회사 정보 (업체 모드 My > '회사 정보')
      GoRoute(
        path: '/employer/company',
        builder: (context, state) => const CompanyInfoPage(),
      ),
      // 관리자 — My 맨 아래 '관리자' 행에서 들어갑니다. (숫자 네 자리 잠금)
      GoRoute(path: '/admin', builder: (context, state) => const AdminPage()),
      // 관리자가 고른 업체 화면 — 읽기 전용
      GoRoute(
        path: '/admin/employer/:employerId',
        builder: (context, state) => AdminEmployerViewPage(
          employerId: state.pathParameters['employerId']!,
        ),
      ),
      // 계약 확정 문서 한 장 — 일당 / 도급(총 품수) / 도급(총 금액) / 현장 방문 견적 확정
      // 양쪽 확인 시각이 찍히고 둘 다 확인하면 잠깁니다 (스펙 1.2, v1.10.0).
      GoRoute(
        path: '/contract/:contractId',
        builder: (context, state) => ContractDocumentPage(
          contractId: state.pathParameters['contractId']!,
        ),
      ),
      // 팀원 배치 — 공사 기간 날짜 막대 아래 팀원 1탭=투입, 재탭=제거 토글 (스펙 3.3, v1.10.0)
      GoRoute(
        path: '/team/dispatch/:contractId',
        builder: (context, state) =>
            TeamDispatchPage(contractId: state.pathParameters['contractId']!),
      ),
      GoRoute(
        path: '/jobs/register',
        builder: (context, state) => const JobRegistrationPage(),
      ),
      // 기술자 — **구인구직** 전체 화면. `개인`·`팀` 탭의 `구인구직` 버튼이
      // `?scope=personal|team`으로 열고, '체결 요청' 알림은 `?jobId=…`로 그 카드를 강조합니다.
      GoRoute(
        path: '/jobs/my-applications',
        builder: (context, state) {
          final raw = state.uri.queryParameters['scope'] ?? '';
          final scope = raw == JobSeekingScope.team.name
              ? JobSeekingScope.team
              : JobSeekingScope.personal;
          return JobSeekingHistoryPage(
            highlightJobId: state.uri.queryParameters['jobId'] ?? '',
            scope: scope,
          );
        },
      ),
      // 업체 — 내 구인 현황 (구인 게시판 정렬 줄 오른쪽 `내 구인 현황`에서 들어갑니다)
      // 모집중·지원 | 체결확정 | 입금대기 | 완료 — 각 항목에서 지원자 관리·계약 문서·현장으로.
      GoRoute(
        path: '/employer/job-status',
        builder: (context, state) => const EmployerJobStatusPage(),
      ),
      // 업체 — 지원자 관리 (구인 탭 공고 카드 '지원자 N명'에서 들어갑니다)
      GoRoute(
        path: '/jobs/:jobId/applicants',
        builder: (context, state) =>
            ApplicantManagementPage(jobId: state.pathParameters['jobId']!),
      ),
      GoRoute(
        path: '/order/schedule/dispatch/:siteId',
        builder: (context, state) =>
            SiteDispatchPage(siteId: state.pathParameters['siteId']!),
      ),
      GoRoute(
        path: '/order/schedule/process/:siteId',
        builder: (context, state) =>
            SiteProcessSchedulePage(siteId: state.pathParameters['siteId']!),
      ),
    ],
  );
});
