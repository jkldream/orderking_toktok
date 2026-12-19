import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/app.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/worker/dashboard/application/worker_schedule_notifier.dart';
import 'package:order_king/features/worker/jobs/presentation/job_seeking_history_page.dart';
import 'package:order_king/features/worker/jobs/presentation/widgets/worker_job_status_panel.dart';
import 'package:order_king/features/worker/profile/application/worker_profile_provider.dart';
import 'package:order_king/shared/widgets/app_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 워커 **개인 구인구직 4단계** — `개인` 탭 제목 줄 오른쪽 `구인구직` 버튼으로 여는 별도 페이지.
/// (2026-12-19 확정: 일감 게시판 버튼은 빼고 개인·팀 탭의 `구인구직` 버튼으로 통일)
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ok_start_passed': true,
      'ok_first_run_guide_seen': true,
    });
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester, {
    Size size = const Size(420, 1400),
    List<Override> overrides = const [],
  }) async {
    final container = ProviderContainer(overrides: overrides);
    addTearDown(container.dispose);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const OrderKingApp(),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Finder navLabel(String label) => find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );

  Future<void> goWorkerJobs(WidgetTester tester) async {
    await tester.tap(
      find.descendant(of: find.byType(ModeSwitcher), matching: find.text('워커')),
    );
    await tester.pumpAndSettle();
    await tester.tap(navLabel('일감'));
    await tester.pumpAndSettle();
  }

  /// `개인` 탭 제목 줄의 `구인구직` 버튼 → 개인 구인구직 전체 화면
  Future<void> openWorkerStatus(WidgetTester tester) async {
    await goWorkerJobs(tester);
    await tester.tap(navLabel('개인'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('personal-jobseeking-button')));
    await tester.pumpAndSettle();
  }

  testWidgets('일감 게시판에는 현황 박스·버튼이 없고, 개인 탭 구인구직 버튼으로 개인 범위 페이지를 연다', (
    tester,
  ) async {
    await pumpApp(tester);
    await goWorkerJobs(tester);

    // 일감 게시판에 현황 박스도, 현황 버튼도 없다 (2026-12-19 확정).
    expect(find.byType(WorkerJobStatusPanel), findsNothing);
    expect(find.byKey(const Key('job-board-my-status')), findsNothing);
    expect(find.text('내 일감 현황'), findsNothing);

    await tester.tap(navLabel('개인'));
    await tester.pumpAndSettle();
    final button = find.byKey(const Key('personal-jobseeking-button'));
    expect(button, findsOneWidget);
    expect(find.text('구인·구직 현황'), findsWidgets);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(JobSeekingHistoryPage), findsOneWidget);
    expect(find.byType(WorkerJobStatusPanel), findsOneWidget);
    expect(find.text('구인·구직 현황'), findsWidgets);
    for (final label in ['지원·제안', '체결확정', '입금대기', '완료']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }

    // 입금대기 — 영통 계약 한 건. 누르면 그 줄이 펼쳐지고 [입금 확인]이 보인다.
    await tester.tap(find.text('입금대기'));
    await tester.pumpAndSettle();
    expect(find.textContaining('영통종합인테리어'), findsOneWidget);
    expect(find.text('입금 확인'), findsWidgets);
    expect(find.text('010-4521-7788'), findsWidgets);
    expect(find.text('조건 보기'), findsWidgets);
  });

  testWidgets('내 일감에서 [입금 확인]을 누르면 완료로 옮겨지고 내 스케줄 달력도 바뀐다', (tester) async {
    final container = await pumpApp(tester);
    await openWorkerStatus(tester);

    // 처음: 입금 확인 완료 8일 · 체결 예정 4일
    expect(
      container.read(workerScheduleProvider).paidDayCount,
      8,
      reason: '목업 출역 12일 중 8일 확인',
    );

    await tester.ensureVisible(find.text('입금대기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('입금대기'));
    await tester.pumpAndSettle();
    // 영통 계약 줄의 [입금 확인]만 누릅니다 (같은 탭에 여러 건일 수 있음).
    final row = find.ancestor(
      of: find.textContaining('영통종합인테리어'),
      matching: find.byType(Column),
    );
    await tester.ensureVisible(find.text('입금 확인').first);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: row.first, matching: find.text('입금 확인')).first,
    );
    await tester.pumpAndSettle();

    // 누르면 바로 처리하지 않고 **현장·일수·금액 확인 시트**가 먼저 뜹니다 (검수 1).
    expect(find.textContaining('남은 금액'), findsWidgets);
    await tester.tap(find.text('입금 확인').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('입금 확인을 남겼습니다'), findsOneWidget);

    // 계약(w3, 12/15)이 확인되어 달력의 체크가 하루 늘어난다.
    expect(container.read(workerScheduleProvider).paidDayCount, 9);

    // 뒤로 → 개인 스케줄 탭에도 같은 계약이 체크로 보인다.
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    await tester.tap(navLabel('개인'));
    await tester.pumpAndSettle();
    expect(find.text('입금 확인 9일 2,340,000원'), findsOneWidget);
  });

  testWidgets('공고가 숨겨져도 내 일감 줄과 조건 스냅샷은 남는다', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    // 지원 → 스냅샷이 담긴다. 그 뒤 운영자가 공고를 내린다.
    final job = container
        .read(jobBoardJobsProvider)
        .firstWhere((j) => j.id == 'job-5');
    container
        .read(applicationsProvider.notifier)
        .apply(job, phone: '010-9999-8888');
    container
        .read(jobBoardJobsProvider.notifier)
        .update(job.copyWith(isHidden: true));

    await tester.binding.setSurfaceSize(const Size(420, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(body: WorkerJobStatusPanel(fullPage: true)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 공고 목록에서는 사라져도 내 일감에는 그대로 — '운영자 숨김' 배지.
    expect(find.text('송도 카페 샷시'), findsOneWidget);
    expect(find.text('운영자 숨김'), findsOneWidget);

    final applicationId = container
        .read(applicationsProvider)
        .firstWhere((a) => a.jobId == 'job-5')
        .id;
    await tester.tap(
      find.byKey(ValueKey<String>('worker-job-snapshot-$applicationId')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('지원·체결한 그때의 조건입니다'), findsOneWidget);
    expect(find.text('공종'), findsOneWidget);
    expect(find.text('샷시'), findsOneWidget);
    expect(
      find.textContaining('010-9999-8888'),
      findsNothing,
      reason: '연락처는 찍히지 않는다',
    );
  });

  testWidgets('전화번호가 없으면 지원 전 확인 시트에서 받고 지원한다', (tester) async {
    final container = await pumpApp(
      tester,
      overrides: [
        workerProfileProvider.overrideWith((ref) => _NoPhoneProfile()),
      ],
    );
    await goWorkerJobs(tester);

    final card = find.text('송도 카페 샷시');
    await tester.scrollUntilVisible(
      card,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('지원하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('지원하기'));
    await tester.pumpAndSettle();

    // 시트 — 전화번호·공종·등급 세 가지만 (스펙 0.3)
    expect(find.text('지원 전 확인'), findsOneWidget);
    expect(find.textContaining('전화번호·공종·등급만 있으면 됩니다'), findsOneWidget);

    // 시트의 전화번호 칸 (공고 카드의 현장 한마디 입력칸이 먼저 있으므로 last)
    await tester.enterText(find.byType(TextField).last, '010-7777-6666');
    await tester.pumpAndSettle();
    await tester.tap(find.text('지원하기').last);
    await tester.pumpAndSettle();

    // 정보를 채운 뒤에도 **지원 전 확인 시트**를 한 번 거칩니다 (검수 1).
    expect(find.byKey(const Key('worker-apply-confirm-title')), findsOneWidget);
    expect(find.textContaining('송도 카페 샷시'), findsWidgets);
    await tester.tap(find.byKey(const Key('worker-apply-confirm-submit')));
    await tester.pumpAndSettle();

    expect(find.text('지원했습니다 · 구인·구직 현황에 바로 올라갑니다'), findsOneWidget);
    final application = container
        .read(applicationsProvider)
        .firstWhere((a) => a.jobId == 'job-5');
    expect(application.phone, '010-7777-6666');
    expect(application.snapshot!.siteName, '송도 카페 샷시');
  });

  testWidgets('갤럭시 폭(360)에서 4단계 탭과 펼친 줄이 넘치지 않는다', (tester) async {
    await pumpApp(tester, size: const Size(360, 740));
    await goWorkerJobs(tester);
    expect(tester.takeException(), isNull, reason: '일감 게시판(현황 버튼 없음)');
    await tester.tap(navLabel('개인'));
    await tester.pumpAndSettle();
    // 360dp에서도 개인 제목 줄의 `구인구직` 버튼이 넘치지 않는다.
    final personal = find.byKey(const Key('personal-jobseeking-button'));
    expect(personal, findsOneWidget);
    expect(tester.getRect(personal).right, lessThanOrEqualTo(360));
    await tester.tap(personal);
    await tester.pumpAndSettle();

    await tester.tap(find.text('입금대기'));
    await tester.pumpAndSettle();
    expect(find.text('입금 확인'), findsWidgets);
    expect(tester.takeException(), isNull, reason: '입금대기 펼침');
  });
}

/// 전화번호가 비어 있는 프로필 — 지원 시트가 뜨는지 확인하려고.
class _NoPhoneProfile extends WorkerProfileNotifier {
  _NoPhoneProfile() {
    state = const WorkerProfile(name: '봉담 목수', trade: '목공');
  }
}
