import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/features/worker/contacts/application/worker_directory_provider.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 기술자 인맥 (스펙 3.3·1.8) — 함께 일한 기술자·팀원만 저장, 업체 저장 금지,
/// 분류(A/B/C)·메모·이력(worker_directory_events)·숨김·바로 연락·팀 초대.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  group('기술자 인맥 장부', () {
    test('함께 일한 기술자·팀원 6명으로 시작하고, 등급·메모·이력이 남는다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final state = container.read(workerDirectoryProvider);
      expect(state.contacts.length, 6);
      expect(state.contacts.any((c) => c.nickname == '김성호'), isTrue);

      final notifier = container.read(workerDirectoryProvider.notifier);
      expect(notifier.setGrade('w-11', DirectoryGrade.reserve), isTrue);
      var events = container.read(workerDirectoryProvider).eventsFor('w-11');
      expect(events.first.type, DirectoryEventType.gradeChanged);
      expect(events.first.summary, contains('등급 변경'));

      // 같은 등급으로 다시 바꾸면 아무 일도 없음
      expect(notifier.setGrade('w-11', DirectoryGrade.reserve), isFalse);

      expect(notifier.setMemo('w-11', '중문 달기 좋아함'), isTrue);
      events = container.read(workerDirectoryProvider).eventsFor('w-11');
      expect(events.first.type, DirectoryEventType.memoChanged);
      expect(events.first.summary, contains('중문 달기 좋아함'));
      // 본인만 보는 메모라 PhoneGuard 마스킹을 하지 않는다 (스펙 1.8)
      expect(notifier.setMemo('w-11', '010-1111-2222 로 연락'), isTrue);
      expect(
        container.read(workerDirectoryProvider).byId('w-11')!.memo,
        '010-1111-2222 로 연락',
      );
    });

    test('숨기기는 기록을 지우지 않고, 되돌릴 수 있다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(workerDirectoryProvider.notifier);
      expect(container.read(workerDirectoryProvider).visibleContacts.length, 6);

      expect(notifier.toggleHidden('w-11'), isTrue);
      expect(container.read(workerDirectoryProvider).visibleContacts.length, 5);
      expect(container.read(workerDirectoryProvider).hiddenContacts.single.workerId, 'w-11');
      expect(
        container.read(workerDirectoryProvider).eventsFor('w-11').first.type,
        DirectoryEventType.hidden,
      );
      expect(container.read(workerDirectoryProvider).contacts.length, 6);

      expect(notifier.toggleHidden('w-11'), isTrue);
      expect(container.read(workerDirectoryProvider).visibleContacts.length, 6);
      expect(
        container.read(workerDirectoryProvider).eventsFor('w-11').first.type,
        DirectoryEventType.shown,
      );
    });

    test('함께 일한 기록이 있는 후보만 등록되고, 등록 이력이 남는다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(workerDirectoryProvider.notifier);
      final candidates = workerWorkedCandidates(
        contacts: container.read(workerDirectoryProvider).contacts,
      );
      expect(candidates.map((c) => c.nickname), contains('정민규'));
      expect(candidates.any((c) => c.nickname == '김성호'), isFalse);

      final first = candidates.first;
      expect(notifier.addWorkedContact(first), isTrue);
      expect(notifier.addWorkedContact(first), isFalse); // 중복 등록 불가
      expect(container.read(workerDirectoryProvider).contacts.length, 7);
      expect(
        container.read(workerDirectoryProvider).eventsFor(first.workerId).first.type,
        DirectoryEventType.registered,
      );
      // 방금 등록한 사람은 후보에서 빠진다
      expect(
        workerWorkedCandidates(
          contacts: container.read(workerDirectoryProvider).contacts,
        ).any((c) => c.nickname == first.nickname),
        isFalse,
      );
    });
  });

  group('기술자 인맥 화면', () {
    Future<void> pumpWorkerContacts(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 1500));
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
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('인맥'),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('목록·필터·안내 문구 — 업체 저장 금지 문구가 보인다', (tester) async {
      await pumpWorkerContacts(tester);

      expect(find.text('6명 저장'), findsOneWidget);
      expect(find.textContaining('내가 부르거나 함께 일한 워커·팀원만 저장합니다.'), findsOneWidget);
      expect(find.textContaining('업체는 인맥에 저장하지 않습니다'), findsOneWidget);
      expect(find.text('공종 목공 · 기공 · 함께 일한 9건'), findsOneWidget);
      expect(find.text('숨긴 0'), findsOneWidget);
      expect(find.byKey(const Key('worker-contact-add')), findsOneWidget);
    });

    testWidgets('상세 시트에서 분류·메모·이력을 바꾸고 숨겼다 되돌린다', (tester) async {
      await pumpWorkerContacts(tester);

      await tester.tap(find.byKey(const Key('worker-contact-detail-w-12')));
      await tester.pumpAndSettle();
      expect(find.text('활동 이력'), findsOneWidget);
      expect(find.text('아직 기록이 없습니다.'), findsOneWidget);

      // 분류 변경 → 이력에 남는다
      await tester.tap(find.byKey(const Key('worker-grade-option-B')));
      await tester.pumpAndSettle();
      expect(find.textContaining('등급 변경'), findsOneWidget);

      // 메모 저장 → 이력에 남는다
      await tester.enterText(
        find.byKey(const Key('worker-contact-memo-field')),
        '중문 마감 좋음',
      );
      await tester.ensureVisible(find.byKey(const Key('worker-contact-memo-save')));
      await tester.tap(find.byKey(const Key('worker-contact-memo-save')));
      await tester.pumpAndSettle();
      expect(find.text('메모를 저장했습니다.'), findsOneWidget);
      expect(find.textContaining('메모 수정 · 중문 마감 좋음'), findsOneWidget);

      // 숨기기 → 목록에서 빠지고 숨긴 칩에 들어간다
      await tester.ensureVisible(find.byKey(const Key('worker-contact-hide-toggle')));
      await tester.tap(find.byKey(const Key('worker-contact-hide-toggle')));
      await tester.pumpAndSettle();
      expect(find.text('5명 저장'), findsOneWidget);
      expect(find.text('숨긴 1'), findsOneWidget);

      await tester.tap(find.byKey(const Key('worker-contact-filter-hidden')));
      await tester.pumpAndSettle();
      expect(find.textContaining('박정수'), findsWidgets);
      expect(find.textContaining('숨김 해제 · 메모'), findsOneWidget);
      expect(find.textContaining('박정수 님을 숨겼습니다'), findsOneWidget);
    });

    testWidgets('함께 일한 사람 추가 시트에서 후보를 인맥에 등록한다', (tester) async {
      await pumpWorkerContacts(tester);

      await tester.ensureVisible(find.byKey(const Key('worker-contact-add')));
      await tester.tap(find.byKey(const Key('worker-contact-add')));
      await tester.pumpAndSettle();
      expect(find.text('함께 일한 워커 추가'), findsOneWidget);
      expect(find.textContaining('함께 일한 기록이 있는 워커만'), findsOneWidget);
      expect(find.text('정민규'), findsOneWidget);

      await tester.tap(find.byKey(const Key('worker-contact-add-w-cand-cand-1')));
      await tester.pumpAndSettle();
      expect(find.textContaining('정민규 님을 인맥에 등록했습니다'), findsOneWidget);
      expect(find.text('7명 저장'), findsOneWidget);
    });
  });
}
