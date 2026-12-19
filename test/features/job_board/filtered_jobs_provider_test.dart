import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';
import 'package:order_king/shared/models/ui_models.dart';

void main() {
  test('필터 없으면 목업 중 **모집 중인 공고**만 남는다 (지난 공고 제외)', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final today = DateTime.now();
    final jobs = container.read(filteredJobsProvider);
    // 목업 7건 중 '영통 상가 목공'(team-job-2)은 이틀 전에 시작해 모집이 끝났고,
    // '망원동 오피스텔 인테리어'(job-1)는 정원 충족(확정 2/2) 자동 마감(filled)입니다.
    expect(jobs.length, 5);
    expect(jobs.every((j) => j.isRecruitActiveOn(today)), isTrue);

    // 마감·지난 공고는 '마감·지난 공고' 목록에서 다시 볼 수 있습니다.
    // 정원 충족(job-1)은 `체결 마감` 워터마크 목록으로 따로 보여 줍니다 (2026-12-19).
    final archived = container.read(archivedJobsProvider);
    expect(archived.map((j) => j.id), containsAll(['team-job-2']));
    expect(archived.map((j) => j.id), isNot(contains('job-1')));

    final filled = container.read(filledJobsFilteredProvider);
    expect(filled.map((j) => j.id), ['job-1']);
  });

  test('trade 필터 시 해당 공정만 남는다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container
        .read(jobBoardFilterProvider.notifier)
        .update(const JobBoardFilter(trade: '타일'));

    final jobs = container.read(filteredJobsProvider);
    expect(jobs, isNotEmpty);
    expect(jobs.every((j) => j.tradeName == '타일'), isTrue);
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
        .update(const JobBoardFilter(skillLevels: {SkillLevel.senior}));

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

  // 2026-12-18 팀장 직접 검수 16: 기본 정렬이 **최신순**으로 바뀌었습니다.
  test('기본 정렬은 최신순 — 새로 올린 공고가 맨 앞에 온다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(jobSortOrderProvider), JobSortOrder.latest);

    final notifier = container.read(jobBoardJobsProvider.notifier);
    final now = DateTime.now();
    final fresh = JobPostingMock(
      id: 'job-newest',
      siteName: '새로 올린 현장',
      tradeName: '목공',
      region: '경기 화성',
      skillLevel: SkillLevel.senior,
      headcount: 1,
      dailyWage: 250000,
      workStartDate: now.add(const Duration(days: 3)),
      workEndDate: now.add(const Duration(days: 5)),
      description: '최신순 확인용',
      equipmentNeeded: const [],
      employer: Mocks.employers.first,
    );
    notifier.addJob(fresh);

    final jobs = container.read(filteredJobsProvider);
    expect(jobs.first.id, 'job-newest');
    // 목록 순서는 쌓인 순서(새 공고가 앞)를 지킵니다.
    final order = container.read(jobBoardJobsProvider);
    expect(
      jobs.map((j) => j.id).toList(),
      order
          .where((j) => !j.isPrivate && !j.isHidden)
          .where((j) => j.isRecruitActiveOn(DateTime.now()))
          .map((j) => j.id)
          .toList(),
    );
  });

  test('시작일순 옵션을 고르면 근무 시작일 가까운 순(오름차순)이 된다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container
        .read(jobSortOrderProvider.notifier)
        .select(JobSortOrder.startDate);
    final jobs = container.read(filteredJobsProvider);
    for (var i = 0; i < jobs.length - 1; i++) {
      expect(
        jobs[i].workStartDate.isBefore(jobs[i + 1].workStartDate) ||
            jobs[i].workStartDate.isAtSameMomentAs(jobs[i + 1].workStartDate),
        isTrue,
      );
    }
  });

  test('등급 필터는 체크박스처럼 여러 개를 함께 고를 수 있다', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container
        .read(jobBoardFilterProvider.notifier)
        .update(
          const JobBoardFilter(
            skillLevels: {SkillLevel.senior, SkillLevel.mid},
          ),
        );
    final jobs = container.read(filteredJobsProvider);
    expect(jobs, isNotEmpty);
    for (final job in jobs) {
      final grades = job.effectiveGradeRequirements
          .where((r) => r.headcount > 0)
          .map((r) => r.skillLevel)
          .toSet();
      expect(
        grades.contains(SkillLevel.senior) || grades.contains(SkillLevel.mid),
        isTrue,
      );
    }
  });
}
