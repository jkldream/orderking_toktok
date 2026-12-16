import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/shared/models/ui_models.dart';

class JobBoardJobsNotifier extends StateNotifier<List<JobPostingMock>> {
  JobBoardJobsNotifier({List<JobPostingMock>? initialJobs})
    : super(List<JobPostingMock>.from(initialJobs ?? Mocks.jobPostings));

  void addJob(JobPostingMock job) {
    state = [job, ...state];
  }

  /// 공고 한 건 바꾸기 — 정원이 차면 `filled`로 자동 마감할 때 씁니다.
  void update(JobPostingMock job) {
    state = [for (final j in state) j.id == job.id ? job : j];
  }

  JobPostingMock? byId(String id) {
    for (final job in state) {
      if (job.id == id) return job;
    }
    return null;
  }

  /// 이 현장·공종의 공고들 (차수 순) — 인력배치의 1차·2차·3차 구인 목록
  List<JobPostingMock> forSiteTrade(String siteId, String trade) =>
      state.where((j) => j.siteId == siteId && j.tradeName == trade).toList()
        ..sort((a, b) => a.round.compareTo(b.round));

  int nextRound(String siteId, String trade) {
    final rounds = forSiteTrade(siteId, trade).map((j) => j.round);
    if (rounds.isEmpty) return 1;
    return rounds.reduce((a, b) => a > b ? a : b) + 1;
  }
}

final jobBoardJobsProvider =
    StateNotifierProvider<JobBoardJobsNotifier, List<JobPostingMock>>(
      (ref) => JobBoardJobsNotifier(),
    );
