import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';

export 'package:order_king/features/common/applications/application/application_models.dart';

String _md(DateTime d) => '${d.month}/${d.day}';

/// 지원·채용의 **유일한 상태 창구**.
///
/// - 기술자: [apply] 로 지원을 남기고, [cancel] 로 '지원·제안 받음'만 거둡니다.
/// - 업체: [hire] 로 채용(→ 확정 + 계약 + 스케줄 배치), [reject] 로 거절합니다.
/// - 알림은 여기서만 [NotificationCenter.emit] 으로 남깁니다.
///   (화면에서 누른 동작의 결과로만 생깁니다 — 상대 계정을 흉내내지 않습니다)
class ApplicationsNotifier extends StateNotifier<List<JobApplication>> {
  ApplicationsNotifier(this._ref)
      : super(List<JobApplication>.from(Mocks.applications));

  final Ref _ref;

  /// 최근 지원이 위로.
  List<JobApplication> get all => List<JobApplication>.unmodifiable(
        List<JobApplication>.from(state)
          ..sort((a, b) => b.appliedAt.compareTo(a.appliedAt)),
      );

  /// 한 공고의 지원자 — 최근 지원이 위로.
  List<JobApplication> forJob(String jobId) => List<JobApplication>.unmodifiable(
        state.where((a) => a.jobId == jobId).toList()
          ..sort((a, b) => b.appliedAt.compareTo(a.appliedAt)),
      );

  /// 이 공고에 이미 지원했나 (취소하면 다시 지원할 수 있습니다)
  bool hasApplied(String jobId) => state.any((a) => a.jobId == jobId);

  int countForJob(String jobId) =>
      state.where((a) => a.jobId == jobId).length;

  int hiredCountForJob(String jobId) =>
      state.where((a) => a.jobId == jobId && a.status.isHired).length;

  ApplicationStatus? statusForJob(String jobId) {
    for (final a in state) {
      if (a.jobId == jobId) return a.status;
    }
    return null;
  }

  JobApplication? byId(String applicationId) {
    for (final a in state) {
      if (a.id == applicationId) return a;
    }
    return null;
  }

  /// 기술자 — 지원하기.
  ApplyOutcome apply(JobPostingMock job) {
    if (hasApplied(job.id)) return ApplyOutcome.alreadyApplied;
    if (hiredCountForJob(job.id) >= job.headcount) return ApplyOutcome.full;

    final now = DateTime.now();
    final application = JobApplication(
      id: 'app-${now.microsecondsSinceEpoch}',
      jobId: job.id,
      workerName: Mocks.myProfile.nickname,
      trade: job.tradeName,
      techTier: job.skillLevel.label,
      phone: '',
      appliedAt: now,
      status: ApplicationStatus.applied,
    );
    state = [application, ...state];

    // 업체에게 — 내 화면에서 실제로 누른 결과로만 남깁니다.
    _ref.read(notificationCenterProvider).emit(
          kind: AlertKind.applicationReceived,
          title: '${application.workerName} 님이 지원했습니다',
          body: '${job.siteName} · ${job.tradeName} ${job.skillLevel.label}',
          targetRoute: 'jobs',
          actionLabel: '지원자 보기',
        );

    return ApplyOutcome.applied;
  }

  /// 기술자 — 지원 취소. '지원'·'제안 받음'에서만 됩니다.
  bool cancel(String applicationId) {
    final application = byId(applicationId);
    if (application == null || !application.status.isOpen) return false;
    state = state.where((a) => a.id != applicationId).toList();
    return true;
  }

  /// 업체 — 채용.
  ///
  /// 지원이 '확정'이 되고, 계약이 생겨 업체 스케줄의 그 현장·날짜에 배치됩니다.
  /// 정원이 차면 남은 '지원·제안 받음'은 '만료'로 내려갑니다.
  HireOutcome hire(String applicationId) {
    final application = byId(applicationId);
    if (application == null || !application.status.isOpen) {
      return HireOutcome.notHireable;
    }

    final job = _jobOf(application.jobId);
    if (job == null) return HireOutcome.jobMissing;
    if (hiredCountForJob(job.id) >= job.headcount) return HireOutcome.full;

    state = [
      for (final a in state)
        a.id == application.id
            ? a.copyWith(status: ApplicationStatus.hired)
            : a,
    ];

    // 계약 — 업체 스케줄의 현장에 그 기술자를 배치합니다.
    final grades = job.effectiveGradeRequirements;
    int headcountOf(SkillLevel level) => grades
        .where((g) => g.skillLevel == level)
        .fold<int>(0, (sum, g) => sum + g.headcount);

    final siteId = _ref.read(employerSitesProvider.notifier).ensureSiteForHire(
          siteName: job.siteName,
          startDate: job.workStartDate,
          endDate: job.workEndDate,
          trade: job.tradeName,
          senior: headcountOf(SkillLevel.senior),
          mid: headcountOf(SkillLevel.mid),
          junior: headcountOf(SkillLevel.junior),
        );

    _ref.read(contractsProvider.notifier).add(
          ContractMock(
            id: 'contract-${application.id}',
            jobId: job.id,
            siteId: siteId,
            workerName: application.workerName,
            workerPhone: application.phone,
            trade: application.trade,
            startDate: job.workStartDate,
            endDate: job.workEndDate,
            dailyWage: job.dailyWage,
          ),
        );

    if (hiredCountForJob(job.id) >= job.headcount) {
      state = [
        for (final a in state)
          a.jobId == job.id && a.status.isOpen
              ? a.copyWith(status: ApplicationStatus.expired)
              : a,
      ];
    }

    // 기술자에게 — 채용 확정 한 줄.
    _ref.read(notificationCenterProvider).emit(
          kind: AlertKind.applicationHired,
          title: '${job.siteName} 채용이 확정되었습니다',
          body: '${job.employer.nickname} · ${_md(job.workStartDate)} 시작 · '
              '일당 ${MoneyFormat.won(job.dailyWage)}',
          targetRoute: 'jobs',
          actionLabel: '내 지원 현황',
        );

    return HireOutcome.hired;
  }

  /// 업체 — 거절.
  bool reject(String applicationId) {
    final application = byId(applicationId);
    if (application == null || !application.status.isOpen) return false;

    state = [
      for (final a in state)
        a.id == application.id
            ? a.copyWith(status: ApplicationStatus.rejected)
            : a,
    ];

    final job = _jobOf(application.jobId);
    _ref.read(notificationCenterProvider).emit(
          kind: AlertKind.applicationRejected,
          title: job == null
              ? '${application.workerName} 님의 지원을 거절했습니다'
              : '${job.siteName} 지원이 거절되었습니다',
          body: job == null
              ? '지원자 관리에서 정리했습니다'
              : '${job.employer.nickname} · 다른 일감을 확인해 보세요',
          targetRoute: 'jobs',
          actionLabel: '일감 보기',
        );

    return true;
  }

  JobPostingMock? _jobOf(String jobId) {
    for (final job in _ref.read(jobBoardJobsProvider)) {
      if (job.id == jobId) return job;
    }
    return null;
  }
}

final applicationsProvider =
    StateNotifierProvider<ApplicationsNotifier, List<JobApplication>>(
  (ref) => ApplicationsNotifier(ref),
);

/// 채용으로 맺어진 목업 계약 — 업체 스케줄의 배치 명단이 이 목록을 봅니다.
class ContractsNotifier extends StateNotifier<List<ContractMock>> {
  ContractsNotifier() : super(List<ContractMock>.from(Mocks.contracts));

  List<ContractMock> forSite(String siteId) => List<ContractMock>.unmodifiable(
        state.where((c) => c.siteId == siteId),
      );

  void add(ContractMock contract) {
    state = [contract, ...state.where((c) => c.id != contract.id)];
  }
}

final contractsProvider =
    StateNotifierProvider<ContractsNotifier, List<ContractMock>>(
  (ref) => ContractsNotifier(),
);
