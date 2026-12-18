import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:order_king/core/persistence/ok_local_store.dart';
import 'dart:convert';

import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/persistence/ok_local_codec.dart';
import 'package:order_king/core/theme/app_theme.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/common/applications/application/contract_change_provider.dart';
import 'package:order_king/features/employer/calendar/application/employer_site_contracts.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/application/input_check_table.dart';
import 'package:order_king/features/employer/calendar/presentation/site_dispatch_page.dart';
import 'package:order_king/features/employer/calendar/presentation/widgets/employer_input_check_table.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// **v1.8.0 검수 4건 + 목업 정합성** 회귀 테스트 (2026-12-18).
///
/// 1. 팀 계약 업체 화면 — 팀장과 **등급별 인원수**가 기술자 팀 화면과 같다
/// 2. 최종 컨펌(잠금) 단계 — 화면에 '최종 확정 · 수정 잠금'이 보인다
/// 3. 체킹 표 칸을 누르면 그 날짜·등급 품수 조정으로 이어진다 (안내 문구와 동작 일치)
/// 4. 개인 계약 줄에 **연락처(전화/복사)** 와 **일당**이 보인다
/// 5. 목업 정합성 — 계약 변경 기록도 기기에 남고, 초기화하면 함께 지워진다
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// 페이지(자체 Scaffold)는 그대로, 위젯 하나만 볼 때는 스크롤로 감쌉니다.
  Future<void> pumpWidget(
    WidgetTester tester,
    Widget child, {
    ProviderContainer? container,
    Size size = const Size(1100, 2600),
    bool page = false,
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
          home: page
              ? child
              : Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('1. 팀 계약 업체 화면 — 등급별 인원수가 기술자 팀 화면과 같다', () {
    test('팀 계약의 약속 인원과 실제 팀원 등급 구성이 같다', () {
      final calendar = initialTeamCalendar(DateTime.now());
      final team = calendar.contracts.firstWhere(
        (c) => c.id == 'team-contract-1',
      );
      final members = {for (final m in Mocks.teamMembers) m.id: m};
      final placements = teamMemberPlacementContracts(
        teamContract: team,
        calendar: calendar,
        members: Mocks.teamMembers,
      );
      final counts = <String, int>{};
      for (final row in placements) {
        counts[row.techTier] = (counts[row.techTier] ?? 0) + 1;
      }
      // 기공 2 · 준공 1 · 초공 1 = 4명 — 계약의 약속 인원과 정확히 같습니다.
      expect(counts['기공'], 2);
      expect(counts['준공'], 1);
      expect(counts['초공'], 1);
      expect(team.gradeHeadcounts, counts);
      expect(team.headcount, 4);
      // 팀원 이름은 배치 계약에 담지 않습니다 (스펙 3.3)
      for (final row in placements) {
        expect(row.workerName, isEmpty);
        expect(row.contractType, ContractType.teamMember);
      }
      expect(members.length, greaterThanOrEqualTo(4));
    });

    testWidgets('업체 인력배치에 팀장과 등급별 인원수만 보인다', (tester) async {
      await pumpWidget(
        tester,
        const SiteDispatchPage(siteId: 'site-t1'),
        page: true,
      );

      expect(
        find.byKey(const Key('employer-team-row-team-contract-1')),
        findsOneWidget,
      );
      expect(find.text('팀 계약 · 팀장 봉담 목수'), findsOneWidget);
      expect(
        find.byKey(const Key('employer-team-grade-team-contract-1-기공')),
        findsOneWidget,
      );
      expect(find.text('기공 2'), findsOneWidget);
      expect(find.text('준공 1'), findsOneWidget);
      expect(find.text('초공 1'), findsOneWidget);
      expect(find.text('팀원 4명'), findsOneWidget);
      // 팀원 이름·연락처는 어디에도 없습니다.
      expect(find.textContaining('김성호'), findsNothing);
      expect(find.textContaining('박정수'), findsNothing);
      expect(find.textContaining('이현우'), findsNothing);
      expect(find.textContaining('최민재'), findsNothing);
      expect(find.textContaining('010-'), findsNothing);
    });

    testWidgets('체킹 표의 계획·실제 인원이 팀 구성·그날 배치와 같다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await pumpWidget(
        tester,
        const EmployerInputCheckTable(siteId: 'site-t1', processId: 'proc-t1a'),
        container: container,
      );

      final today = DateTime.now();
      final d = DateTime(today.year, today.month, today.day);
      final table = buildInputCheckTable(
        process: container
            .read(employerSitesProvider)
            .siteById('site-t1')!
            .processes
            .first,
        contracts: container.read(employerSiteContractsProvider('site-t1')),
        poomValues: const {},
        today: d,
      );
      // 약속(계획) 인원은 팀 구성과 같다 — 기공 2 · 준공 1 · 초공 1.
      expect(table.today!.plannedHeadcount('기공'), 2);
      expect(table.today!.plannedHeadcount('준공'), 1);
      expect(table.today!.plannedHeadcount('초공'), 1);
      // 실제 인원은 그날 팀 달력 배치와 같다 — 목업은 토요일에 2명만 배치합니다.
      final calendar = container.read(teamCalendarProvider);
      final tierById = {
        for (final m in Mocks.teamMembers) m.id: m.techTier.trim(),
      };
      final expected = <String, int>{'기공': 0, '준공': 0, '초공': 0};
      for (final a in calendar.assignments) {
        if (a.jobId != 'team-contract-1') continue;
        if (a.date.year != d.year ||
            a.date.month != d.month ||
            a.date.day != d.day) {
          continue;
        }
        final g = tierById[a.memberId] ?? '';
        final grade = g.isEmpty ? '기공' : g;
        expected[grade] = (expected[grade] ?? 0) + 1;
      }
      expect(table.today!.headcount('기공'), expected['기공']);
      expect(table.today!.headcount('준공'), expected['준공']);
      expect(table.today!.headcount('초공'), expected['초공']);
      // 오늘 투입도 같은 숫자
      expect(find.byKey(const Key('input-check-today-기공')), findsOneWidget);
      expect(find.text('약속 2'), findsWidgets);
    });
  });

  group('2. 최종 컨펌(잠금) 단계 표시', () {
    test('입금 확인이 모두 끝난 계약은 잠긴다 (동탄 목업)', () {
      final today = DateTime.now();
      final locked = Mocks.contracts.where((c) => c.lockedAt(today)).toList();
      expect(locked, isNotEmpty);
      expect(locked.first.lockedAt(today), isTrue);
      // 잠긴 계약의 출역 줄도 잠금을 알고 있습니다 (기술자 내 스케줄 표시용).
      final shift = Mocks.workerShifts.firstWhere(
        (s) => s.contractId == locked.first.id,
      );
      expect(shift.locked, isTrue);
    });

    testWidgets('기술자 내 일감에도 최종 확정 · 수정 잠금 배지가 보인다', (tester) async {
      SharedPreferences.setMockInitialValues({
        'ok_start_passed': true,
        'ok_first_run_guide_seen': true,
      });
      await tester.binding.setSurfaceSize(const Size(420, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const ProviderScope(child: OrderKingApp()));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(ModeSwitcher),
          matching: find.text('워커'),
        ),
      );
      await tester.pumpAndSettle();
      // 개인 구인구직은 `개인` 탭 제목 줄 오른쪽 `구인구직` 버튼 → 별도 전체 화면이다 (2026-12-19 확정).
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('개인'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('personal-jobseeking-button')));
      await tester.pumpAndSettle();
      // 완료 단계(입금 확인이 끝나 잠긴 계약)로 이동
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('worker-stage-done')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('worker-stage-done')));
      await tester.pumpAndSettle();

      expect(find.text('최종 확정 · 수정 잠금'), findsWidgets);
    });

    testWidgets('업체 체결 리스트·체킹 표에 최종 확정 · 수정 잠금이 보인다', (tester) async {
      await pumpWidget(
        tester,
        const SiteDispatchPage(siteId: 'site-w1'),
        page: true,
      );

      expect(find.text('최종 확정 · 수정 잠금'), findsWidgets);
      expect(find.text('최종 확정됨 · 수정 잠금 — 품수·기간을 고칠 수 없습니다'), findsOneWidget);
      expect(find.byKey(const Key('input-check-locked')), findsOneWidget);
      expect(find.text('기록 단계 — 예정 → 당일 기록 → 최종 확정(잠금)'), findsOneWidget);
    });
  });

  group('3. 체킹 표 칸을 누르면 그 날짜 품수 조정으로 간다', () {
    testWidgets('준공 칸을 누르면 그 기술자의 그 날짜 품수 조정 시트가 열린다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await pumpWidget(
        tester,
        const EmployerInputCheckTable(siteId: 'site-1', processId: 'proc-1a'),
        container: container,
      );

      final now = DateTime.now();
      final day = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 1));
      final label = '${day.month}/${day.day}';

      await tester.tap(find.byKey(Key('input-check-cell-tap-$label-준공')));
      await tester.pumpAndSettle();

      expect(find.text('품수 조정 · 이현우'), findsWidgets);
      expect(find.text('$label 품수: 1.0품'), findsWidgets);
    });

    testWidgets('기공 칸에 두 명이면 사람을 먼저 고르게 한다', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await pumpWidget(
        tester,
        const EmployerInputCheckTable(siteId: 'site-1', processId: 'proc-1a'),
        container: container,
      );

      final now = DateTime.now();
      final day = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 1));
      final label = '${day.month}/${day.day}';

      await tester.tap(find.byKey(Key('input-check-cell-tap-$label-기공')));
      await tester.pumpAndSettle();

      expect(find.textContaining('누구 품수를 고칠까요?'), findsOneWidget);
      expect(
        find.byKey(const Key('input-check-pick-contract-place-1a')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('input-check-pick-contract-place-1b')),
        findsOneWidget,
      );
    });

    testWidgets('팀 계약 칸은 팀장 몫이라 안내만 한다', (tester) async {
      await pumpWidget(
        tester,
        const EmployerInputCheckTable(siteId: 'site-t1', processId: 'proc-t1a'),
      );

      final now = DateTime.now();
      final day = DateTime(now.year, now.month, now.day);
      final label = '${day.month}/${day.day}';
      await tester.tap(find.byKey(Key('input-check-cell-tap-$label-기공')));
      await tester.pumpAndSettle();

      expect(find.text('팀 계약 인원의 배치·품수는 팀장이 맡습니다.'), findsOneWidget);
    });
  });

  group('4. 개인 계약 줄에 연락처·일당', () {
    testWidgets('연락처·전화·복사·일당이 한 줄에 보인다', (tester) async {
      await pumpWidget(
        tester,
        const SiteDispatchPage(siteId: 'site-w2'),
        page: true,
      );

      expect(
        find.byKey(const Key('contract-phone-contract-w2')),
        findsOneWidget,
      );
      expect(find.text('010-1234-5678'), findsWidgets);
      expect(find.text('일당 260,000원'), findsWidgets);
      expect(
        find.byKey(const Key('contract-call-contract-w2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('contract-copy-contract-w2')),
        findsOneWidget,
      );
    });
  });

  group('5. 목업 정합성 — 변경 기록 저장·초기화', () {
    test('계약 변경 기록이 기기에 남고, 다시 열면 그대로 복원된다', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      // 기기 저장소 읽기(hydrate)가 끝난 뒤에 기록해야 저장됩니다.
      container.read(contractChangeProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final notifier = container.read(contractChangeProvider.notifier);
      notifier.logNotify(
        contractId: 'contract-w2',
        siteId: 'site-w2',
        scopeLabel: '한빛건설 · 계약 기간',
        kind: ContractChangeKind.periodShorten,
        before: '12/18',
        after: '12/16',
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final raw = await OkLocalStore.read(OkLocalStore.changesKey);
      expect(raw, isA<List<dynamic>>());
      expect((raw as List<dynamic>), hasLength(1));

      // 새로고침 흉내 — 새 상태가 저장된 기록을 되살립니다.
      final reopened = ProviderContainer();
      addTearDown(reopened.dispose);
      reopened.read(contractChangeProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(reopened.read(contractChangeProvider), hasLength(1));
      expect(
        reopened.read(contractChangeProvider).single.contractId,
        'contract-w2',
      );
    });

    test('기기에 남은 현장에 새 목업 현장이 빠져 있으면 함께 보인다', () async {
      // 예전에 저장한 현장 목록에 '봉담 다가구주택 목공'(site-t1)이 없는 상황.
      final saved = Mocks.sites
          .where((s) => s.id != 'site-t1')
          .map(OkLocalCodec.siteToJson)
          .toList();
      SharedPreferences.setMockInitialValues({
        OkLocalStore.sitesKey: jsonEncode(saved),
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(employerSitesProvider);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final sites = container.read(employerSitesProvider).sites;
      expect(sites.any((s) => s.id == 'site-t1'), isTrue);
      expect(
        sites.firstWhere((s) => s.id == 'site-t1').siteName,
        '봉담 다가구주택 목공',
      );
    });

    test('초기화 키 목록에 변경 기록이 들어 있다 (같이 지워짐)', () async {
      expect(OkLocalStore.allKeys, contains(OkLocalStore.changesKey));
      await OkLocalStore.write(OkLocalStore.changesKey, [
        {'id': 'x'},
      ]);
      await OkLocalStore.clearAll();
      expect(await OkLocalStore.read(OkLocalStore.changesKey), isNull);
    });
  });
}
