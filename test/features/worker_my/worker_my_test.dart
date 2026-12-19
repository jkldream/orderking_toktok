import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/features/my/application/tax_export.dart';
import 'package:order_king/features/worker/profile/application/worker_profile_provider.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 기술자 My (스펙 3.5) — 프로필(전화번호 필수·등급·닉네임 30일 1회),
/// 안심 서류(이미지 미저장·이수/자격 체크·텍스트), 이력 타임스탬프 공개/비공개,
/// 닉네임 덩어리·가용 달력, 세무 내보내기(외부 일감 포함·자기 신고 개방).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<ProviderContainer> pumpWorkerMy(
    WidgetTester tester, {
    List<Override> overrides = const [],
  }) async {
    final container = ProviderContainer(overrides: overrides);
    addTearDown(container.dispose);
    container.read(modeProvider.notifier).setMode(AppMode.worker);
    await tester.binding.setSurfaceSize(const Size(900, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const OrderKingApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('My'),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  group('기술자 프로필·안심 서류 모델', () {
    test('프로필에 등급·안심 서류·이력 공개가 저장되고 JSON을 오간다', () async {
      const p = WorkerProfile(
        name: '김성호',
        trade: '목공',
        skillTier: '준공',
        careerYears: 12,
        sido: '경기',
        sigungu: '화성 봉담',
        phone: '010-1234-5678',
        intro: '중문 주력',
        safetyTrainingDone: true,
        certifications: '목공 기능사',
        historyPublic: false,
      );
      final back = WorkerProfile.fromJson(p.toJson());
      expect(back.skillTier, '준공');
      expect(back.safetyTrainingDone, isTrue);
      expect(back.certifications, '목공 기능사');
      expect(back.historyPublic, isFalse);
      // 옛 저장값(필드 없음)은 기본값으로 — 등급 기공, 이력 공개, 안심 서류 미이수
      final old = WorkerProfile.fromJson(const {'name': '옛날', 'phone': '010'});
      expect(old.skillTier, '기공');
      expect(old.historyPublic, isTrue);
      expect(old.safetyTrainingDone, isFalse);
    });

    test('안심 서류 저장·이력 타임스탬프 공개 전환이 저장소에 남는다', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(workerProfileProvider.notifier);
      await notifier.saveSafetyDocs(trainingDone: true, certifications: '지게차 운전면허');
      expect(container.read(workerProfileProvider).safetyTrainingDone, isTrue);
      expect(container.read(workerProfileProvider).certifications, '지게차 운전면허');

      await notifier.setHistoryPublic(false);
      expect(container.read(workerProfileProvider).historyPublic, isFalse);

      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(okWorkerProfileKey) ?? '';
      expect(raw, contains('safety_training_done'));
      expect(raw, contains('지게차 운전면허'));
      expect(raw, contains('"history_public":false'));
    });
  });

  group('기술자 세무 내보내기 — 외부 일감 산입', () {
    test('외부 일감은 기술자 장부에만 산입되고 자기 신고로 표시된다', () {
      final ext = [
        ExternalJobMock(
          id: 'e1',
          siteName: '수원 영통 빌라 목공 (외부)',
          trade: '목공',
          date: DateTime(2026, 12, 10),
          poom: 1.0,
          dailyWage: 250000,
        ),
      ];
      final workerRows = buildTaxLedger(
        contracts: const [],
        sites: const [],
        workerSide: true,
        today: DateTime(2026, 12, 17),
        externalJobs: ext,
      );
      expect(workerRows, hasLength(1));
      expect(workerRows.first.siteName, '수원 영통 빌라 목공 (외부)');
      expect(workerRows.first.amountWon, 250000);
      expect(workerRows.first.status, LedgerStatus.selfReported.label);

      final csv = buildTaxLedgerCsv(workerRows);
      expect(csv, contains('수원 영통 빌라 목공 (외부)'));
      expect(csv, contains('외부 일감 · 자기 신고'));

      final employerRows = buildTaxLedger(
        contracts: const [],
        sites: const [],
        workerSide: false,
        today: DateTime(2026, 12, 17),
        externalJobs: ext,
      );
      expect(employerRows, isEmpty);
    });
  });

  group('기술자 My 화면', () {
    testWidgets('이력 타임스탬프 공개를 끄면 닉네임 덩어리 상세에서 사라진다', (tester) async {
      final container = await pumpWorkerMy(tester);
      expect(container.read(workerProfileProvider).historyPublic, isTrue);

      // 공개 상태 — 닉네임 덩어리 상세에 이력 타임스탬프가 보인다.
      await tapAt(tester, find.byKey(const ValueKey<String>('nickname-bundle-worker-me')));
      expect(find.text('이력 타임스탬프'), findsOneWidget);
      expect(find.textContaining('체결 · 봉담 단독주택 목공'), findsOneWidget);
      // 상세 시트 닫기 (아래로 끌기)
      await tester.drag(find.text('이력 타임스탬프'), const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(find.text('이력 타임스탬프'), findsNothing);

      // 공개 → 비공개
      await tapAt(tester, find.byKey(const Key('my-history-public-switch')));
      expect(container.read(workerProfileProvider).historyPublic, isFalse);
      expect(find.textContaining('이력 타임스탬프를 비공개로'), findsOneWidget);

      await tapAt(tester, find.byKey(const ValueKey<String>('nickname-bundle-worker-me')));
      expect(find.text('이력 타임스탬프'), findsNothing);
      expect(find.textContaining('체결 · 봉담 단독주택 목공'), findsNothing);
      // 가용 달력은 그대로 — 일정 있는 날/빈 날만 보여 준다.
      // 달력 제목에 **연월**이 함께 찍힙니다 (구름이 추가 검수 11).
      expect(find.textContaining('년 '), findsWidgets);
      expect(find.textContaining('월 일정'), findsOneWidget);
    });

    testWidgets('안심 서류를 저장하면 프로필 요약에 이수·자격이 보인다', (tester) async {
      final container = await pumpWorkerMy(tester);

      await tapAt(tester, find.byKey(const Key('my-safety-docs')));
      expect(find.textContaining('안심 서류 이미지는 서버에 저장하지 않습니다'), findsOneWidget);

      await tapAt(tester, find.byKey(const Key('safety-training-check')));
      await tester.enterText(find.byKey(const Key('safety-cert-field')), '목공 기능사');
      await tapAt(tester, find.byKey(const Key('safety-save')));

      expect(container.read(workerProfileProvider).safetyTrainingDone, isTrue);
      expect(container.read(workerProfileProvider).certifications, '목공 기능사');
      expect(find.text('안심 서류 정보를 저장했습니다.'), findsOneWidget);

      await tester.tap(find.byTooltip('뒤로'));
      await tester.pumpAndSettle();

      await tapAt(tester, find.byKey(const Key('my-profile-card')));
      expect(find.text('기초안전교육 이수 · 보유 자격 목공 기능사'), findsOneWidget);
      expect(find.byKey(const Key('worker-profile-tier')), findsOneWidget);
      expect(find.byKey(const Key('worker-profile-safety-edit')), findsOneWidget);
    });

    testWidgets('프로필은 전화번호가 필수다 — 비우고 저장하면 안 된다', (tester) async {
      final container = await pumpWorkerMy(tester);
      await tapAt(tester, find.byKey(const Key('my-profile-card')));

      await tester.enterText(find.byKey(const Key('worker-profile-phone')), '');
      await tester.pumpAndSettle();
      await tapAt(tester, find.widgetWithText(ElevatedButton, '저장'));
      expect(find.text('이름과 전화번호를 입력해 주세요.'), findsOneWidget);
      expect(container.read(workerProfileProvider).phone, isNotEmpty);
    });

    testWidgets('세무 내보내기 화면이 외부 일감 포함을 안내하고 CSV에 담는다', (tester) async {
      await pumpWorkerMy(tester);
      await tapAt(tester, find.byKey(const Key('my-tax-export')));

      expect(find.text('내 스케줄의 출역·외부 일감·정산 장부를 세무 자료로 내보냅니다.'), findsOneWidget);
      await tapAt(tester, find.byKey(const Key('tax-export-agree')));
      await tapAt(tester, find.byKey(const Key('tax-export-toggle-csv')));
      // 미리보기는 한 줄씩 SelectableText로 그려집니다 (2026-12-19 CSV 깨짐 수정).
      final preview = tester
          .widgetList<SelectableText>(
            find.descendant(
              of: find.byKey(const Key('tax-export-csv-preview')),
              matching: find.byType(SelectableText),
            ),
          )
          .map((w) => w.data ?? '')
          .join('\n');
      expect(preview, contains('수원 영통 빌라 목공 (외부)'));
      expect(preview, contains('외부 일감 · 자기 신고'));
    });
  });

  group('기술자 화면 문구 점검', () {
    test('기술자 화면 소스에 개발·데모 문구와 공정 명칭이 없다', () {
      const files = [
        'lib/features/worker/contacts/presentation/worker_contacts_page.dart',
        'lib/features/worker/team/presentation/team_management_page.dart',
        'lib/features/worker/team/presentation/widgets/team_month_calendar_section.dart',
        'lib/features/worker/team/presentation/widgets/team_dashboard_section.dart',
        'lib/features/worker/team/presentation/widgets/team_jobs_section.dart',
        'lib/features/worker/team/presentation/widgets/team_leave_section.dart',
        'lib/features/worker/profile/presentation/worker_profile_page.dart',
        'lib/features/my/presentation/safety_docs_page.dart',
        'lib/features/my/presentation/my_page.dart',
        'lib/features/my/presentation/tax_export_page.dart',
      ];
      final banned = RegExp(
        r'데모|목업|DB 연결|Supabase|준비 중|테스트|(?<![A-Za-z0-9])v1(?![A-Za-z0-9])',
      );
      final processWord = RegExp(r'공정');
      final hits = <String>[];
      for (final path in files) {
        final lines = File(path).readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          var code = lines[i];
          final comment = code.indexOf('//');
          if (comment >= 0) code = code.substring(0, comment);
          if (banned.hasMatch(code)) {
            hits.add('$path:${i + 1}: ${lines[i]}');
          }
          if (processWord.hasMatch(code)) {
            hits.add('$path:${i + 1} 공정 명칭: ${lines[i]}');
          }
        }
      }
      expect(hits, isEmpty, reason: hits.join('\n'));
    });
  });
}
