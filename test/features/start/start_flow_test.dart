import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/contacts/presentation/contacts_ledger_page.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 시작 화면(입구) · 첫 실행 안내 · 기술자 프로필 · 업체 회사 정보 ·
/// 준비 중 안내 시트 · 빈 상태 · 로그아웃.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// 시작 화면을 이미 지난 상태 (대부분의 화면 검사용)
  void passedStart() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    Size size = const Size(900, 1400),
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
      find.descendant(of: find.byType(ModeSwitcher), matching: find.text(label)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> goMy(WidgetTester tester) async {
    await tester.tap(navLabel('My'));
    await tester.pumpAndSettle();
  }

  testWidgets('첫 실행 — 시작 화면이 먼저 뜨고, 카카오는 안내 시트, 둘러보기는 홈으로',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester);

    // 시작 화면
    expect(find.text('오더킹'), findsOneWidget);
    expect(find.textContaining('구인·구직'), findsOneWidget);
    expect(find.text('카카오로 시작하기'), findsOneWidget);
    expect(find.text('먼저 둘러보기'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    // 카카오 — 아직 열리지 않았다는 안내만
    await tester.tap(find.text('카카오로 시작하기'));
    await tester.pumpAndSettle();
    expect(find.textContaining('카카오 로그인은 준비 중입니다'), findsWidgets);
    expect(find.textContaining('로그인 없이 [먼저 둘러보기]로 앱을 둘러볼 수 있습니다'), findsOneWidget);
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(find.text('먼저 둘러보기'), findsOneWidget);

    // 둘러보기 — 데모 데이터로 홈(업체 스케줄)
    await tester.tap(find.text('먼저 둘러보기'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(navLabel('현장'), findsOneWidget);
    expect(navLabel('구인'), findsOneWidget);

    // 한 번 들어갔다는 사실이 저장된다
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('ok_start_passed'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('다음 실행 — 시작 화면을 건너뛰고 바로 홈', (tester) async {
    passedStart();
    await pumpApp(tester);

    expect(find.text('먼저 둘러보기'), findsNothing);
    // 스펙 1.1 (v1.9.0): 앱을 열면 구인구직 게시판이 먼저 보입니다 (업체 탭 1 = 구인).
    expect(navLabel('구인'), findsOneWidget);
    expect(find.textContaining('구인공고'), findsWidgets);
    // 스케줄 탭으로 옮기면 현장 추가 줄이 있습니다.
    await tester.tap(navLabel('현장'));
    await tester.pumpAndSettle();
    expect(find.text('현장명 입력 후 추가'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('첫 실행 안내 카드는 한 번만 — [알겠습니다]를 누르면 다시 안 뜬다',
      (tester) async {
    SharedPreferences.setMockInitialValues({'ok_start_passed': true});
    await pumpApp(tester);
    // 첫 실행 안내 카드는 스케줄 화면에 있습니다 — 게시판 첫 화면에서 스케줄 탭으로 옮깁니다.
    await tester.tap(navLabel('현장'));
    await tester.pumpAndSettle();

    expect(find.text('오더킹 처음 오셨네요'), findsOneWidget);
    expect(
      find.textContaining('현장을 등록하면 달력에 막대로 섭니다'),
      findsOneWidget,
    );

    await tester.tap(find.text('알겠습니다'));
    await tester.pumpAndSettle();

    expect(find.text('오더킹 처음 오셨네요'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('ok_first_run_guide_seen'), isTrue);
  });

  testWidgets('기술자 My — 이름·전화가 보이고, 내 프로필에서 고쳐 저장한다',
      (tester) async {
    passedStart();
    await pumpApp(tester);
    await switchMode(tester, '워커');
    await goMy(tester);

    // 이름은 위 카드와 내 평판(닉네임 덩어리)에 함께 보입니다.
    expect(find.text('봉담 목수'), findsWidgets);
    expect(find.text('010-1234-5678'), findsOneWidget);

    // 내 프로필 — 진입
    await tester.tap(find.byKey(const Key('my-profile-card')));
    await tester.pumpAndSettle();
    expect(find.text('경력 연차'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('worker-profile-name')), '김테스트');
    await tester.enterText(
      find.byKey(const Key('worker-profile-phone')),
      '010-9999-8888',
    );
    await tester.enterText(
      find.byKey(const Key('worker-profile-intro')),
      '중문 위주입니다',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.text('프로필을 저장했습니다.'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('ok_worker_profile') ?? '';
    expect(saved, contains('김테스트'));
    expect(saved, contains('010-9999-8888'));

    // My로 돌아오면 이름·전화가 바뀐 값으로 보인다
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    expect(find.text('김테스트'), findsOneWidget);
    expect(find.text('010-9999-8888'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('업체 My — 회사 정보에서 회사명·담당자·전화를 저장한다', (tester) async {
    passedStart();
    await pumpApp(tester);
    await goMy(tester);

    // 업체 My — 회사명·담당자·전화가 보인다 (위 카드 + 내 평판)
    expect(find.text('봉담 인테리어'), findsWidgets);
    expect(find.text('010-1234-5678'), findsOneWidget);
    expect(find.textContaining('담당 홍길동'), findsOneWidget);

    await tester.tap(find.byKey(const Key('my-profile-card')));
    await tester.pumpAndSettle();
    expect(find.text('사업자등록번호 (선택)'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('company-name')), '테스트 인테리어');
    await tester.enterText(find.byKey(const Key('company-manager')), '박담당');
    await tester.enterText(find.byKey(const Key('company-phone')), '010-7777-6666');
    await tester.pumpAndSettle();

    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.text('회사 정보를 저장했습니다.'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('ok_company_profile') ?? '', contains('테스트 인테리어'));

    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    expect(find.text('테스트 인테리어'), findsOneWidget);
    expect(find.text('010-7777-6666'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('My의 안심 서류·고객센터·세무 내보내기·약관·탈퇴 화면이 열린다',
      (tester) async {
    passedStart();
    await pumpApp(tester);
    await switchMode(tester, '워커');
    await goMy(tester);

    // 안심 서류 — 서버 미저장 원칙 안내 (스펙 1.10)
    await tester.dragUntilVisible(
      find.byKey(const Key('my-safety-docs')),
      find.byKey(const Key('my-scroll')),
      const Offset(0, -200),
    );
    await tester.tap(find.byKey(const Key('my-safety-docs')));
    await tester.pumpAndSettle();
    expect(find.textContaining('안심 서류 이미지는 서버에 저장하지 않습니다'), findsOneWidget);
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();

    // 고객센터 — 안내 문구 + 문의 이메일 링크만 (스펙 2.4.1)
    await tester.dragUntilVisible(
      find.text('고객센터'),
      find.byKey(const Key('my-scroll')),
      const Offset(0, -200),
    );
    await tester.tap(find.text('고객센터'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('customer-center-email')), findsOneWidget);
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();

    // 세무 내보내기 — 동의 문구(4.5)를 거쳐 장부 미리보기
    await tester.dragUntilVisible(
      find.byKey(const Key('my-tax-export')),
      find.byKey(const Key('my-scroll')),
      const Offset(0, -200),
    );
    await tester.tap(find.byKey(const Key('my-tax-export')));
    await tester.pumpAndSettle();
    expect(find.text('세무 자료 내보내기 동의'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tax-export-agree')));
    await tester.pumpAndSettle();
    expect(find.textContaining('세무 내보내기 동의 완료'), findsOneWidget);
    expect(find.text('정산 장부 미리보기'), findsOneWidget);
    // 표 미리보기와 CSV 문자열 확인
    expect(find.byKey(const Key('term-placeholder-never')), findsNothing);
    await tester.dragUntilVisible(
      find.byKey(const Key('tax-export-toggle-csv')),
      find.byType(ListView).last,
      const Offset(0, -160),
    );
    await tester.tap(find.byKey(const Key('tax-export-toggle-csv')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tax-export-csv-preview')), findsOneWidget);
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();

    // 약관 · 개인정보 → 탈퇴 화면
    await tester.dragUntilVisible(
      find.byKey(const Key('my-terms')),
      find.byKey(const Key('my-scroll')),
      const Offset(0, -200),
    );
    await tester.tap(find.byKey(const Key('my-terms')));
    await tester.pumpAndSettle();
    expect(find.text('개인정보 처리방침'), findsOneWidget);
    await tester.tap(find.byKey(const Key('terms-open-withdraw')));
    await tester.pumpAndSettle();
    expect(find.text('회원 탈퇴 전에 확인해 주세요'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('로그아웃하면 시작 화면으로 돌아가고, 다음 실행도 시작 화면부터',
      (tester) async {
    passedStart();
    await pumpApp(tester);
    await goMy(tester);

    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();
    expect(find.text('로그아웃할까요?'), findsOneWidget);
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('로그아웃')),
    );
    await tester.pumpAndSettle();

    expect(find.text('먼저 둘러보기'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('ok_start_passed'), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('인맥 0명 — 빈 화면 대신 안내가 보인다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(body: ContactsLedgerPage(contacts: [])),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0명 저장'), findsOneWidget);
    expect(find.text('저장된 인맥이 없습니다.'), findsOneWidget);
    expect(find.textContaining('인맥은 함께 일한 사람이 쌓입니다'), findsOneWidget);
  });

  testWidgets('360dp — 시작 화면·프로필·회사 정보가 넘치지 않는다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester, size: const Size(360, 740));
    expect(tester.takeException(), isNull, reason: '시작 화면');

    await tester.tap(find.text('먼저 둘러보기'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '홈');

    // 업체 My → 회사 정보
    await goMy(tester);
    await tester.tap(find.byKey(const Key('my-profile-card')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '회사 정보');
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();

    // 기술자 My → 내 프로필
    await switchMode(tester, '워커');
    await goMy(tester);
    await tester.tap(find.byKey(const Key('my-profile-card')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '내 프로필');
  });
}
