import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/features/admin/application/admin_access_provider.dart';
import 'package:order_king/features/admin/application/operator_role_provider.dart';
import 'package:order_king/features/admin/application/admin_map_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 관리자 화면 — 숫자 네 자리 잠금 · 지역별 집계 합계 · 지도 핀 ·
/// 업체 읽기 전용 열람 · 열람 기록 · 360dp 넘침 없음.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // 시작 화면을 지나온 상태로 시작합니다 (입구 동작은 start_flow_test.dart).
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  /// 테스트용 잠금 번호 — 실제 번호는 코드에 평문으로 두지 않습니다.
  const testPasscode = '1357';

  Future<void> pumpApp(WidgetTester tester, {Size size = const Size(900, 1400)}) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        // 위젯 테스트에서는 OSM 타일을 받지 않습니다. 핀은 그대로 그려집니다.
        overrides: [
          adminMapTilesEnabledProvider.overrideWithValue(false),
          // 잠금 번호는 해시로만 비교합니다 — 테스트는 테스트용 해시를 끼웁니다.
          adminPasscodeHashProvider.overrideWithValue(
            hashAdminPasscode(testPasscode),
          ),
          // '관리자' 행은 운영자 역할일 때만 보입니다 (스펙 2.4.2·3.5).
          // 이 테스트는 운영자 조건을 만족시켜 기존 관리자 흐름을 그대로 확인합니다.
          operatorRoleProvider.overrideWith((ref) => true),
        ],
        child: const OrderKingApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder navLabel(String label) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      );

  Future<void> openAdminFromMy(WidgetTester tester) async {
    await tester.tap(navLabel('My'));
    await tester.pumpAndSettle();
    // My가 길어져 관리자 행은 아래에 있습니다 — 그 줄이 보일 때까지 내립니다.
    await tester.dragUntilVisible(
      find.text('관리자'),
      find.byKey(const Key('my-scroll')),
      const Offset(0, -240),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('관리자'));
    await tester.pumpAndSettle();
  }

  /// 관리자 대시보드를 target 이 보일 때까지 내립니다.
  Future<void> scrollAdminTo(WidgetTester tester, Finder target) async {
    final scrollable = find.byKey(const Key('admin-scroll'));
    for (var i = 0; i < 24; i++) {
      if (target.evaluate().isNotEmpty) {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        return;
      }
      await tester.drag(scrollable, const Offset(0, -240));
      await tester.pumpAndSettle();
    }
    fail('관리자 화면에서 찾지 못했습니다: $target');
  }

  Future<void> unlock(WidgetTester tester) async {
    for (final digit in testPasscode.split('')) {
      await tester.tap(find.byKey(Key('admin-key-$digit')));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('My 맨 아래 관리자 행 → 숫자 네 자리 잠금 → 맞는 번호로 통과', (tester) async {
    await pumpApp(tester);
    await openAdminFromMy(tester);

    // 잠금 화면: 운영자 전용 안내가 보이고, 잠금 번호는 화면에 찍지 않는다.
    expect(find.text('관리자 화면'), findsOneWidget);
    expect(find.text('운영자만 들어올 수 있습니다'), findsOneWidget);
    expect(find.textContaining(testPasscode), findsNothing);
    expect(find.text('① 지역별 집계'), findsNothing);

    // 틀린 번호는 통과하지 못한다.
    for (final digit in ['1', '2', '3', '4']) {
      await tester.tap(find.byKey(Key('admin-key-$digit')));
      await tester.pumpAndSettle();
    }
    expect(find.text('코드가 맞지 않습니다. 다시 눌러 주세요.'), findsOneWidget);
    expect(find.text('① 지역별 집계'), findsNothing);

    // 맞는 번호 → 관리자 화면
    await unlock(tester);
    expect(find.text('① 지역별 집계'), findsOneWidget);
    expect(find.text('읽기 전용 — 이 화면에서는 아무것도 바뀌지 않습니다'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('지역별 집계 — 여섯 지역과 합계 행(현장 9 · 공고 9 · 품수 70)', (tester) async {
    await pumpApp(tester);
    await openAdminFromMy(tester);
    await unlock(tester);

    for (final region in ['화성 봉담', '화성 동탄', '수원', '오산', '평택', '서울 강남']) {
      expect(find.text(region), findsWidgets, reason: region);
    }
    expect(find.text('합계'), findsOneWidget);
    // 이번 달 품수 합계 14.5 + 9 + 12 + 7.5 + 11 + 16 = 70
    expect(find.text('70'), findsOneWidget);
    // 6개 지역
    expect(find.text('6개 지역'), findsOneWidget);

    // 지역을 누르면 업체 목록이 그 지역만 걸러진다.
    await tester.tap(find.byKey(const Key('admin-region-hwaseong-bongdam')));
    await tester.pumpAndSettle();
    expect(find.text('이 지역 업체만 보는 중'), findsOneWidget);
    expect(find.text('1곳'), findsOneWidget);
    expect(find.byKey(const Key('admin-employer-admin-emp-1')), findsOneWidget);
    expect(find.byKey(const Key('admin-employer-admin-emp-2')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('지도 핀 — 지역별 구인공고 수가 찍히고, 핀을 누르면 지역 요약', (tester) async {
    await pumpApp(tester);
    await openAdminFromMy(tester);
    await unlock(tester);

    expect(find.text('© OpenStreetMap'), findsOneWidget);
    for (final code in [
      'hwaseong-bongdam',
      'hwaseong-dongtan',
      'suwon',
      'osan',
      'pyeongtaek',
      'gangnam',
    ]) {
      expect(find.byKey(Key('admin-pin-$code')), findsOneWidget, reason: code);
    }

    await tester.tap(find.byKey(const Key('admin-pin-suwon')));
    await tester.pumpAndSettle();
    expect(find.text('현장 2건 · 공고 1건 · 이번 달 12품'), findsOneWidget);
    expect(find.text('수원 공간디자인'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('업체를 열면 읽기 전용 배너 · 추가/수정 버튼 없음 · 열람 기록 1건', (tester) async {
    await pumpApp(tester);
    await openAdminFromMy(tester);
    await unlock(tester);

    await scrollAdminTo(
      tester,
      find.byKey(const Key('admin-employer-admin-emp-1')),
    );
    await tester.tap(find.byKey(const Key('admin-employer-admin-emp-1')));
    await tester.pumpAndSettle();

    expect(find.text('관리자 열람 · 읽기 전용'), findsOneWidget);
    expect(find.text('봉담 인테리어'), findsOneWidget);
    // 업체 스케줄 화면 그대로 — 현장 카드가 뜨고, 추가 바/수정 아이콘이 없다.
    expect(find.text('봉담 중문 교체'), findsWidgets);
    expect(find.text('현장명 입력 후 추가'), findsNothing);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);

    // 스케줄 카드를 펼쳐도 공정추가·인력배치·지원하기 버튼이 없다.
    await tester.tap(find.text('봉담 중문 교체').first);
    await tester.pumpAndSettle();
    expect(find.text('+ 공종 스케줄'), findsNothing);
    expect(find.text('인력배치'), findsNothing);

    // 구인 탭 — 그 업체 공고만, 지원하기 버튼 없음
    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('구인')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('구인공고 2건'), findsOneWidget);
    expect(find.text('지원하기'), findsNothing);
    // 카드를 펼쳐도 지원하기·현장 한마디(댓글 입력)가 없다.
    await tester.tap(find.text('봉담 아파트 붙박이장').first);
    await tester.pumpAndSettle();
    expect(find.text('지원하기'), findsNothing);
    expect(find.text('현장 한마디'), findsNothing);

    // 인맥 탭 — 그 업체 장부
    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('인맥')),
    );
    await tester.pumpAndSettle();
    expect(find.text('3명 저장'), findsOneWidget);

    // 뒤로 → 열람 기록 1건
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    await scrollAdminTo(tester, find.text('열람 기록'));
    expect(find.text('열람 기록'), findsOneWidget);
    expect(find.text('1건'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('갤럭시 폭(360)에서 관리자 화면·업체 열람이 넘치지 않는다', (tester) async {
    await pumpApp(tester, size: const Size(360, 740));
    await openAdminFromMy(tester);
    await unlock(tester);
    expect(tester.takeException(), isNull, reason: '관리자 대시보드');

    // 집계 표·지도·업체 목록·열람 기록까지 차례로 내려 보며 넘침을 확인한다.
    for (final target in [
      find.text('② 지도'),
      find.text('③ 업체 목록'),
      find.byKey(const Key('admin-employer-admin-emp-1')),
      find.byKey(const Key('admin-employer-admin-emp-6')),
      find.text('열람 기록'),
    ]) {
      await scrollAdminTo(tester, target);
      expect(tester.takeException(), isNull, reason: '$target');
    }

    await scrollAdminTo(
      tester,
      find.byKey(const Key('admin-employer-admin-emp-6')),
    );
    await tester.tap(find.byKey(const Key('admin-employer-admin-emp-6')));
    await tester.pumpAndSettle();
    expect(find.text('관리자 열람 · 읽기 전용'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: '업체 읽기 전용');

    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('구인')),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '구인 탭');

    await tester.tap(
      find.descendant(of: find.byType(TabBar), matching: find.text('인맥')),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '인맥 탭');
  });
}
