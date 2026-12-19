import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/features/common/job_board/presentation/job_board_page.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_month_calendar.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/worker_day_detail_card.dart';
import 'package:order_king/features/worker/dashboard/presentation/widgets/worker_month_calendar.dart';
import 'package:order_king/features/worker/jobs/presentation/widgets/worker_job_status_panel.dart';
import 'package:order_king/features/worker/team/presentation/widgets/team_month_calendar_section.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/nav_provider.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:order_king/shared/widgets/nickname_bundle.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 2026-12-18 확정 검수안 6건 + 파스텔 최종 15색(v1.12.1) 회귀 검증.
///
/// 1. 업체 하단 탭 '현장' + 화면 상단 제목 '내 현장'
/// 2. 상단 바 정리 — 톱니 설정은 My 안으로, 왼쪽 아이콘 옆에 '오더킹'
/// 3. 모드 탭·용어 '워커', '내 스케줄' → '개인'(안전모), My 아이콘 교체, 탭 구성 일감·개인·팀·인맥·My
/// 4. 워커 개인·팀 모두 월 달력이 맨 위 (첫 화면은 일감 게시판 그대로)
/// 5. 내 일감 현황 박스는 일감 게시판에서 빠지고 개인·팀 스케줄 페이지 안으로
/// 6. 파스텔 최종 15색 팔레트 (순번 0~14, 흰 글자 없음)
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    Size size = const Size(420, 1500),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
    await tester.pumpAndSettle();
  }

  Finder navLabel(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  Future<void> switchMode(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(ModeSwitcher),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('메뉴 이름·아이콘 — 현장 / 일감·개인(안전모)·팀·인맥·My(명함형)', () {
    expect(employerMenus.map((m) => m.label).toList(), [
      '현장',
      '구인',
      '인맥',
      'My',
    ]);
    expect(workerMenus.map((m) => m.label).toList(), [
      '일감',
      '개인',
      '팀',
      '인맥',
      'My',
    ]);

    // '개인'은 안전모 아이콘
    final personal = workerMenus.firstWhere((m) => m.id == 'schedule');
    expect(personal.icon, Icons.engineering_outlined);
    expect(personal.activeIcon, Icons.engineering);

    // My 아이콘은 사람(person) 아이콘과 겹치지 않는 명함형으로 교체
    final workerMy = workerMenus.firstWhere((m) => m.id == 'my');
    final employerMy = employerMenus.firstWhere((m) => m.id == 'my');
    expect(workerMy.icon, Icons.badge_outlined);
    expect(workerMy.activeIcon, Icons.badge_rounded);
    expect(employerMy.icon, Icons.badge_outlined);
    expect(employerMy.icon, isNot(Icons.person_outline_rounded));

    // 모드 슬라이딩 탭 이름은 '워커'
    expect(AppMode.worker.label, '워커');
  });

  testWidgets('360 폭 상단바 — 왼쪽에 오더킹, 오른쪽에는 알림만 (설정 톱니 없음)', (tester) async {
    await pumpApp(tester, size: const Size(360, 740));
    expect(tester.takeException(), isNull);

    expect(
      find.descendant(of: find.byType(AppHeader), matching: find.text('오더킹')),
      findsOneWidget,
      reason: '좁은 폰에서도 앱 아이콘 옆에 오더킹 이름이 보인다',
    );
    expect(
      find.descendant(
        of: find.byType(AppHeader),
        matching: find.byTooltip('공지&알림'),
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('설정'), findsNothing, reason: '설정 톱니는 상단에서 빠졌다');
    expect(find.byIcon(Icons.settings_outlined), findsNothing);

    // 모드 탭도 '워커' — '기술자' 글자는 앱 어디에도 없다.
    expect(
      find.descendant(of: find.byType(ModeSwitcher), matching: find.text('워커')),
      findsOneWidget,
    );
    expect(find.textContaining('기술자'), findsNothing);
  });

  testWidgets('업체 — 하단 탭 "현장", 화면 상단 제목 "내 현장"', (tester) async {
    await pumpApp(tester);
    await tester.tap(navLabel('현장'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('employer-page-title')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('employer-page-title'))).data,
      '내 현장',
    );
    // 월 달력이 맨 위에 보인다.
    expect(find.byType(EmployerMonthCalendar), findsOneWidget);
    expect(
      tester.getRect(find.byKey(const Key('employer-page-title'))).top,
      lessThan(tester.getRect(find.byType(EmployerMonthCalendar)).top),
    );
    // 하단 탭에는 '스케줄'이 없고 '현장'만 있다.
    expect(navLabel('현장'), findsOneWidget);
    expect(navLabel('스케줄'), findsNothing);
  });

  testWidgets(
    '워커 — 일감 게시판엔 현황 박스·버튼 없음, 개인은 달력 바로 아래 날짜 상세와 구인구직, 팀은 달력 아래 하위 탭',
    (tester) async {
      await pumpApp(tester);
      await switchMode(tester, '워커');

      // 첫 화면은 일감 게시판 그대로
      expect(find.byType(JobBoardPage), findsWidgets);
      // 게시판에 현황 박스도, 현황 진입 버튼도 없다 — 개인·팀 현황은 각 탭의 `구인구직`에서 봅니다 (2026-12-19 확정).
      expect(find.byType(WorkerJobStatusPanel), findsNothing);
      expect(find.byKey(const Key('job-board-my-status')), findsNothing);
      expect(find.text('내 일감 현황'), findsNothing);

      // 개인 — 월 달력 → 범례 → 선택한 날짜 상세가 바로 아래(수입 카드보다 위)
      await tester.tap(navLabel('개인'));
      await tester.pumpAndSettle();
      expect(find.byType(WorkerMonthCalendar), findsOneWidget);
      expect(find.byType(WorkerJobStatusPanel), findsNothing);
      expect(find.byType(WorkerDayDetailCard), findsOneWidget);
      expect(
        find.byKey(const Key('personal-jobseeking-button')),
        findsOneWidget,
      );
      expect(
        tester.getRect(find.byType(WorkerMonthCalendar)).bottom,
        lessThan(tester.getRect(find.byType(WorkerDayDetailCard)).top),
        reason: '개인 페이지: 달력 바로 아래 날짜 상세',
      );
      expect(
        tester.getRect(find.byType(WorkerDayDetailCard)).top,
        lessThan(tester.getRect(find.text('이번 달 수입')).top),
        reason: '월별 수입 요약은 날짜 상세 아래',
      );
      // 타이틀은 '개인'
      expect(find.text('개인'), findsWidgets);
      expect(find.text('내 스케줄'), findsNothing);

      // 팀 — 월 달력이 맨 위, 바로 아래 하위 탭(현황 박스는 별도 페이지로 이동)
      await tester.tap(navLabel('팀'));
      await tester.pumpAndSettle();
      expect(find.byType(TeamMonthCalendarSection), findsOneWidget);
      expect(find.byType(WorkerJobStatusPanel), findsNothing);
      final teamButton = find.byKey(const Key('team-status-button'));
      expect(teamButton, findsOneWidget);
      expect(
        find.descendant(of: teamButton, matching: find.text('구인·구직 현황')),
        findsOneWidget,
      );
      // 팀 탭에는 팀장/팀원 수동 전환 토글이 없다 — 내 팀 상태로 자동 분기.
      expect(find.byKey(const Key('team-view-mode-bar')), findsNothing);
      expect(find.byKey(const Key('team-view-leader')), findsNothing);
      expect(find.byKey(const Key('team-view-member')), findsNothing);
      expect(find.byKey(const Key('team-tab-schedule')), findsNothing);
      expect(
        tester.getRect(find.byType(TeamMonthCalendarSection)).bottom,
        lessThan(tester.getRect(find.byKey(const Key('team-sub-tabs'))).top),
        reason: '팀 페이지: 달력 아래 하위 탭이 바로 이어진다',
      );
      // 팀 구인구직 버튼 → 팀 범위 구인구직 전체 화면
      await tester.tap(teamButton);
      await tester.pumpAndSettle();
      expect(find.byType(WorkerJobStatusPanel), findsOneWidget);
      expect(find.text('팀 구인·구직 현황'), findsWidgets);
    },
  );

  testWidgets('설정은 업체·워커 모두 My 페이지 안으로', (tester) async {
    await pumpApp(tester);

    // 업체 My — 목록을 내려 설정 행을 찾는다.
    await tester.tap(navLabel('My'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.byKey(const Key('my-settings')),
      find.byKey(const Key('my-scroll')),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('my-settings')), findsOneWidget);
    await tester.tap(find.byKey(const Key('my-settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-operator-role')), findsOneWidget);
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();

    // 워커 My
    await switchMode(tester, '워커');
    await tester.tap(navLabel('My'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.byKey(const Key('my-settings')),
      find.byKey(const Key('my-scroll')),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('my-settings')), findsOneWidget);
  });

  testWidgets('내부 평가 점수 — 입금 확인 완료 3건 이상만 표시, 미만은 집계 중 (v1.12.0)', (
    tester,
  ) async {
    Widget host(int count) => MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: NicknameBundleDetail(
          data: NicknameBundleData(
            profileId: 'p-score',
            nickname: '김워커',
            role: BundleRole.worker,
            internalScoreAvg: 9.5,
            internalScoreCount: count,
          ),
        ),
      ),
    );

    await tester.pumpWidget(host(2));
    await tester.pumpAndSettle();
    expect(find.textContaining('집계 중'), findsOneWidget);
    expect(find.textContaining('9.5 / 10'), findsNothing);

    await tester.pumpWidget(host(3));
    await tester.pumpAndSettle();
    expect(find.textContaining('9.5 / 10'), findsOneWidget);
    expect(find.textContaining('집계 중'), findsNothing);
  });

  test('파스텔 최종 15색 — 순번 0~14, 흰 글자 없음, 대비 8:1 이상에 맞춘 진한 글자', () {
    expect(SiteColorPalette.paletteLength, 15);
    expect(SiteColorPalette.colors, hasLength(15));
    expect(SiteColorPalette.inks, hasLength(15));
    expect(SiteColorPalette.pastelCount, 15);
    // 기존 20색에서 제외된 색(살구·인디고·퍼플·웜스톤·바이올렛 계열)이 섞이지 않는다.
    expect(
      SiteColorPalette.colors.map((c) => c.toARGB32()).toSet(),
      hasLength(15),
    );
    expect(
      SiteColorPalette.inks.map((c) => c.toARGB32()).toSet(),
      hasLength(15),
    );
    expect(
      SiteColorPalette.inks.where((c) => c.toARGB32() == 0xFFFFFFFF),
      isEmpty,
      reason: '파스텔 위 글자는 흰 글자 0개',
    );

    // 01 로즈 · 15 슬레이트 — 확정 HEX 그대로
    expect(SiteColorPalette.hexAt(0), '#FFE4E6');
    expect(SiteColorPalette.inkHexAt(0), '#881337');
    expect(SiteColorPalette.hexAt(14), '#E2E8F0');
    expect(SiteColorPalette.inkHexAt(14), '#1E293B');

    // 0~14 모듈로 순환
    expect(SiteColorPalette.normalizeIndex(15), 0);
    expect(SiteColorPalette.normalizeIndex(16), 1);
    expect(
      SiteColorPalette.at(15).toARGB32(),
      SiteColorPalette.at(0).toARGB32(),
    );
    expect(
      SiteColorPalette.inkAt(15).toARGB32(),
      SiteColorPalette.inkAt(0).toARGB32(),
    );
    expect(SiteColorPalette.nextSiteColorIndex(15), 0);
    expect(SiteColorPalette.nextSiteColorIndex(14), 14);

    // 팔레트 색 위 글자색은 같은 순번의 진한 색
    for (var i = 0; i < 15; i++) {
      expect(
        SiteColorPalette.inkFor(SiteColorPalette.at(i)).toARGB32(),
        SiteColorPalette.inkAt(i).toARGB32(),
      );
    }
  });
}
