import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/shared/models/ui_models.dart';

void main() {
  test('필터 없으면 목업 중 **모집 중인 공고**만 남는다 (지난 공고 제외)', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final today = DateTime.now();
    final jobs = container.read(filteredJobsProvider);
    // 목업 7건 중 '영통 상가 목공'(team-job-2)은 이틀 전에 시작해 모집이 끝났습니다.
    expect(jobs.length, 6);
    expect(jobs.every((j) => j.isRecruitActiveOn(today)), isTrue);

    // 지난 공고는 '마감·지난 공고' 목록에서 다시 볼 수 있습니다.
    final archived = container.read(archivedJobsProvider);
    expect(archived.map((j) => j.id), contains('team-job-2'));
  });

  test('trade 필터 시 해당 공정만 남는다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container
        .read(jobBoardFilterProvider.notifier)
        .update(const JobBoardFilter(trade: '목공'));

    final jobs = container.read(filteredJobsProvider);
    expect(jobs, isNotEmpty);
    expect(jobs.every((j) => j.tradeName == '목공'), isTrue);
  });

  test('region 필터 시 해당 지역만 남는다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container
        .read(jobBoardFilterProvider.notifier)
        .update(const JobBoardFilter(region: '서울 마포'));

    final jobs = container.read(filteredJobsProvider);
    expect(jobs, isNotEmpty);
    expect(jobs.every((j) => j.region == '서울 마포'), isTrue);
  });

  test('skillLevel 필터 시 해당 등급 공고만 남는다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container
        .read(jobBoardFilterProvider.notifier)
        .update(const JobBoardFilter(skillLevel: SkillLevel.senior));

    final jobs = container.read(filteredJobsProvider);
    expect(jobs, isNotEmpty);
    for (final job in jobs) {
      final grades = job.effectiveGradeRequirements
          .where((r) => r.headcount > 0)
          .map((r) => r.skillLevel);
      if (grades.isNotEmpty) {
        expect(grades, contains(SkillLevel.senior));
      } else {
        expect(job.skillLevel, SkillLevel.senior);
      }
    }
  });

  test('기본 정렬은 근무 시작일 가까운 순(오름차순)', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final jobs = container.read(filteredJobsProvider);
    for (var i = 0; i < jobs.length - 1; i++) {
      expect(
        jobs[i].workStartDate.isBefore(jobs[i + 1].workStartDate) ||
            jobs[i].workStartDate.isAtSameMomentAs(jobs[i + 1].workStartDate),
        isTrue,
      );
    }
  });

  test('최신순 옵션을 고르면 내림차순으로 바뀐다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(jobSortOrderProvider.notifier).select(JobSortOrder.latest);
    final jobs = container.read(filteredJobsProvider);
    for (var i = 0; i < jobs.length - 1; i++) {
      expect(
        jobs[i].workStartDate.isAfter(jobs[i + 1].workStartDate) ||
            jobs[i].workStartDate.isAtSameMomentAs(jobs[i + 1].workStartDate),
        isTrue,
      );
    }
  });
}
