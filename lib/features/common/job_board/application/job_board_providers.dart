import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';

export 'package:order_king/core/mocks/job_board_mocks.dart'
    show mockTradeOptions, mockRegionOptions;

final jobBoardFilterProvider =
    StateNotifierProvider<JobBoardFilterNotifier, JobBoardFilter>((ref) {
  return JobBoardFilterNotifier();
});

class JobBoardFilterNotifier extends StateNotifier<JobBoardFilter> {
  JobBoardFilterNotifier() : super(const JobBoardFilter());

  void update(JobBoardFilter next) => state = next;
}

final expandedJobIdProvider = StateProvider<String?>((ref) => null);

/// 지원하기 액션 메시지 (인증 연동 전 안내). UI는 이 문자열만 표시한다.
const jobApplyPendingMessage = '지원하기 — 인증 연동 후 구현 예정';

String applyToJobPending(String jobId) {
  // jobId는 후속 실연동 시 요청에 사용. 인증 전엔 안내만 반환.
  if (jobId.isEmpty) {
    return jobApplyPendingMessage;
  }
  return jobApplyPendingMessage;
}

final filteredJobsProvider = Provider<List<JobPostingMock>>((ref) {
  final filter = ref.watch(jobBoardFilterProvider);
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

  // 기본 정렬: 최신(근무 시작일 내림차순)
  list.sort((a, b) => b.workStartDate.compareTo(a.workStartDate));

  return list;
});

bool _jobMatchesSkillLevel(JobPostingMock job, SkillLevel level) {
  final grades = job.effectiveGradeRequirements
      .where((r) => r.headcount > 0)
      .map((r) => r.skillLevel);
  if (grades.isNotEmpty) {
    return grades.contains(level);
  }
  return job.skillLevel == level;
}
