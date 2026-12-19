import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/worker/dashboard/application/worker_schedule_notifier.dart';
import 'package:order_king/features/worker/jobs/application/worker_job_status.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 기술자 **내 일감 현황** 4단계 (스펙 3.1) — 단계 판정·스냅샷 보존·입금 확인.
void main() {
  final today = DateTime(2026, 12, 17);

  DateTime d(int month, int day) => DateTime(2026, month, day);

  ContractMock contract({
    required String id,
    required DateTime start,
    required DateTime end,
    Map<DateTime, DateTime> paid = const {},
    Map<DateTime, double> workDays = const {},
    String payMethod = '당일',
    String employer = '한빛건설',
    String phone = '010-8877-1200',
  }) {
    return ContractMock(
      id: id,
      jobId: '',
      siteId: 'site-x',
      workerName: Mocks.myProfile.nickname,
      workerPhone: Mocks.myProfile.phone,
      trade: '목공',
      startDate: start,
      endDate: end,
      dailyWage: 260000,
      employerName: employer,
      employerPhone: phone,
      payMethod: payMethod,
      paidConfirmedAt: paid,
      workDays: workDays,
    );
  }

  WorkerJobBoard build({
    List<JobApplication> applications = const [],
    List<ContractMock> contracts = const [],
    List<JobPostingMock> jobs = const [],
  }) => buildWorkerJobBoard(
    applications: applications,
    contracts: contracts,
    jobs: jobs,
    today: today,
  );

  group('지급 기한표 (스펙 1.1.1)', () {
    test('당일·익일·마감 후·주급·월말 기한을 종료일에서 계산한다', () {
      final end = d(12, 16); // 수요일
      expect(payDueDateFor(payMethod: '당일', workEnd: end), d(12, 16));
      expect(payDueDateFor(payMethod: '익일', workEnd: end), d(12, 17));
      expect(payDueDateFor(payMethod: '마감 후', workEnd: end), d(12, 19));
      expect(
        payDueDateFor(payMethod: '마감 후', workEnd: end, taskEnd: d(12, 20)),
        d(12, 23),
      );
      // 그 주가 끝난 다음 월요일 (12/16은 수요일 → 12/21 월요일)
      expect(payDueDateFor(payMethod: '주급', workEnd: end), d(12, 21));
      expect(payDueDateFor(payMethod: '월말', workEnd: end), d(12, 31));
      // 모르는 값은 작업 종료일로 둡니다.
      expect(payDueDateFor(payMethod: '', workEnd: end), d(12, 16));
    });
  });

  group('단계 판정 — 체결확정 / 입금대기 / 완료', () {
    test('작업 종료일 전은 체결확정, 지나면 입금대기, 다 확인하면 완료', () {
      final scheduled = contract(
        id: 'c-scheduled',
        start: d(12, 15),
        end: d(12, 18),
        paid: {d(12, 15): d(12, 15).add(const Duration(hours: 19))},
      );
      final due = contract(id: 'c-due', start: d(12, 10), end: d(12, 14));
      final done = contract(
        id: 'c-done',
        start: d(12, 10),
        end: d(12, 11),
        paid: {
          d(12, 10): d(12, 10).add(const Duration(hours: 19)),
          d(12, 11): d(12, 11).add(const Duration(hours: 19)),
        },
      );

      expect(scheduled.settlementOn(today), ContractSettlement.scheduled);
      expect(due.settlementOn(today), ContractSettlement.paymentDue);
      expect(done.settlementOn(today), ContractSettlement.done);

      final board = build(contracts: [scheduled, due, done]);
      expect(board.countOf(WorkerJobStage.hired), 1);
      expect(board.countOf(WorkerJobStage.paymentDue), 1);
      expect(board.countOf(WorkerJobStage.done), 1);
      expect(board.countOf(WorkerJobStage.applied), 0);

      // 스펙 1.4(2026-12-18): 기한이 지났어도 이의 제기 전에는 '미지불'이 아닙니다.
      // 업체 알림 + 3일 유예가 지나야 미지불로 표시됩니다.
      final dueRow = board.of(WorkerJobStage.paymentDue).first;
      // 지급 기한(12/14 당일)이 12/17 기준 3일 지났습니다 — 경과일은 유예와 무관하게 셈합니다.
      expect(dueRow.overdueDays, 3);
      expect(dueRow.payDueNote, '지급 기한이 3일 지났습니다');
      expect(dueRow.claimState, UnpaidClaimState.none);
      expect(dueRow.statusLabel, '입금대기');
      expect(dueRow.canConfirmPayment, isTrue);

      // 아직 종료 전이면 입금 확인을 누를 수 없습니다.
      expect(board.of(WorkerJobStage.hired).first.canConfirmPayment, isFalse);
    });

    test('0품(우천) 날은 정산 대상에서 빠져 입금 확인 없이도 완료가 된다', () {
      final c = contract(
        id: 'c-rain',
        start: d(12, 10),
        end: d(12, 12),
        workDays: {
          d(12, 10): 1.0,
          d(12, 11): 0.0, // 우천 0품
          d(12, 12): 1.0,
        },
        paid: {
          d(12, 10): d(12, 10).add(const Duration(hours: 19)),
          d(12, 12): d(12, 12).add(const Duration(hours: 19)),
        },
      );

      expect(c.payableDays.length, 2, reason: '0품은 정산 대상 아님');
      expect(c.settlementOn(today), ContractSettlement.done);
      expect(c.totalPoom, 2.0);
      expect(c.totalAmount, 520000);
    });

    test('지원·제안 단계는 지원 상태를 그대로 보여 준다 (제안 받음이 위로)', () {
      final job = Mocks.jobPostings.firstWhere((j) => j.id == 'job-3');
      final applied = JobApplication(
        id: 'a-applied',
        jobId: job.id,
        workerName: Mocks.myProfile.nickname,
        trade: '도배',
        techTier: '준공',
        phone: '010-0000-0000',
        appliedAt: today.subtract(const Duration(hours: 2)),
        status: ApplicationStatus.applied,
      );
      final offered = JobApplication(
        id: 'a-offered',
        jobId: job.id,
        workerName: Mocks.myProfile.nickname,
        trade: '도배',
        techTier: '초공',
        phone: '010-1111-2222',
        appliedAt: today.subtract(const Duration(days: 2)),
        status: ApplicationStatus.offered,
        offerSentAt: today.subtract(const Duration(days: 1)),
        snapshot: JobConditionSnapshot.fromJob(
          job,
          payMethod: '당일',
          takenAt: today,
        ),
      );

      final board = build(applications: [applied, offered], jobs: [job]);
      final rows = board.of(WorkerJobStage.applied);
      expect(rows.length, 2);
      expect(rows.first.id, 'a-offered', reason: '받은 제안이 먼저');
      expect(rows.first.canAcceptOffer, isTrue);
      expect(rows.first.canDeclineOffer, isTrue);
      expect(rows.last.canCancelApplication, isTrue);
      // 지원 단계에는 아직 업체 연락처가 없습니다 (체결 후 공개, 스펙 1.5).
      expect(rows.last.canCall, isFalse);
    });
  });

  group('공고 조건 스냅샷 — 마감·종료 뒤에도 남는다 (스펙 3.1)', () {
    test('공고가 사라져도 지원 당시 조건으로 줄을 만든다', () {
      final job = Mocks.jobPostings.firstWhere((j) => j.id == 'job-5');
      final application = JobApplication(
        id: 'a-snap',
        jobId: job.id,
        workerName: Mocks.myProfile.nickname,
        trade: job.tradeName,
        techTier: '준공',
        phone: '',
        appliedAt: today,
        status: ApplicationStatus.applied,
        snapshot: JobConditionSnapshot.fromJob(
          job,
          payMethod: '익일',
          takenAt: today,
        ),
      );

      // 공고 목록이 비어 있어도(마감·삭제) 줄은 남습니다.
      final board = build(applications: [application], jobs: const []);
      final row = board.rows.single;
      expect(row.siteName, job.siteName);
      expect(row.snapshot!.trade, job.tradeName);
      expect(row.snapshot!.payMethod, '익일');
      expect(row.jobClosed, isTrue);
      expect(row.jobStatusLabel, '공고 종료');
    });

    test('공고가 마감(filled)되어도 스냅샷 조건은 그대로다', () {
      final job = Mocks.jobPostings.firstWhere((j) => j.id == 'job-5');
      final closed = job.copyWith(status: JobPostStatus.filled);
      final application = JobApplication(
        id: 'a-closed',
        jobId: job.id,
        workerName: Mocks.myProfile.nickname,
        trade: job.tradeName,
        techTier: '준공',
        phone: '',
        appliedAt: today,
        status: ApplicationStatus.expired,
        expireReason: ApplicationExpireReason.headcountFilled,
        snapshot: JobConditionSnapshot.fromJob(
          job,
          payMethod: '당일',
          takenAt: today,
        ),
      );

      final row = build(applications: [application], jobs: [closed]).rows.single;
      expect(row.stage, WorkerJobStage.applied);
      expect(row.jobClosed, isTrue);
      expect(row.jobStatusLabel, JobPostStatus.filled.label);
      expect(row.snapshot!.siteName, job.siteName);
      expect(row.statusLabel, '만료');
    });
  });

  group('입금 확인 — 양방향 동기화', () {
    test('내 일감의 [입금 확인]이 계약·내 스케줄 달력을 함께 바꾼다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final start = DateTime.now().subtract(const Duration(days: 4));
      final end = DateTime.now().subtract(const Duration(days: 1));
      container
          .read(contractsProvider.notifier)
          .add(
            contract(
              id: 'c-sync',
              start: DateTime(start.year, start.month, start.day),
              end: DateTime(end.year, end.month, end.day),
              payMethod: '당일',
            ),
          );

      // 내 스케줄 달력도 같은 계약을 봅니다.
      final before = container.read(workerScheduleProvider);
      final shift = before.shifts.firstWhere((s) => s.contractId == 'c-sync');
      expect(shift.paid, isFalse);

      final boardBefore = buildWorkerJobBoard(
        applications: container.read(applicationsProvider),
        contracts: container.read(contractsProvider),
        jobs: container.read(jobBoardJobsProvider),
        today: DateTime.now(),
      );
      expect(
        boardBefore.rows.singleWhere((r) => r.contractId == 'c-sync').stage,
        WorkerJobStage.paymentDue,
      );

      final ok = container
          .read(contractsProvider.notifier)
          .confirmPaymentAll('c-sync');
      expect(ok, isTrue);

      final after = container.read(workerScheduleProvider);
      expect(
        after.shifts.where((s) => s.contractId == 'c-sync' && s.paid).length,
        4,
        reason: '나흘 모두 입금 확인',
      );

      final boardAfter = buildWorkerJobBoard(
        applications: container.read(applicationsProvider),
        contracts: container.read(contractsProvider),
        jobs: container.read(jobBoardJobsProvider),
        today: DateTime.now(),
      );
      expect(
        boardAfter.rows.singleWhere((r) => r.contractId == 'c-sync').stage,
        WorkerJobStage.done,
        reason: '입금 확인을 마치면 완료로 옮겨집니다',
      );
    });

    test('작업 종료일 전에는 [입금 확인]을 받지 않는다 (스펙 1.4)', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final start = DateTime.now().add(const Duration(days: 1));
      final end = DateTime.now().add(const Duration(days: 3));
      container
          .read(contractsProvider.notifier)
          .add(
            contract(
              id: 'c-future',
              start: DateTime(start.year, start.month, start.day),
              end: DateTime(end.year, end.month, end.day),
            ),
          );

      expect(
        container
            .read(contractsProvider.notifier)
            .confirmPaymentAll('c-future'),
        isFalse,
      );
    });
  });

  group('지원 시 조건 스냅샷 저장', () {
    test('지원하면 그 순간 조건이 지원 건에 담긴다', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final job = container
          .read(jobBoardJobsProvider)
          .firstWhere((j) => j.id == 'job-5');
      final outcome = container
          .read(applicationsProvider.notifier)
          .apply(job, phone: '010-9999-8888', techTier: '준공');
      expect(outcome, ApplyOutcome.applied);

      final application = container
          .read(applicationsProvider)
          .firstWhere((a) => a.jobId == job.id);
      expect(application.phone, '010-9999-8888');
      expect(application.techTier, '준공');
      final snapshot = application.snapshot;
      expect(snapshot, isNotNull);
      expect(snapshot!.siteName, job.siteName);
      expect(snapshot.trade, job.tradeName);
      expect(snapshot.workStartDate, job.workStartDate);
      // 공고에 적힌 지급 방식이 그대로 스냅샷에 담긴다 (시드 공고 job-5는 마감 후 — 2026-12-19).
      expect(snapshot.payMethod, job.paymentMethods.first);
    });
  });
}
