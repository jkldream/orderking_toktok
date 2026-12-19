import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/persistence/ok_local_codec.dart';
import 'package:order_king/core/persistence/ok_local_store.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';

class JobBoardJobsNotifier extends StateNotifier<List<JobPostingMock>> {
  JobBoardJobsNotifier({
    List<JobPostingMock>? initialJobs,
    bool persist = true,
    this.onJobClosed,
    this.onHydrated,
  }) : _persist = persist && initialJobs == null,
       super(List<JobPostingMock>.from(initialJobs ?? Mocks.jobPostings)) {
    if (_persist) {
      addListener((_) => _saveSoon());
      _hydrate();
    }
  }

  /// [`closeJob`]으로 공고를 마감했을 때 부르는 창구 — 그 공고의 미확정 지원을
  /// 만료로 정리합니다 (2026-12-19 조민2 검수 3). provider가 이 자리에
  /// `applicationsProvider.notifier.expireOpenForJob`을 연결합니다.
  final void Function(String jobId)? onJobClosed;

  /// 저장값 복원이 끝난 뒤 한 번 부르는 창구 — 정원을 다 채운 채 `open`으로
  /// 남은 저장 공고까지 함께 정리하려고 provider가 `normalizeInactiveJobs`를 연결합니다.
  final void Function()? onHydrated;

  final bool _persist;
  bool _hydrated = false;
  bool _dirtyBeforeHydrate = false;

  Future<void> _hydrate() async {
    final raw = await OkLocalStore.read(OkLocalStore.jobsKey);
    if (!mounted) return;
    if (raw is List && raw.isNotEmpty) {
      final restored = <JobPostingMock>[
        for (final row in raw)
          if (OkLocalCodec.jobFromJson(row) case final JobPostingMock job) job,
      ];
      if (restored.isNotEmpty) {
        // 기기에 남은 목업 공고의 업체 닉네임 덩어리를 새 목업과 맞춥니다.
        // · 전에는 job-1~5가 한빛소장 등 다른 목업 업체 명의로 저장돼 회사명이
        //   엇갈렸고 (2026-12-19 확인 1건),
        // · 이제는 옛 저장값에 없는 누적 구인(totalRecruitCount)이 빠져 구인 카드만
        //   입금 완료+미지불로 계산된 수를 보여 My 평판과 어긋났습니다.
        // 목업 id인 공고만 최신 목업 업체로 바꾸고, 사용자 등록 공고는 그대로 둡니다.
        final mockById = {for (final j in Mocks.jobPostings) j.id: j};
        state = [
          for (final job in restored)
            if (mockById[job.id] case final fresh?)
              job.copyWith(
                employer: fresh.employer,
                // 2026-12-19 재검수 — 목업 공고 시드에 현장 id(siteId)가 생겼으니,
                // 기기에 남은 목업 공고에 그 값이 비어 있으면 함께 채웁니다(공고 복제·
                // 최근 공고 불러오기에서 저장 현장으로 자동 연결되는 열쇠).
                siteId: job.siteId.isEmpty ? fresh.siteId : job.siteId,
              )
            else
              job,
        ];
      }
    }
    _hydrated = true;
    // 기기에 남은 저장값 정리 — 이미 마감(`closed`)·정원 충족(`filled`)·근무일이 지난
    // 공고에 미확정 지원이 남아 있으면 `만료 · 모집 마감`으로 맞춥니다
    // (2026-12-19 팀장 확정: 자동 마감 통일 + 시드 정리. 알림 없음).
    _expireOpenForInactiveJobs();
    onHydrated?.call();
    if (_dirtyBeforeHydrate) {
      _dirtyBeforeHydrate = false;
      _saveSoon();
    }
  }

  void _expireOpenForInactiveJobs() {
    final today = DateTime.now();
    for (final job in state) {
      if (job.status == JobPostStatus.open && !job.isPastOn(today)) continue;
      onJobClosed?.call(job.id);
    }
  }

  void _saveSoon() {
    if (!_persist) return;
    if (!_hydrated) {
      _dirtyBeforeHydrate = true;
      return;
    }
    OkLocalStore.write(OkLocalStore.jobsKey, [
      for (final job in state) OkLocalCodec.jobToJson(job),
    ]);
  }

  void addJob(JobPostingMock job) {
    state = [job, ...state];
  }

  /// 공고 한 건 바꾸기 — 정원이 차면 `filled`로 자동 마감할 때 씁니다.
  void update(JobPostingMock job) {
    state = [for (final j in state) j.id == job.id ? job : j];
  }

  /// [공고 마감] — 업체가 직접 모집을 끝냅니다 (스펙 1.1 공고 수정·마감).
  /// 지원자가 생긴 뒤에는 핵심 조건을 바꿀 수 없고, 마감한 뒤 새로 게시합니다.
  ///
  /// 마감하면 그 공고의 **미확정 지원 전부**(지원·제안 보냄 — 인맥 제안 포함)를
  /// `만료 · 모집 마감`으로 정리합니다 (2026-12-19 조민2 검수 3).
  /// 마감 후 재게시(`job_edit_actions.dart`)도 이 `closeJob`을 거칩니다.
  bool closeJob(String jobId) {
    final job = byId(jobId);
    if (job == null || job.status != JobPostStatus.open) return false;
    update(job.copyWith(status: JobPostStatus.closed));
    onJobClosed?.call(jobId);
    return true;
  }

  /// [정원 충족 자동 마감] — 채용·수락으로 모집 정원이 다 차면 공고를 `filled`로
  /// 닫습니다. [closeJob]과 똑같이 그 공고의 **남은 미확정 지원·제안을 전부**
  /// `만료 · 모집 마감`으로 조용히 정리합니다 (별도 알림 없음).
  /// (2026-12-19 팀장 확정 — 정원 충족 자동 마감 통일)
  bool fillJob(String jobId) {
    final job = byId(jobId);
    if (job == null || job.status != JobPostStatus.open) return false;
    update(job.copyWith(status: JobPostStatus.filled));
    onJobClosed?.call(jobId);
    return true;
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
    StateNotifierProvider<JobBoardJobsNotifier, List<JobPostingMock>>((ref) {
      return JobBoardJobsNotifier(
        onJobClosed: (jobId) => ref
            .read(applicationsProvider.notifier)
            .expireOpenForJob(jobId),
        onHydrated: () =>
            ref.read(applicationsProvider.notifier).normalizeInactiveJobs(),
      );
    });
