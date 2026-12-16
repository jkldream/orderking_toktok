import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/employer/job_manage/application/network_offer_queue.dart';
import 'package:order_king/shared/models/ui_models.dart';

void main() {
  test('인맥 제안은 A/B 등급 코드와 순번을 달고 최상단 구역으로 간다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(applicationsProvider.notifier);
    final job = container
        .read(jobBoardJobsProvider)
        .firstWhere((j) => j.id == 'job-5');

    final created = notifier.offerToNetwork(
      job: job,
      workerName: '성실한목수',
      trade: job.tradeName,
      techTier: '기공',
      phone: '010-4412-7788',
      gradeCode: 'A',
    );

    expect(created, isNotNull);
    expect(created!.status, ApplicationStatus.offered);
    expect(created.fromNetwork, isTrue);
    expect(created.gradeCode, 'A');
    final rows = notifier.forJob('job-5').where((a) => a.fromNetwork);
    expect(rows.single.workerName, '성실한목수');
  });

  test('보낸 제의는 회수하면 지원 상태로 되돌아온다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(applicationsProvider.notifier);

    notifier.sendOffers('job-3', ['app-2']);
    expect(notifier.byId('app-2')!.status, ApplicationStatus.offered);

    expect(notifier.withdrawOffer('app-2'), isTrue);
    expect(notifier.byId('app-2')!.status, ApplicationStatus.applied);
    expect(notifier.byId('app-2')!.offerSentAt, isNull);
  });

  test('순차 제의 대기 줄 — 1순번을 보내면 다음 순번이 1번이 된다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final queue = container.read(networkOfferQueueProvider.notifier);

    queue.enqueue('job-5', const [
      NetworkQueueEntry(
        workerName: '문틀장인',
        trade: '목공',
        techTier: '기공',
        phone: '010-1',
        gradeCode: 'A',
        order: 1,
      ),
      NetworkQueueEntry(
        workerName: '타일대장',
        trade: '목공',
        techTier: '준공',
        phone: '010-2',
        gradeCode: 'B',
        order: 2,
      ),
    ]);

    expect(queue.entriesFor('job-5').length, 2);
    expect(queue.firstFor('job-5')!.workerName, '문틀장인');
    queue.removeFirst('job-5');
    expect(queue.firstFor('job-5')!.workerName, '타일대장');
    expect(queue.firstFor('job-5')!.order, 1);
  });

  test('등급별 잔여 정원 — 모집한 등급만 잠긴다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(applicationsProvider.notifier);

    final job = JobPostingMock(
      id: 'job-grades',
      siteName: '등급 테스트',
      tradeName: '타일',
      region: '서울 마포',
      skillLevel: SkillLevel.senior,
      headcount: 2,
      dailyWage: 250000,
      workStartDate: DateTime(2026, 12, 20),
      workEndDate: DateTime(2026, 12, 21),
      description: '',
      equipmentNeeded: const [],
      employer: Mocks.employers.first,
      gradeRequirements: const [
        GradeRequirement(
          skillLevel: SkillLevel.senior,
          headcount: 1,
          dailyWageWon: 250000,
        ),
        GradeRequirement(
          skillLevel: SkillLevel.mid,
          headcount: 1,
          dailyWageWon: 200000,
        ),
      ],
    );
    container.read(jobBoardJobsProvider.notifier).addJob(job);

    expect(notifier.isGradeRecruited(job, '기공'), isTrue);
    expect(notifier.isGradeRecruited(job, '초공'), isFalse);
    expect(notifier.seatsLeftForGrade(job, '기공'), 1);
    expect(notifier.gradeSeatSummary(job), '기공 0/1 · 준공 0/1');
  });
}
