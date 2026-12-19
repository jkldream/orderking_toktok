import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/persistence/ok_local_codec.dart';
import 'package:order_king/core/persistence/ok_local_store.dart';
import 'package:order_king/shared/models/ui_models.dart';

class JobBoardJobsNotifier extends StateNotifier<List<JobPostingMock>> {
  JobBoardJobsNotifier({List<JobPostingMock>? initialJobs, bool persist = true})
    : _persist = persist && initialJobs == null,
      super(List<JobPostingMock>.from(initialJobs ?? Mocks.jobPostings)) {
    if (_persist) {
      addListener((_) => _saveSoon());
      _hydrate();
    }
  }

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
        // 기기에 남은 목업 공고의 **옛 업체 회사명을 새 목업과 맞춥니다** (2026-12-19 확인 1건).
        // 전에는 job-1~5가 한빛소장·공간팀장·라인파트너스로 저장돼, 새 빌드에서도
        // 게시판 회사명과 My 회사명(봉담 인테리어)이 엇갈리고 내 구인 현황에서 빠졌습니다.
        // 목업 id이면서 아직 **다른 목업 업체** 명의로 남아 있는 것만 고칩니다(사용자 등록 공고는 그대로).
        final mockById = {for (final j in Mocks.jobPostings) j.id: j};
        final otherMockEmployerIds = {
          for (final e in Mocks.employers)
            if (e.profileId != Mocks.myEmployerBundle.profileId) e.profileId,
        };
        state = [
          for (final job in restored)
            if (mockById[job.id] case final fresh?
                when fresh.employer.profileId ==
                        Mocks.myEmployerBundle.profileId &&
                    otherMockEmployerIds.contains(job.employer.profileId))
              job.copyWith(employer: fresh.employer)
            else
              job,
        ];
      }
    }
    _hydrated = true;
    if (_dirtyBeforeHydrate) {
      _dirtyBeforeHydrate = false;
      _saveSoon();
    }
  }

  void _saveSoon() {
    if (!_persist) return;
    if (!_hydrated) {
      _dirtyBeforeHydrate = true;
      return;
    }
    OkLocalStore.write(
      OkLocalStore.jobsKey,
      [for (final job in state) OkLocalCodec.jobToJson(job)],
    );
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
  bool closeJob(String jobId) {
    final job = byId(jobId);
    if (job == null || job.status != JobPostStatus.open) return false;
    update(job.copyWith(status: JobPostStatus.closed));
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
    StateNotifierProvider<JobBoardJobsNotifier, List<JobPostingMock>>(
      (ref) => JobBoardJobsNotifier(),
    );
