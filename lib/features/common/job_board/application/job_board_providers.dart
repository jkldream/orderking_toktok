import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_report_models.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/shared/models/ui_models.dart';

export 'package:order_king/core/mocks/demo_data.dart' show Mocks;
export 'package:order_king/features/common/job_board/application/job_report_models.dart';

final jobBoardFilterProvider =
    StateNotifierProvider<JobBoardFilterNotifier, JobBoardFilter>((ref) {
      return JobBoardFilterNotifier();
    });

class JobBoardFilterNotifier extends StateNotifier<JobBoardFilter> {
  JobBoardFilterNotifier() : super(const JobBoardFilter());

  void update(JobBoardFilter next) => state = next;
}

/// 구인공고 정렬 (스펙 1.1, 2026-12-18 팀장 직접 검수 16) —
/// **기본값은 최신순**(최근에 올린 공고부터)입니다.
/// 시작일순은 옵션입니다.
enum JobSortOrder {
  latest('최신순', '최근에 올린 공고부터'),
  startDate('시작일순', '근무 시작일이 가까운 순');

  const JobSortOrder(this.label, this.description);

  final String label;
  final String description;
}

final jobSortOrderProvider =
    StateNotifierProvider<JobSortOrderNotifier, JobSortOrder>(
      (ref) => JobSortOrderNotifier(),
    );

class JobSortOrderNotifier extends StateNotifier<JobSortOrder> {
  // 2026-12-18 팀장 직접 검수 16: 기본 정렬은 최신순.
  JobSortOrderNotifier() : super(JobSortOrder.latest);

  void select(JobSortOrder order) => state = order;
}

final expandedJobIdProvider = StateProvider<String?>((ref) => null);

/// 신고 접수함 — 공고 `⋯ > 신고` (허위/스팸/금전요구 3종, 스펙 1.1)
///
/// 운영자 처리(스펙 2.4.2): [hideJob] `[공고 내리기]` — 공고를 숨기고 작성자에게 알림,
/// [dismiss] `[문제없음]`. 처리한 신고는 상태가 바뀌고 다시 처리할 수 없습니다.
final jobReportsProvider =
    StateNotifierProvider<JobReportsNotifier, List<JobReport>>(
      (ref) => JobReportsNotifier(ref),
    );

class JobReportsNotifier extends StateNotifier<List<JobReport>> {
  JobReportsNotifier(this._ref) : super(List<JobReport>.from(Mocks.jobReports));

  final Ref _ref;

  void add(JobReport report) => state = [report, ...state];

  JobReport? byId(String id) {
    for (final r in state) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// `[공고 내리기]` — 신고를 숨김으로 처리하고 공고를 내린다 (is_hidden).
  /// 작성자에게는 숨김 처리 알림이 한 줄 남습니다 (스펙 2.4.2).
  bool hideJob(String reportId) {
    final report = byId(reportId);
    if (report == null || !report.isPending) return false;
    final now = DateTime.now();
    state = [
      for (final r in state)
        r.id == reportId
            ? r.copyWith(status: JobReportStatus.hidden, handledAt: now)
            : r,
    ];

    final jobs = _ref.read(jobBoardJobsProvider.notifier);
    final job = jobs.byId(report.jobId);
    if (job != null) {
      jobs.update(job.copyWith(isHidden: true, hiddenAt: now, hiddenBy: '운영자'));
    }

    _ref
        .read(notificationCenterProvider)
        .emit(
          kind: AlertKind.system,
          title: '공고가 숨김 처리되었습니다',
          body: '${report.jobTitle} · 신고 사유: ${report.reason}',
          targetRoute: 'jobs',
          actionLabel: '구인 보기',
        );
    return true;
  }

  /// `[문제없음]` — 신고를 기각하고 공고는 그대로 둔다.
  bool dismiss(String reportId) {
    final report = byId(reportId);
    if (report == null || !report.isPending) return false;
    final now = DateTime.now();
    state = [
      for (final r in state)
        r.id == reportId
            ? r.copyWith(status: JobReportStatus.noIssue, handledAt: now)
            : r,
    ];
    return true;
  }
}

/// [jobBoardJobsProvider]를 읽으므로, 관리자 읽기 전용 화면처럼 하위
/// ProviderScope에서 공고 목록을 바꿔 끼울 때 이 화면의 필터도 함께 따라오도록
/// dependencies에 적어 둡니다.
///
/// **지난 공고는 활성 목록에 넣지 않습니다** — 근무 시작일이 지난 공고는 자동
/// 마감(스펙 1.1)으로 보고, 업체는 '마감·지난 공고'에서 다시 봅니다 (검수 10).
final filteredJobsProvider = Provider<List<JobPostingMock>>(
  dependencies: [jobBoardJobsProvider, jobBoardFilterProvider],
  (ref) {
    final filter = ref.watch(jobBoardFilterProvider);
    final order = ref.watch(jobSortOrderProvider);
    final today = DateTime.now();
    var list = List<JobPostingMock>.from(ref.watch(jobBoardJobsProvider))
      // 비공개 공고(인맥 바로 제안용)와 운영자가 내린 공고는 게시판에 보이지 않습니다.
      ..removeWhere((j) => j.isPrivate || j.isHidden)
      // 마감·지난 공고는 활성 구인 목록에서 뺍니다.
      ..removeWhere((j) => !j.isRecruitActiveOn(today));

    if (filter.trade != null) {
      list = list.where((j) => j.tradeName == filter.trade).toList();
    }
    if (filter.region != null) {
      list = list.where((j) => j.region == filter.region).toList();
    }
    // 등급은 **체크박스 복수 선택** — 고른 등급 중 하나라도 모집하면 남깁니다.
    if (filter.skillLevels.isNotEmpty) {
      final levels = filter.skillLevels;
      list = list
          .where((j) => levels.any((l) => _jobMatchesSkillLevel(j, l)))
          .toList();
    }
    // 팀 단위 보기 — 팀으로 구하는 공고만 (검수 21)
    if (filter.teamOnly) {
      list = list.where((j) => j.recruitAsTeam).toList();
    }

    // 기본 정렬(최신순)은 목록이 쌓인 순서 그대로 둡니다 — 새 공고가 맨 앞입니다.
    if (order == JobSortOrder.startDate) {
      list.sort((a, b) => a.workStartDate.compareTo(b.workStartDate));
    }

    return list;
  },
);

/// 목록에 지금 필터(공종·지역·등급·팀 단위)를 적용합니다.
///
/// 활성 목록과 마감 목록이 **같은 조건**을 써야 필터를 걸었을 때 두 숫자가 어긋나지
/// 않습니다 (2026-12-19 구름이 검수 6 — 필터를 걸어도 마감 숫자가 그대로였습니다).
List<JobPostingMock> applyJobBoardFilter(
  List<JobPostingMock> list,
  JobBoardFilter filter,
) {
  var out = List<JobPostingMock>.from(list);
  if (filter.trade != null) {
    out = out.where((j) => j.tradeName == filter.trade).toList();
  }
  if (filter.region != null) {
    out = out.where((j) => j.region == filter.region).toList();
  }
  if (filter.skillLevels.isNotEmpty) {
    final levels = filter.skillLevels;
    out = out
        .where((j) => levels.any((l) => _jobMatchesSkillLevel(j, l)))
        .toList();
  }
  if (filter.teamOnly) {
    out = out.where((j) => j.recruitAsTeam).toList();
  }
  return out;
}

/// 마감·지난 공고를 **지금 필터와 같은 기준**으로 걸러 낸 목록.
///
/// 화면의 `마감 N건` 숫자와 접어 둔 목록이 이 하나를 같이 씁니다.
final archivedJobsFilteredProvider = Provider<List<JobPostingMock>>(
  dependencies: [
    jobBoardJobsProvider,
    jobBoardFilterProvider,
    archivedJobsProvider,
  ],
  (ref) {
    final filter = ref.watch(jobBoardFilterProvider);
    return applyJobBoardFilter(ref.watch(archivedJobsProvider), filter);
  },
);

/// **체결 마감된 공고** — 정원을 다 채워 `filled`로 닫힌 공고.
///
/// 2026-12-19 찬우 님 확정: 정원 충족으로 완전히 체결된 공고에만 카드 위에
/// `체결 마감` 도장 워터마크를 찍고, 체결자 공개 닉네임을 보여 줍니다.
/// 업체 `구인`·워커 `일감` 양쪽 게시판이 같은 목록을 씁니다.
final filledJobsFilteredProvider = Provider<List<JobPostingMock>>(
  dependencies: [jobBoardJobsProvider, jobBoardFilterProvider],
  (ref) {
    final filter = ref.watch(jobBoardFilterProvider);
    final filled = ref
        .watch(jobBoardJobsProvider)
        .where(
          (j) =>
              !j.isPrivate && !j.isHidden && j.status == JobPostStatus.filled,
        )
        .toList();
    return applyJobBoardFilter(filled, filter);
  },
);

/// 마감·지난 공고 — 업체가 자기 이력과 마감 상태를 보는 목록입니다.
/// (활성 목록에서는 빠지지만 완전히 사라지지는 않습니다)
///
/// 정원 충족(`filled`) 공고는 `체결 마감` 워터마크 목록([filledJobsFilteredProvider])으로
/// 따로 보여 주므로 여기에서는 빠집니다.
final archivedJobsProvider = Provider<List<JobPostingMock>>(
  dependencies: [jobBoardJobsProvider],
  (ref) {
    final today = DateTime.now();
    return ref
        .watch(jobBoardJobsProvider)
        .where(
          (j) =>
              !j.isPrivate &&
              !j.isHidden &&
              !j.isRecruitActiveOn(today) &&
              j.status != JobPostStatus.filled,
        )
        .toList()
      ..sort((a, b) => b.workStartDate.compareTo(a.workStartDate));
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
