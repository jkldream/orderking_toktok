import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/core/utils/phone_number.dart';
import 'package:order_king/core/utils/tel_launcher.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/presentation/employer_calendar_page.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_month_calendar.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_site_card.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/site_edit_bottom_sheet.dart';
import 'package:order_king/features/employer/contacts/presentation/employer_contacts_page.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/features/employer/job_register/presentation/job_registration_page.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 구름이(Muse) '2차 검수 잔존 4건 + 추가' 회귀 테스트.
///
/// 1.2 막대 식별 — 달력 아래 현장 색 범례(색 + 현장명), 빈 달 안내, 범례 탭 이동
/// 1.3 입력 검증 — 연락처(숫자·하이픈) 형식, 현장명 빈 값·중복 안내
/// 1.5 전월 막대 — 지난달에 걸친 현장이 전월 화면에서도 보인다
/// 2.2 전화 버튼 — 열 수 없는 환경에서 번호 안내 다이얼로그가 반드시 뜬다
/// 추가 — 현장명 수정·현장 삭제 버튼, 계약이 있으면 삭제 차단
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
    TelLauncher.debugLauncher = (_) async => false;
  });

  tearDown(() => TelLauncher.debugLauncher = null);

  Future<ProviderContainer> pumpPage(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(420, 1800),
    ProviderContainer? container,
  }) async {
    final scope = container ?? ProviderContainer();
    if (container == null) addTearDown(scope.dispose);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(body: SafeArea(child: page)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return scope;
  }

  EmployerSiteMock site({
    String id = 's-1',
    String name = '테스트 현장',
    DateTime? start,
    DateTime? end,
    int color = 0,
    String phone = '010-1234-5678',
  }) {
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    return EmployerSiteMock(
      id: id,
      siteName: name,
      startDate: start ?? day,
      endDate: end ?? day.add(const Duration(days: 5)),
      rainbowIndex: color,
      clientPhone: phone,
    );
  }

  // ── 1.2 막대 식별: 현장 이름이 막대 위에 직접 ──────────────────
  // (2026-12-17 구름이 추가 검수 13 — 달력 아래 색 범례를 없애고 막대에 이름을 찍음)
  group('1.2 막대 식별', () {
    testWidgets('달력 막대 위에 현장 이름이 직접 찍히고, 누르면 그 현장 카드가 열린다',
        (tester) async {
      final today = DateTime.now();
      final a = site(id: 's-a', name: '막대 현장 A', color: 0);
      final b = site(
        id: 's-b',
        name: '막대 현장 B',
        color: 1,
        start: DateTime(today.year, today.month, 20),
        end: DateTime(today.year, today.month, 25),
      );
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(initialSites: [a, b]),
          ),
        ],
      );
      addTearDown(container.dispose);
      // 2026-12-19 통일 — 좁은 막대에서는 이름을 `…`로 줄이므로, 전체 이름이 들어가는
      // 넓이(800)에서 막대에 이름이 그대로 찍힘을 확인합니다.
      await pumpPage(
        tester,
        const EmployerCalendarPage(),
        container: container,
        size: const Size(800, 1800),
      );

      // 색 범례는 없앴고, 막대가 현장 이름을 직접 들고 있습니다.
      expect(find.byKey(const ValueKey('site-color-legend')), findsNothing);
      Finder barsOf(String id) => find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key as ValueKey<String>).value.startsWith('site-bar-$id-'),
      );
      final barA = barsOf('s-a');
      expect(barA, findsWidgets);
      expect(
        find.descendant(of: barA.first, matching: find.text('막대 현장 A')),
        findsOneWidget,
      );

      // 막대의 B를 누르면 B의 날짜(20일)로 이동하고 B 카드가 펼쳐집니다.
      final barB = barsOf('s-b');
      expect(barB, findsWidgets);
      await tester.tap(barB.first);
      await tester.pumpAndSettle();
      final state = container.read(employerSitesProvider);
      expect(state.selectedDate.day, 20);
      expect(state.expandedSiteId, 's-b');
      expect(
        find.descendant(
          of: find.byType(EmployerSiteCard),
          matching: find.text('막대 현장 B'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('이 달에 걸친 현장이 없으면 막대가 사라진 게 아니라 빈 달임을 알려 준다',
        (tester) async {
      final now = DateTime.now();
      final lastMonthOnly = site(
        id: 's-old',
        name: '지난달에만 있던 현장',
        start: DateTime(now.year, now.month - 1, 3),
        end: DateTime(now.year, now.month - 1, 20),
      );
      await tester.binding.setSurfaceSize(const Size(400, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: EmployerMonthCalendar(
              focusedMonth: DateTime(now.year, now.month),
              selectedDate: DateTime(now.year, now.month, 15),
              sites: [lastMonthOnly],
              onSelectDate: (_) {},
              onShiftMonth: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('calendar-empty-month-note')),
        findsOneWidget,
      );
      expect(find.text('이 달에 걸친 현장이 없습니다.'), findsOneWidget);
    });
  });

  // ── 1.3 입력 검증 ───────────────────────────────────────────────
  group('1.3 입력 검증', () {
    test('전화번호는 숫자·하이픈 형식만 통과한다', () {
      expect(PhoneNumber.isValid('010-1234-5678'), isTrue);
      expect(PhoneNumber.isValid('01012345678'), isTrue);
      expect(PhoneNumber.isValid('02-123-4567'), isTrue);
      expect(PhoneNumber.isValid('+82 10-1234-5678'), isTrue);
      expect(PhoneNumber.isValid('010-가나다-1234'), isFalse);
      expect(PhoneNumber.isValid('공일공-1234-5678'), isFalse);
      expect(PhoneNumber.isValid('010-12'), isFalse);
      expect(PhoneNumber.isValid('1234-5678'), isFalse);
      expect(PhoneNumber.isValid(''), isFalse);
      expect(PhoneNumber.optionalError(''), isNull);
      expect(PhoneNumber.optionalError('010-1234-5678'), isNull);
      expect(PhoneNumber.optionalError('010-abcd-5678'),
          PhoneNumber.invalidMessage);
    });

    testWidgets('현장 정보 수정에서 연락처에 글자가 들어오면 인라인 오류로 저장을 막는다',
        (tester) async {
      final target = site(phone: '010-1111-2222');
      String? savedPhone;
      var saved = 0;

      await pumpPage(
        tester,
        Builder(
          builder: (context) => SingleChildScrollView(
            child: SiteEditBottomSheet(
              site: target,
              onSave:
                  ({
                    required siteName,
                    required address,
                    required clientName,
                    required clientPhone,
                  }) {
                    saved++;
                    savedPhone = clientPhone;
                  },
              onColorChange: (_) {},
              onRequestDelete: () {},
            ),
          ),
        ),
      );

      // 키보드로는 글자가 들어가지 않지만, 붙여넣기로 들어온 값을 그대로 저장하지 않습니다.
      await tester.enterText(
        find.byKey(const Key('site-edit-phone-field')),
        '010-가나다-3333',
      );
      await tester.tap(find.byKey(const Key('site-edit-save')));
      await tester.pumpAndSettle();

      expect(saved, 0);
      expect(find.text(PhoneNumber.invalidMessage), findsWidgets);

      // 올바른 번호로 고치면 저장됩니다.
      await tester.enterText(
        find.byKey(const Key('site-edit-phone-field')),
        '010-3333-4444',
      );
      await tester.tap(find.byKey(const Key('site-edit-save')));
      await tester.pumpAndSettle();
      expect(saved, 1);
      expect(savedPhone, '010-3333-4444');
    });

    testWidgets('현장명을 비우면 인라인 오류를 띄우고 저장하지 않는다', (tester) async {
      var saved = 0;
      await pumpPage(
        tester,
        Builder(
          builder: (context) => SingleChildScrollView(
            child: SiteEditBottomSheet(
              site: site(name: '이름 있는 현장'),
              onSave:
                  ({
                    required siteName,
                    required address,
                    required clientName,
                    required clientPhone,
                  }) {
                    saved++;
                  },
              onColorChange: (_) {},
              onRequestDelete: () {},
            ),
          ),
        ),
      );

      await tester.enterText(
        find.byKey(const Key('site-edit-name-field')),
        '   ',
      );
      await tester.tap(find.byKey(const Key('site-edit-save')));
      await tester.pumpAndSettle();

      expect(saved, 0);
      expect(find.text('현장명을 입력해 주세요.'), findsWidgets);
      expect(find.byKey(const Key('site-edit-save')), findsOneWidget);
    });

    testWidgets('같은 이름의 현장이 있으면 한 번 더 묻고, [다시 입력]이면 저장하지 않는다',
        (tester) async {
      var saved = 0;
      await pumpPage(
        tester,
        Builder(
          builder: (context) => SingleChildScrollView(
            child: SiteEditBottomSheet(
              site: site(name: '원래 이름'),
              isNameTaken: (name) => name == '이미 있는 현장',
              onSave:
                  ({
                    required siteName,
                    required address,
                    required clientName,
                    required clientPhone,
                  }) {
                    saved++;
                  },
              onColorChange: (_) {},
              onRequestDelete: () {},
            ),
          ),
        ),
      );

      await tester.enterText(
        find.byKey(const Key('site-edit-name-field')),
        '이미 있는 현장',
      );
      await tester.tap(find.byKey(const Key('site-edit-save')));
      await tester.pumpAndSettle();

      expect(find.text('같은 이름의 현장이 있습니다'), findsOneWidget);
      await tester.tap(find.text('다시 입력'));
      await tester.pumpAndSettle();
      expect(saved, 0);

      // [그래도 저장]을 누르면 저장합니다.
      await tester.tap(find.byKey(const Key('site-edit-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('site-edit-duplicate-save')));
      await tester.pumpAndSettle();
      expect(saved, 1);
    });

    test('공고 등록은 구인자 연락처에 글자가 섞이면 등록을 막는다', () {
      final n = JobRegistrationNotifier();
      n.setSiteName('연락처 검증 현장');
      n.setTrade('목공');
      n.setAddress(region: '서울 강남', addressDetail: '상세주소');
      n.selectPayment('당일');
      n.setEmployerName('홍길동');
      n.setEmployerPhone('010-가나다-1234');

      expect(n.state.canSubmit, isFalse);
      expect(n.state.missingLabels, contains('구인자 연락처(숫자와 하이픈)'));

      n.setEmployerPhone('010-1234-5678');
      expect(n.state.canSubmit, isTrue);
    });

    testWidgets('공고 등록 화면의 연락처 칸도 형식이 틀리면 인라인 오류를 보여 준다',
        (tester) async {
      await pumpPage(
        tester,
        const JobRegistrationPage(),
        size: const Size(800, 1600),
      );

      final phoneField = find.byKey(const Key('job-employer-phone'));
      await tester.scrollUntilVisible(
        phoneField,
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.enterText(phoneField, '010-가나다-5678');
      await tester.pumpAndSettle();

      expect(find.text(PhoneNumber.invalidMessage), findsOneWidget);
      final button = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, '구인 공고 등록하기'),
      );
      expect(button.onPressed, isNull);
    });
  });

  // ── 1.5 전월 막대 ───────────────────────────────────────────────
  group('1.5 전월 막대', () {
    test('데모 현장에는 지난달에 걸친 공사가 있어 전월 화면에도 막대가 선다', () {
      final now = DateTime.now();
      final monthStart = DateTime(now.year, now.month, 1);
      final prevMonthStart = DateTime(now.year, now.month - 1, 1);
      final prevMonthEnd = DateTime(now.year, now.month, 0);

      final prevOverlapping = Mocks.sites.where(
        (s) => !s.endDate.isBefore(prevMonthStart) &&
            !s.startDate.isAfter(prevMonthEnd),
      );
      // 1차 검수에서 자르는 식은 고쳤지만, 목업에 지난달 공사가 없어 화면이 비어
      // 보였습니다 — 이제 지난달 공사가 실제로 있습니다.
      expect(prevOverlapping, isNotEmpty);
      expect(
        prevOverlapping.any((s) => s.endDate.isAfter(prevMonthEnd)),
        isTrue,
        reason: '지난달에서 이번 달로 이어지는 현장이 있어야 합니다',
      );
      expect(
        prevOverlapping.any((s) => s.endDate.isBefore(monthStart)),
        isTrue,
        reason: '지난달 안에서 끝난 현장도 있어야 합니다',
      );
    });

    testWidgets('‹ 로 지난달을 열면 전월 막대가 보인다', (tester) async {
      await pumpPage(
        tester,
        const EmployerCalendarPage(),
        size: const Size(420, 1500),
      );

      int barCount() => tester
          .widgetList<Positioned>(find.byType(Positioned))
          .where((p) => p.height == EmployerMonthCalendar.siteBarHeight)
          .length;

      await tester.tap(find.byIcon(Icons.chevron_left).first);
      await tester.pumpAndSettle();

      final now = DateTime.now();
      final expected = '${now.year}년 ${now.month - 1 > 0 ? now.month - 1 : 12}월';
      expect(
        find.text(expected),
        findsOneWidget,
        reason: '전월 제목이 보여야 합니다 (연말이면 12월)',
      );
      expect(barCount(), greaterThan(0));
    });
  });

  // ── 2.2 전화 버튼 ───────────────────────────────────────────────
  group('2.2 전화 버튼', () {
    testWidgets('전화 앱을 열 수 없으면 번호가 담긴 안내 다이얼로그가 뜬다', (tester) async {
      await pumpPage(
        tester,
        const EmployerContactsPage(),
        size: const Size(420, 1600),
      );

      final call = find.byTooltip('${Mocks.directory.first.nickname}에게 전화');
      await tester.ensureVisible(call);
      await tester.tap(call);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('tel-fallback-dialog')), findsOneWidget);
      expect(
        find.text(Mocks.directory.first.phone),
        findsOneWidget,
        reason: '안내 다이얼로그에 전화번호가 보여야 합니다',
      );

      await tester.tap(find.byKey(const Key('tel-copy-number')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tel-fallback-dialog')), findsNothing);
    });

    testWidgets('전화 앱이 열리면 안내 다이얼로그를 띄우지 않는다', (tester) async {
      final uris = <Uri>[];
      TelLauncher.debugLauncher = (uri) async {
        uris.add(uri);
        return true;
      };
      await pumpPage(
        tester,
        const EmployerContactsPage(),
        size: const Size(420, 1600),
      );

      final call = find.byTooltip('${Mocks.directory.first.nickname}에게 전화');
      await tester.ensureVisible(call);
      await tester.tap(call);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('tel-fallback-dialog')), findsNothing);
      expect(uris.single.scheme, 'tel');
      expect(uris.single.path, PhoneNumber.telDigits(Mocks.directory.first.phone));
    });
  });

  // ── 추가: 현장명 수정·삭제·마감은 편집 시트 안 ──────────────
  group('추가 현장명 수정·삭제', () {
    testWidgets('카드는 편집 아이콘을 들고 있고, 누르면 편집 시트에 삭제·마감이 있다',
        (tester) async {
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(initialSites: [site(name: '수정할 현장')]),
          ),
        ],
      );
      addTearDown(container.dispose);
      await pumpPage(tester, const EmployerCalendarPage(), container: container);

      // 카드 겉면에는 이름 수정 아이콘 하나만 — 삭제·마감은 편집 시트 안으로 옮겼습니다.
      final edit = find.byKey(const ValueKey('site-edit-button'));
      expect(edit, findsOneWidget);
      expect(find.byKey(const ValueKey('site-delete-button')), findsNothing);

      await tester.ensureVisible(edit);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.text('현장 정보 수정'), findsOneWidget);
      expect(find.byKey(const Key('site-edit-delete')), findsOneWidget);
      expect(find.byKey(const Key('site-edit-close')), findsOneWidget);
    });

    testWidgets('현장 삭제를 확인하면 달력과 카드에서 사라진다', (tester) async {
      final container = ProviderContainer(
        overrides: [
          employerSitesProvider.overrideWith(
            (ref) => EmployerSitesNotifier(
              initialSites: [site(id: 's-del', name: '지울 현장')],
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      await pumpPage(tester, const EmployerCalendarPage(), container: container);

      await tester.ensureVisible(
        find.byKey(const ValueKey('site-edit-button')),
      );
      await tester.tap(find.byKey(const ValueKey('site-edit-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('site-edit-delete')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('site-delete-confirm')), findsOneWidget);

      await tester.tap(find.byKey(const Key('site-delete-confirm')));
      await tester.pumpAndSettle();

      expect(container.read(employerSitesProvider).sites, isEmpty);
      expect(find.byType(EmployerSiteCard), findsNothing);
    });

    testWidgets('진행 중인 계약이 있는 현장은 삭제를 막고 이유를 보여 준다', (tester) async {
      // 데모 site-1(강남)에는 오늘 이후까지 배치된 기술자가 있습니다.
      await pumpPage(
        tester,
        const EmployerCalendarPage(),
        container: ProviderContainer(),
      );

      final card = find.byType(EmployerSiteCard).first;
      await tester.ensureVisible(card);
      final edit = find.byKey(const ValueKey('site-edit-button')).first;
      await tester.ensureVisible(edit);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('site-edit-delete')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('site-delete-blocked')), findsOneWidget);
      expect(find.byKey(const Key('site-delete-confirm')), findsNothing);
      expect(find.text('닫기'), findsOneWidget);
    });
  });
}
