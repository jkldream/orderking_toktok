import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/job_board_mocks.dart';
import 'package:order_king/shared/models/ui_models.dart';

class JobBoardJobsNotifier extends StateNotifier<List<JobPostingMock>> {
  JobBoardJobsNotifier() : super(List<JobPostingMock>.from(mockJobs));

  void addJob(JobPostingMock job) {
    state = [job, ...state];
  }
}

final jobBoardJobsProvider =
    StateNotifierProvider<JobBoardJobsNotifier, List<JobPostingMock>>(
  (ref) => JobBoardJobsNotifier(),
);
