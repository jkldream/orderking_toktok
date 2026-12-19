import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/contacts/presentation/contacts_ledger_page.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_site_card.dart';
import 'package:order_king/features/settings/application/job_alert_provider.dart';
import 'package:order_king/features/worker/dashboard/presentation/worker_dashboard_page.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

/// 동작 없는 버튼·칩 일곱 곳을 이은 자리 — **전에는 이랬는데 이제 이렇게 된다**.
///
/// 90 인맥 전화 아이콘 : 이름·번호 스낵바 → `tel:` 로 실제 전화
/// 91 공정별 인원 투입 확인 : 눌러도 없던 반응 → 그 현장 인력배치 화면
/// 91 지원자 N명 대기 : 누를 수 없는 칩 → 그 공고 지원자 관리 (공고 없으면 칩도 없음)
/// 91 인맥 N명 수락 : 누를 수 없는 칩 → 인맥 탭
/// 92 공종 폼 저장 : '추후 연동됩니다' → 공정이 그 현장에 저장됨
/// 93 새 구인 알림 : '준비 중' 표시 → 켜고 끈 값이 기기에 남음
/// 94 이번 달 수입 환산 줄 : '12일 × 1품 × 260,000원' → '12일 · 12품' + 품당 단가
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  Finder navLabel(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  // 달력 아래 현장 색 범례에도 같은 이름이 서므로, 카드 안의 이름만 집습니다.
  Finder siteCardText(String name) => find.descendant(
    of: find.byType(EmployerSiteCard),
    matching: find.text(name),
  );

  /// 2026-12-19 — 카드 탭은 인력배치로 가므로, 상세 펼침은 카드의 화살표 버튼으로 합니다.
  Finder siteExpandToggle(String name) => find.descendant(
    of: find.ancestor(
      of: siteCardText(name),
      matching: find.byType(EmployerSiteCard),
    ),
    matching: find.byKey(const ValueKey('site-expand-toggle')),
  );

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// 스펙 1.1 (v1.9.0) — 앱을 열면 구인 게시판(구인 탭 1)이 먼저 보입니다.
  /// 스케줄 화면을 쓰는 테스트는 스케줄 탭으로 옮긴 뒤 시작합니다.
  Future<void> goEmployerSchedule(WidgetTester tester) async {
    await tester.tap(navLabel('현장'));
    await tester.pumpAndSettle();
  }

  DateTime today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// 그 공고의 '아직 정리되지 않은 지원' 수 — 현장 카드 칩의 숫자와 같은 셈.
  int openApplicants(ProviderContainer container, String jobId) => container
      .read(applicationsProvider)
      .where((a) => a.jobId == jobId && a.status.isOpen)
      .length;

  group('90 인맥 전화 아이콘', () {
    testWidgets('전화 아이콘을 누르면 tel: 로 걸고, 이름·번호를 스낵바로 띄우지 않는다',
        (tester) async {
      final launcher = _RecordingLauncher()..install();
      addTearDown(launcher.restore);

      await tester.binding.setSurfaceSize(const Size(420, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(
              body: ContactsLedgerPage(contacts: Mocks.directory),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final contact = Mocks.directory.first;
      final callButton = find.byTooltip('${contact.nickname}에게 전화').first;
      await tester.ensureVisible(callButton);
      await tester.pumpAndSettle();
      await tester.tap(callButton);
      await tester.pumpAndSettle();

      // 전에는 스낵바로 '이름 · 번호'만 띄웠습니다 — 이제 실제로 겁니다.
      final digits = contact.phone.replaceAll(RegExp('[^0-9+]'), '');
      expect(launcher.launched, ['tel:$digits']);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.textContaining(contact.phone), findsNothing);
    });
  });

  group('91 현장 카드 펼침의 칩', () {
    testWidgets('공정별 인원 투입 확인 칩을 누르면 그 현장 인력배치로 간다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
      await tester.pumpAndSettle();
      await goEmployerSchedule(tester);

      await tapVisible(tester, siteExpandToggle('강남 자이 아파트 인테리어'));

      // 전에는 탭 콜백이 없어 아무 일도 일어나지 않았습니다.
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('process-confirm-목공')),
      );

      expect(find.text('인력배치'), findsWidgets);
      // 2026-12-18 팀장 직접 검수 13: '배치된 인력'이 차수별 '체결 리스트'로 바뀌었습니다.
      expect(find.textContaining('체결 리스트'), findsWidgets);
    });

    testWidgets('지원자 N명 대기 칩은 그 공고 지원자 관리로 가고, 공고가 없으면 칩도 없다',
        (tester) async {
      final site = EmployerSiteMock(
        id: 'site-polish',
        siteName: '봉담 중문 교체',
        startDate: today().subtract(const Duration(days: 1)),
        endDate: today().add(const Duration(days: 3)),
        rainbowIndex: 0,
        processes: [
          SiteProcessMock(
            id: 'proc-polish',
            name: '목공',
            startDate: today(),
            endDate: today(),
            seniorHeadcount: 1,
          ),
        ],
        confirmedProcessNames: const ['목공'],
        acceptedContacts: 2,
        lifecycleBadge: '🚧 공정진행',
        // 대기 지원이 있는 모집 중 공고 — job-4(청담 빌라 전기: 지원 2명 대기).
        // (job-1은 정원 충족 자동 마감으로 대기 지원이 없습니다)
        jobId: 'job-4',
      );

      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(initialSites: [site]),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.binding.setSurfaceSize(const Size(900, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const OrderKingApp(),
        ),
      );
      await tester.pumpAndSettle();
      await goEmployerSchedule(tester);

      await tapVisible(tester, siteExpandToggle('봉담 중문 교체'));

      final waiting = openApplicants(container, 'job-4');
      expect(waiting, greaterThan(0), reason: 'job-4 에 답을 기다리는 지원이 있어야 합니다');
      // 칩은 **전체 지원자 수 + 대기 수**를 함께 찍습니다 (숫자가 어긋나 보이지 않게).
      final counts = JobApplicantCounts.of(
        'job-4',
        container.read(applicationsProvider),
      );
      expect(
        find.text('지원자 ${counts.total}명 · 대기 ${counts.waiting}'),
        findsOneWidget,
      );

      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('site-applicants-chip')),
      );

      expect(find.text('지원자 관리'), findsOneWidget);
      expect(find.text('청담 빌라 전기'), findsOneWidget);
    });

    testWidgets('공고가 없는 현장에는 지원자 칩을 남기지 않는다 (누를 수 없는 칩 없음)',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
      await tester.pumpAndSettle();

      await goEmployerSchedule(tester);

      // 데모 현장은 waitingApplicants 3 이지만 이 현장으로 낸 공고가 없습니다.
      expect(Mocks.sites.first.waitingApplicants, 3);
      await tapVisible(tester, siteExpandToggle('강남 자이 아파트 인테리어'));

      expect(
        find.byKey(const ValueKey<String>('site-applicants-chip')),
        findsNothing,
      );
      expect(find.textContaining('지원자'), findsNothing);
    });

    testWidgets('인맥 N명 수락 칩을 누르면 인맥 탭으로 간다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
      await tester.pumpAndSettle();

      await goEmployerSchedule(tester);

      final site = Mocks.sites.firstWhere((s) => s.acceptedContacts > 0);
      await tapVisible(tester, siteExpandToggle(site.siteName));

      expect(find.text('인맥 ${site.acceptedContacts}명 수락'), findsOneWidget);

      // 전에는 눌러도 그대로였습니다 — 이제 그 사람들이 쌓인 인맥 장부로 갑니다.
      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('site-contacts-chip')),
      );

      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2,
        reason: '업체 모드의 세 번째 탭(인맥)',
      );
      expect(find.text('${Mocks.directory.length}명 저장'), findsOneWidget);
    });
  });

  group('92 공종 폼 저장', () {
    test('칠한 공정(이름·시작/끝·색)이 그 현장의 공정으로 저장된다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(employerSitesProvider.notifier);
      const siteId = 'site-2';
      final before =
          container.read(employerSitesProvider).siteById(siteId)!.processes;
      // 이 현장에 아직 없는 공정 하나 — 공간 필터 '전체' 목록에서 고릅니다.
      final name = Mocks.processNamesForSpaceFilter('전체')
          .firstWhere((n) => before.every((p) => p.name != n));

      notifier.enterProcessSchedule(siteId);
      notifier.selectProcessToPaint(name);
      final day = today().add(const Duration(days: 3));
      notifier.paintDay(day);
      notifier.setProcessColor(name, 0xFF00AAFF);

      final saved = notifier.saveProcessForm();
      expect(saved, greaterThan(0));

      final after = container.read(employerSitesProvider).siteById(siteId)!;
      final tile = after.processes.firstWhere((p) => p.name == name);
      expect(tile.startDate, day);
      expect(tile.endDate, day);
      expect(tile.colorOverrideArgb, 0xFF00AAFF);
      // 드래프트로 시드된 기존 공정도 함께 남습니다.
      expect(after.processes.length, greaterThan(before.length));
      // 저장해도 편집 화면은 그대로 — 이어서 칠할 수 있습니다.
      expect(container.read(employerSitesProvider).processSession, isNotNull);
    });

    testWidgets("'공종 폼 저장'이 '추후 연동됩니다' 대신 실제로 저장한다", (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
      await tester.pumpAndSettle();
      await goEmployerSchedule(tester);

      await tapVisible(tester, siteExpandToggle('강남 자이 아파트 인테리어'));
      await tapVisible(tester, find.text('+ 공종 스케줄'));

      // 전에는 여기서 '공종 폼 저장은 추후 연동됩니다.'만 떴습니다.
      await tapVisible(tester, find.text('공종 폼 저장'));

      expect(find.textContaining('공종 폼을 저장했습니다'), findsOneWidget);
      expect(find.text('공종 폼 저장은 추후 연동됩니다.'), findsNothing);
    });
  });

  group('93 새 구인 알림 스위치', () {
    testWidgets('켜고 끈 값이 기기에 남고, 꺼져 있으면 한 줄로 안내한다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
      await tester.pumpAndSettle();

      await tester.tap(navLabel('My'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('설정'));

      // 전에는 '준비 중' 글자만 있는 표시 전용 줄이었습니다.
      expect(find.text('새 구인 알림'), findsOneWidget);
      expect(find.text('꺼짐 · 알림을 받지 않습니다'), findsOneWidget);
      expect(find.text('준비 중'), findsNothing);

      await tapVisible(
        tester,
        find.byKey(const ValueKey<String>('job-alert-switch')),
      );

      expect(find.text('켜짐 · 새 구인 공고 알림을 받습니다'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(okJobAlertKey), isTrue);
    });

    testWidgets('저장된 값은 앱을 새로 열어도 그대로다', (tester) async {
      SharedPreferences.setMockInitialValues({okJobAlertKey: true});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(jobAlertProvider), isFalse, reason: '읽기 전 기본값');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));

      expect(container.read(jobAlertProvider), isTrue);
    });
  });

  group('94 이번 달 수입 환산 줄', () {
    test('반나절이 섞이면 곱셈 줄을 쓰지 않고 총 품수로 말한다', () {
      final income = WorkerIncomeMock.fromShifts(Mocks.workerShifts);

      expect(income.days, 12);
      expect(income.totalPoom, 12);
      expect(income.totalAmount, 3120000);
      expect(income.hasHalfDays, isTrue);
      expect(
        income.daysTimesRateMatches,
        isTrue,
        reason: '이 달은 우연히 딱 맞습니다 — 그래도 단가 하나로 쓰지 않습니다',
      );
      expect(income.isSimpleMultiplication, isFalse);
      expect(income.ratePerPoom, 260000);
    });

    test('모두 하루치면 곱셈 한 줄로 정확히 말한다', () {
      final day = today();
      final shifts = [
        for (var i = 0; i < 2; i++)
          WorkerShiftMock(
            id: 'shift-$i',
            companyName: '대성인테리어',
            employerPhone: '010-0000-0000',
            siteName: '강남 자이 아파트 인테리어',
            processName: '목공',
            date: day.add(Duration(days: i)),
            poom: 1,
            dailyWage: 260000,
            colorIndex: 0,
          ),
      ];
      final income = WorkerIncomeMock.fromShifts(shifts);

      expect(income.hasHalfDays, isFalse);
      expect(income.isSimpleMultiplication, isTrue);
      expect(income.days, 2);
      expect(income.ratePerPoom, 260000);
    });

    testWidgets('수입 카드가 12일 · 12품과 품당 단가로 적힌다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const Scaffold(body: WorkerDashboardPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 전에는 '12일 × 1품 × 260,000원' — 단가 하나로 계산해 오해를 샀습니다.
      expect(find.text('12일 · 12품'), findsOneWidget);
      expect(find.text('일당 건이 섞여 1품을 260,000원으로 환산'), findsOneWidget);
      expect(find.textContaining('1품 ×'), findsNothing);
    });
  });
}

/// 전화 걸기를 가로채는 가짜 런처 — 실제 다이얼을 열지 않고 요청만 적습니다.
class _RecordingLauncher extends UrlLauncherPlatform {
  final List<String> launched = [];
  UrlLauncherPlatform? _previous;

  void install() {
    _previous = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = this;
  }

  void restore() {
    final previous = _previous;
    if (previous != null) UrlLauncherPlatform.instance = previous;
  }

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => true;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add(url);
    return true;
  }
}
