import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';

export 'package:order_king/core/mocks/demo_data.dart' show Mocks;

final jobBoardFilterProvider =
    StateNotifierProvider<JobBoardFilterNotifier, JobBoardFilter>((ref) {
      return JobBoardFilterNotifier();
    });

class JobBoardFilterNotifier extends StateNotifier<JobBoardFilter> {
  JobBoardFilterNotifier() : super(const JobBoardFilter());

  void update(JobBoardFilter next) => state = next;
}

/// 구인공고 정렬 (스펙 1.1) — 기본은 **근무 시작일 가까운 순**, 최신순은 옵션.
enum JobSortOrder {
  startDate('시작일순', '근무 시작일이 가까운 순'),
  latest('최신순', '최근에 올린 공고부터');

  const JobSortOrder(this.label, this.description);

  final String label;
  final String description;
}

final jobSortOrderProvider =
    StateNotifierProvider<JobSortOrderNotifier, JobSortOrder>(
      (ref) => JobSortOrderNotifier(),
    );

class JobSortOrderNotifier extends StateNotifier<JobSortOrder> {
  JobSortOrderNotifier() : super(JobSortOrder.startDate);

  void select(JobSortOrder order) => state = order;
}

final expandedJobIdProvider = StateProvider<String?>((ref) => null);

/// 신고 접수함 — 공고 `⋯ > 신고` (허위/스팸/금전요구 3종, 스펙 1.1)
class JobReport {
  const JobReport({
    required this.jobId,
    required this.jobTitle,
    required this.reason,
    required this.reportedAt,
  });

  final String jobId;
  final String jobTitle;
  final String reason;
  final DateTime reportedAt;
}

final jobReportsProvider =
    StateNotifierProvider<JobReportsNotifier, List<JobReport>>(
      (ref) => JobReportsNotifier(),
    );

class JobReportsNotifier extends StateNotifier<List<JobReport>> {
  JobReportsNotifier() : super(const []);

  void add(JobReport report) => state = [report, ...state];
}

/// [jobBoardJobsProvider]를 읽으므로, 관리자 읽기 전용 화면처럼 하위
/// ProviderScope에서 공고 목록을 바꿔 끼울 때 이 화면의 필터도 함께 따라오도록
/// dependencies에 적어 둡니다.
final filteredJobsProvider = Provider<List<JobPostingMock>>(
  dependencies: [jobBoardJobsProvider, jobBoardFilterProvider],
  (ref) {
    final filter = ref.watch(jobBoardFilterProvider);
    final order = ref.watch(jobSortOrderProvider);
    var list = List<JobPostingMock>.from(ref.watch(jobBoardJobsProvider));

    if (filter.trade != null) {
      list = list.where((j) => j.tradeName == filter.trade).toList();
    }
    if (filter.region != null) {
      list = list.where((j) => j.region == filter.region).toList();
    }
    if (filter.skillLevel != null) {
      final level = filter.skillLevel!;
      list = list.where((j) => _jobMatchesSkillLevel(j, level)).toList();
    }

    // 기본 정렬: 근무 시작일이 가까운 순 (스펙 1.1 확정)
    if (order == JobSortOrder.latest) {
      list.sort((a, b) => b.workStartDate.compareTo(a.workStartDate));
    } else {
      list.sort((a, b) => a.workStartDate.compareTo(b.workStartDate));
    }

    return list;
  },
);

bool _jobMatchesSkillLevel(JobPostingMock job, SkillLevel level) {
  final grades = job.effectiveGradeRequirements
      .where((r) => r.headcount > 0)
      .map((r) => r.skillLevel);
  if (grades.isNotEmpty) {
    return grades.contains(level);
  }
  return job.skillLevel == level;
}
