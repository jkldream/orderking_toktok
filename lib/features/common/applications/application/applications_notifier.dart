import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/persistence/ok_local_codec.dart';
import 'package:order_king/core/persistence/ok_local_store.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/common/applications/application/contract_change_provider.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/worker/profile/application/worker_profile_provider.dart';
import 'package:order_king/shared/models/ui_models.dart';

export 'package:order_king/features/common/applications/application/application_models.dart';

String _md(DateTime d) => '${d.month}/${d.day}';

/// 공고의 지급 방식 — 5종 중 고른 하나 (스펙 1.1.1). 목록이 비면 '당일'.
String payMethodOf(JobPostingMock job) =>
    job.paymentMethods.isNotEmpty ? job.paymentMethods.first : '당일';

/// 이름 여럿을 '김성호·이현우'로.
String _namesOf(List<JobApplication> rows) =>
    rows.map((a) => a.workerName).join('·');

/// 지원·채용·체결 제안의 **유일한 상태 창구**.
///
/// - 기술자: [apply] 로 지원을 남기고, [cancel] 로 '지원·제안 받음'만 거둡니다.
///   제안을 받으면 [acceptOffer]('체결하기') / [declineOffer]('거절') 로 답합니다.
/// - 업체: [sendOffers] 로 여러 명에게 체결 제안, [hire] 로 바로 채용,
///   [reject] 로 거절합니다.
/// - **체결 판정은 오직 '누른 순간의 남은 자리'**입니다. 제안에 유효 시간은 없고,
///   자리가 찰 때까지 몇 차수든 보낸 제안이 동시에 살아 있습니다.
/// - 알림은 여기서만 [NotificationCenter.emit] 으로 남깁니다.
///   (화면에서 누른 동작의 결과로만 생깁니다 — 상대 계정을 흉내내지 않습니다)
class ApplicationsNotifier extends StateNotifier<List<JobApplication>> {
  ApplicationsNotifier(
    this._ref, {
    DateTime Function()? clock,
    List<JobApplication>? initial,
    bool persist = true,
  }) : _clock = clock ?? DateTime.now,
       _persist = persist && initial == null,
       super(List<JobApplication>.from(initial ?? Mocks.applications)) {
    if (_persist) {
      addListener((_) => _saveSoon());
      _hydrate();
    }
  }

  final Ref _ref;

  /// 이 기기에 남기는가 (새로고침 유지 — 추가 검수 8)
  final bool _persist;
  bool _hydrated = false;
  bool _dirtyBeforeHydrate = false;

  Future<void> _hydrate() async {
    final raw = await OkLocalStore.read(OkLocalStore.applicationsKey);
    if (!mounted) return;
    if (raw is List && raw.isNotEmpty) {
      final restored = <JobApplication>[
        for (final row in raw)
          if (OkLocalCodec.applicationFromJson(row)
              case final JobApplication application)
            application,
      ];
      if (restored.isNotEmpty) state = restored;
    }
    _hydrated = true;
    // 기기에 남은 저장값 정리 — 이미 마감·정원 충족·근무일이 지난 공고에
    // 미확정 지원(`지원`·`제안 보냄`)이 남아 있으면 `만료 · 모집 마감`으로 맞춥니다
    // (2026-12-19 팀장 확정: 자동 마감 통일 + 시드 정리. 알림 없음).
    normalizeInactiveJobs();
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
    OkLocalStore.write(OkLocalStore.applicationsKey, [
      for (final a in state) OkLocalCodec.applicationToJson(a),
    ]);
  }

  /// 제안 시각·테스트용 시계. 만료 계산에는 쓰지 않습니다.
  final DateTime Function() _clock;

  /// 최근 지원이 위로.
  List<JobApplication> get all => List<JobApplication>.unmodifiable(
    List<JobApplication>.from(state)
      ..sort((a, b) => b.appliedAt.compareTo(a.appliedAt)),
  );

  /// 한 공고의 지원자 — 최근 지원이 위로.
  List<JobApplication> forJob(String jobId) =>
      List<JobApplication>.unmodifiable(
        state.where((a) => a.jobId == jobId).toList()
          ..sort((a, b) => b.appliedAt.compareTo(a.appliedAt)),
      );

  /// 이 공고에 **내가** 이미 지원했나 (취소하면 다시 지원할 수 있습니다).
  ///
  /// 목업에는 다른 작업자의 지원도 함께 있어서 `jobId`만으로 보면 다른 사람의
  /// 지원을 내 지원으로 잘못 봅니다 — 내 닉네임의 지원만 셉니다
  /// (2026-12-19 정다현 님 피클 P1).
  bool hasApplied(String jobId) => myApplicationFor(jobId) != null;

  /// 이 공고에 대한 **내 지원** — 지원·제안·확정·거절·만료 무엇이든 가장 최근 것.
  JobApplication? myApplicationFor(String jobId) {
    final myName = Mocks.myProfile.nickname.trim();
    for (final a in state) {
      if (a.jobId == jobId && a.workerName.trim() == myName) return a;
    }
    return null;
  }

  int countForJob(String jobId) => state.where((a) => a.jobId == jobId).length;

  /// 한 공고의 지원자 수 묶음 — 화면 모두가 이 값을 씁니다 (지원자 수 불일치 수정).
  JobApplicantCounts countsForJob(String jobId) =>
      JobApplicantCounts.of(jobId, state);

  int hiredCountForJob(String jobId) =>
      state.where((a) => a.jobId == jobId && a.status.isHired).length;

  /// 답을 기다리는 제안 수 — 업체 화면의 '제안 보냄' 묶음.
  int offeredCountForJob(String jobId) => state
      .where((a) => a.jobId == jobId && a.status == ApplicationStatus.offered)
      .length;

  /// 남은 자리 — 정원에서 확정 인원을 뺀 값. 체결 판정이 보는 유일한 숫자입니다.
  int seatsLeftForJob(String jobId) {
    final job = _jobOf(jobId);
    if (job == null) return 0;
    final left = job.headcount - hiredCountForJob(jobId);
    return left < 0 ? 0 : left;
  }

  /// 등급별 확정 인원 — 초공/준공/기공 자리를 따로 셉니다 (스펙 1.2)
  int hiredCountForJobByGrade(String jobId, String gradeLabel) => state
      .where(
        (a) => a.jobId == jobId && a.status.isHired && a.techTier == gradeLabel,
      )
      .length;

  /// 이 공고가 그 등급을 모집하고 있나.
  ///
  /// 복수 등급 공개 모집([JobPostingMock.recruitGrades])이면 그 목록 안에 있을 때만,
  /// 기존 공고는 등급별 모집표(`gradeRequirements`) → 없으면 대표 등급으로 봅니다.
  bool isGradeRecruited(JobPostingMock job, String gradeLabel) =>
      job.recruitedGradeLevels.any((l) => l.label == gradeLabel);

  /// 그 공고가 **모집하지 않는 등급**의 사람인가 — 채용·확정을 막는 판정.
  /// (검수: 등급 불일치 채용 허용 — 모집 등급표가 있는 공고에서만 적용합니다)
  bool isGradeMismatch(JobPostingMock job, String gradeLabel) {
    // 옛 단일 등급 공고(등급표·모집 등급 목록 없음)는 등급 잠금을 걸지 않습니다.
    if (job.recruitGrades.isEmpty && job.gradeRequirements.isEmpty) return false;
    const known = {'초공', '준공', '기공'};
    if (!known.contains(gradeLabel)) return false;
    return !isGradeRecruited(job, gradeLabel);
  }

  /// **채용할 때** 공고가 열어 둔 모집 등급과 다른 지원자인가 — 확인 경고 팝업 판정.
  /// 공고가 열어 둔 모집 등급 목록(`recruitedGradeLevels`) 안에 지원자의
  /// **지원 등급**이 없을 때만 경고합니다 (2026-12-19 팀장 지시 — 복수 등급 구인).
  /// 등급표가 없는 단일 등급 공고도 공고의 대표 등급을 모집 등급으로 봅니다.
  /// (2026-12-19 조민2 검수 8 — 희망 등급(기공)과 다른 등급(준공) 지원자)
  bool isHireGradeMismatch(JobPostingMock job, String gradeLabel) {
    const known = {'초공', '준공', '기공'};
    if (!known.contains(gradeLabel)) return false;
    final grades = job.recruitedGradeLevels;
    if (grades.isEmpty) return false;
    return !grades.any((g) => g.label == gradeLabel);
  }

  /// 등급별 잔여 정원. 모집하지 않는 등급이면 **0자리**를 돌려줍니다.
  /// (예전에는 전체 잔여 자리를 돌려줘 등급이 다른 사람도 제안·채용됐습니다 — 검수)
  ///
  /// 복수 등급 공개 모집은 등급별 정원이 따로 없이 **총 정원 하나**를 함께 쓰므로,
  /// 모집 등급이면 전체 남은 자리([seatsLeftForJob])를 돌려줍니다.
  int seatsLeftForGrade(JobPostingMock job, String gradeLabel) {
    if (job.recruitGrades.isNotEmpty) {
      if (!isGradeRecruited(job, gradeLabel)) return 0;
      return seatsLeftForJob(job.id);
    }
    // 등급별 모집표가 없는 공고는 전체 정원만 봅니다.
    if (job.gradeRequirements.isEmpty) {
      return seatsLeftForJob(job.id);
    }
    if (!isGradeRecruited(job, gradeLabel)) return 0;
    final target = job.gradeRequirements
        .where((r) => r.skillLevel.label == gradeLabel)
        .fold<int>(0, (sum, r) => sum + r.headcount);
    final left = target - hiredCountForJobByGrade(job.id, gradeLabel);
    return left < 0 ? 0 : left;
  }

  /// 등급별 자리 표시 줄 — '기공 1/2 · 준공 0/1'
  String gradeSeatSummary(JobPostingMock job) {
    if (job.isOpenGradePool) {
      final hired = hiredCountForJob(job.id);
      return '${job.recruitGradeLabel} $hired/${job.headcount}';
    }
    final parts = <String>[];
    for (final r in job.effectiveGradeRequirements) {
      if (r.headcount <= 0) continue;
      final hired = hiredCountForJobByGrade(job.id, r.skillLevel.label);
      parts.add('${r.skillLevel.label} $hired/${r.headcount}');
    }
    return parts.join(' · ');
  }

  /// 업체 — 보낸 제의 회수 (스펙 1.2). 지원 상태로 되돌리고 다시 고를 수 있게 합니다.
  /// 인맥 제안은 기술자가 낸 지원이 아니라 업체가 건 제안이므로, 회수하면
  /// 목록에서 거둡니다(지원 상태로 되돌리지 않습니다).
  bool withdrawOffer(String applicationId) {
    final application = byId(applicationId);
    if (application == null ||
        application.status != ApplicationStatus.offered) {
      return false;
    }
    if (application.fromNetwork) {
      state = state.where((a) => a.id != applicationId).toList();
      return true;
    }
    state = [
      for (final a in state)
        a.id == applicationId
            ? a.copyWith(
                status: ApplicationStatus.applied,
                clearOfferSentAt: true,
              )
            : a,
    ];
    return true;
  }

  /// 인맥에게 순차 제의 — 한 명에게만 보냅니다 (스펙 1.8).
  /// 자동 이월·만료는 없고, 업체가 [다음 순번에게]를 눌러 넘깁니다.
  JobApplication? offerToNetwork({
    required JobPostingMock job,
    required String workerName,
    required String trade,
    required String techTier,
    required String phone,
    required String gradeCode,
    int offerOrder = 1,
  }) {
    if (seatsLeftForJob(job.id) <= 0) return null;
    // 모집 마감(또는 정원 충족 자동 마감)된 공고에는 제안할 수 없습니다
    // (2026-12-19 조민2 검수 3 · 자동 마감 통일).
    if (job.status != JobPostStatus.open) return null;
    // 모집하지 않는 등급의 인맥에게는 제안하지 않습니다 (등급 불일치 — 검수 3).
    if (isGradeMismatch(job, techTier)) return null;
    if (state.any(
      (a) => a.jobId == job.id && a.workerName == workerName && a.status.isOpen,
    )) {
      return null;
    }

    final now = _clock();
    final application = JobApplication(
      id: 'app-net-${now.microsecondsSinceEpoch}',
      jobId: job.id,
      workerName: workerName,
      trade: trade,
      techTier: techTier,
      phone: phone,
      appliedAt: now,
      status: ApplicationStatus.offered,
      offerSentAt: now,
      fromNetwork: true,
      gradeCode: gradeCode,
      offerOrder: offerOrder,
    );
    state = [application, ...state];

    _ref
        .read(notificationCenterProvider)
        .emit(
          kind: AlertKind.offerReceived,
          title: '체결 요청 · ${job.siteName}',
          body: '인맥 제안 · ${job.tradeName} · 먼저 수락하면 확정됩니다',
          targetRoute: 'jobs',
          targetPath: '/jobs/my-applications?jobId=${job.id}',
          actionLabel: '체결하기',
        );
    return application;
  }

  ApplicationStatus? statusForJob(String jobId) =>
      myApplicationFor(jobId)?.status;

  JobApplication? byId(String applicationId) {
    for (final a in state) {
      if (a.id == applicationId) return a;
    }
    return null;
  }

  /// 기술자 — 지원하기.
  ///
  /// 지원하는 순간의 **공고 조건 스냅샷**을 함께 담아 둡니다 (스펙 3.1).
  /// 공고가 마감되거나 내려도 내 일감 현황에서 그때 조건을 계속 열어 볼 수 있습니다.
  /// [phone] — 지원 시 필수 정보(전화번호)를 받아 체결 뒤 상대에게 보여 줄 값.
  /// [techTier] — 지원할 때 **골라서 지원한 등급** (없으면 내 등급 이하 모집 등급 중
  /// 가장 높은 것 — 2026-12-19 팀장 지시: 자기 등급 이하로 낮춰서 지원 가능).
  /// [proposedGradeMix]·[proposalMemo] — 팀장이 희망 구성과 다르게 내는
  /// **제안 등급 구성**과 메모 (스펙 1.2, v1.10.0). 금액 차이 표시 없음.
  ApplyOutcome apply(
    JobPostingMock job, {
    String phone = '',
    String techTier = '',
    Map<String, int>? proposedGradeMix,
    String proposalMemo = '',
  }) {
    if (hasApplied(job.id)) return ApplyOutcome.alreadyApplied;
    // 근무일이 지난 공고는 받지 않습니다 (스펙 1.1 자동 마감 · 추가 검수 10).
    if (!job.isRecruitActiveOn(_clock())) return ApplyOutcome.closed;
    if (hiredCountForJob(job.id) >= job.headcount) return ApplyOutcome.full;

    final now = _clock();
    final myTier = _ref.read(workerProfileProvider).skillTier.trim();
    final tier = techTier.trim().isNotEmpty
        ? techTier.trim()
        : defaultApplyGrade(job, myTier);
    // 공고가 모집하지 않는 등급으로는 지원할 수 없습니다 (등급 불일치 — 검수 3).
    if (isGradeMismatch(job, tier)) return ApplyOutcome.gradeNotRecruited;
    // 내 등급보다 높은 등급으로는 지원할 수 없습니다 — 자기 등급 이하로만 내려서.
    if (myTier.isNotEmpty && gradeRankOf(tier) < gradeRankOf(myTier)) {
      return ApplyOutcome.gradeAboveProfile;
    }

    final application = JobApplication(
      id: 'app-${now.microsecondsSinceEpoch}',
      jobId: job.id,
      workerName: Mocks.myProfile.nickname,
      trade: job.tradeName,
      techTier: tier,
      phone: phone,
      appliedAt: now,
      status: ApplicationStatus.applied,
      snapshot: JobConditionSnapshot.fromJob(
        job,
        payMethod: payMethodOf(job),
        takenAt: now,
      ),
      proposedGradeMix: proposedGradeMix,
      proposalMemo: proposalMemo.trim(),
    );
    state = [application, ...state];

    // 업체에게 — 내 화면에서 실제로 누른 결과로만 남깁니다.
    _ref
        .read(notificationCenterProvider)
        .emit(
          kind: AlertKind.applicationReceived,
          title: '${application.workerName} 님이 지원했습니다',
          body: proposedGradeMix != null
              ? '${job.siteName} · ${job.tradeName} · 제안 등급 구성 포함'
              : '${job.siteName} · ${job.tradeName} ${job.skillLevel.label}',
          targetRoute: 'jobs',
          targetPath: '/jobs/${job.id}/applicants',
          actionLabel: '지원자 보기',
        );

    return ApplyOutcome.applied;
  }

  /// 업체 — 제안 등급 구성 **수락(컨펌)** (스펙 1.2, v1.10.0).
  ///
  /// 지원자(팀장)가 희망 구성과 다르게 제안한 구성을 업체가 보고 컨펌하면
  /// 그 구성이 계약 확정 구성(`confirmedGradeMix`)이 됩니다.
  bool confirmProposal(String applicationId) {
    final application = byId(applicationId);
    if (application == null) return false;
    final mix = application.proposedGradeMix;
    if (mix == null || application.confirmedGradeMix != null) return false;
    final now = _clock();
    state = [
      for (final a in state)
        a.id == applicationId
            ? a.copyWith(
                confirmedGradeMix: Map<String, int>.from(mix),
                proposalConfirmedAt: now,
              )
            : a,
    ];
    final job = _jobOf(application.jobId);
    _ref
        .read(notificationCenterProvider)
        .emit(
          kind: AlertKind.offerAccepted,
          title: '제안 등급 구성을 수락했습니다',
          body:
              '${job?.siteName ?? ''} · ${application.workerName} 님의 제안 구성을 확정 구성으로 컨펌했습니다',
          targetRoute: 'jobs',
          targetPath: job == null ? '' : '/jobs/${job.id}/applicants',
          actionLabel: '지원자 보기',
        );
    return true;
  }

  /// 기술자 — 지원 취소. '지원'·'제안 받음'에서만 됩니다.
  bool cancel(String applicationId) {
    final application = byId(applicationId);
    if (application == null || !application.status.isOpen) return false;
    state = state.where((a) => a.id != applicationId).toList();
    return true;
  }

  /// 업체 — 여러 명(또는 한 명)에게 **체결 제안** 보내기.
  ///
  /// 제안에는 유효 시간이 없습니다. 자리가 찰 때까지 살아 있고, 그동안 업체는
  /// 2차·3차로 더 보낼 수 있습니다. 이미 정리가 끝난 지원은 건너뜁니다.
  /// 돌려주는 값은 실제로 제안이 나간 지원들입니다.
  List<JobApplication> sendOffers(
    String jobId,
    Iterable<String> applicationIds,
  ) {
    final job = _jobOf(jobId);
    if (job == null) return const <JobApplication>[];
    if (seatsLeftForJob(jobId) <= 0) return const <JobApplication>[];
    // 모집 마감(또는 정원 충족 자동 마감)된 공고에는 제안을 보낼 수 없습니다
    // (2026-12-19 조민2 검수 3 · 자동 마감 통일).
    if (job.status != JobPostStatus.open) return const <JobApplication>[];

    final ids = applicationIds.toSet();
    final now = _clock();
    final sent = <JobApplication>[];
    final next = <JobApplication>[];
    for (final application in state) {
      final offers =
          application.jobId == jobId &&
          ids.contains(application.id) &&
          application.status == ApplicationStatus.applied &&
          // 모집하지 않는 등급은 제안 대상에서 빠집니다 (검수 3).
          !isGradeMismatch(job, application.techTier);
      final updated = offers
          ? application.copyWith(
              status: ApplicationStatus.offered,
              offerSentAt: now,
            )
          : application;
      if (offers) sent.add(updated);
      next.add(updated);
    }
    if (sent.isEmpty) return const <JobApplication>[];
    state = next;

    // 업체에게 — 보냈다는 확인 한 줄.
    _ref
        .read(notificationCenterProvider)
        .emit(
          kind: AlertKind.offerSent,
          title: '${_namesOf(sent)} 님에게 체결 제안을 보냈습니다',
          body: '${job.siteName} · 자리가 남아 있는 동안 먼저 수락한 사람이 확정됩니다',
          targetRoute: 'jobs',
          targetPath: '/jobs/${job.id}/applicants',
          actionLabel: '지원자 보기',
        );

    // 기술자에게 — 체결 요청. 누르면 내 지원 현황의 그 카드로 갑니다.
    _ref
        .read(notificationCenterProvider)
        .emit(
          kind: AlertKind.offerReceived,
          title: '체결 요청 · ${job.siteName}',
          body: '먼저 수락한 사람이 확정됩니다 · 일당 ${MoneyFormat.won(job.dailyWage)}',
          targetRoute: 'jobs',
          targetPath: '/jobs/my-applications?jobId=${job.id}',
          actionLabel: '체결하기',
        );

    return List<JobApplication>.unmodifiable(sent);
  }

  /// 기술자 — '체결하기'(YES).
  ///
  /// 누른 **그 순간** 정원을 다시 세어 판정합니다.
  /// - 자리가 남아 있으면 → 확정 + 계약 + 업체 스케줄 배치.
  /// - 이미 찼으면 → '만료'(사유 '이미 체결된 건'), 계약·배치는 만들지 않습니다.
  /// 제안을 받은 지 얼마나 지났는지는 보지 않습니다 — 12시간 뒤라도 자리가 있으면 확정입니다.
  /// 정원이 찬 뒤에도 남의 제안·지원을 함부로 내리지 않습니다(업체가 정리할 몫).
  OfferAcceptOutcome acceptOffer(String applicationId) {
    final application = byId(applicationId);
    if (application == null) return OfferAcceptOutcome.notOfferable;

    final job = _jobOf(application.jobId);
    if (job == null) return OfferAcceptOutcome.jobMissing;

    final wasOffered =
        application.status == ApplicationStatus.offered ||
        application.offerSentAt != null;
    if (!wasOffered) return OfferAcceptOutcome.notOfferable;

    if (application.status == ApplicationStatus.expired &&
        application.expireReason == ApplicationExpireReason.alreadyFilled) {
      return OfferAcceptOutcome.alreadyFilled;
    }

    // 업체가 모집을 마감했거나 정원이 차 자동 마감된 공고 — 제안도 `만료 · 모집 마감`으로
    // 정리됐으니 확정하지 않습니다 (2026-12-19 조민2 검수 3 · 자동 마감 통일).
    if (job.status != JobPostStatus.open) {
      return OfferAcceptOutcome.notOfferable;
    }

    // 판정은 오직 '누른 순간의 남은 자리' — 시간 조건은 없습니다.
    if (isGradeMismatch(job, application.techTier)) {
      // 업체가 모집하지 않는 등급으로 보낸 제안 — 확정하지 않고 제안을 살려 둡니다.
      return OfferAcceptOutcome.gradeNotRecruited;
    }
    if (hiredCountForJob(job.id) >= job.headcount ||
        (isGradeRecruited(job, application.techTier) &&
            seatsLeftForGrade(job, application.techTier) <= 0)) {
      _close(application.id, ApplicationExpireReason.alreadyFilled);

      // 기술자에게 — 먼저 찼다는 한 줄.
      _ref
          .read(notificationCenterProvider)
          .emit(
            kind: AlertKind.offerClosed,
            title: '이미 체결된 건입니다',
            body: '${job.siteName} · 자리가 먼저 찼습니다. 다른 일감을 확인해 보세요',
            targetRoute: 'jobs',
            targetPath: '/jobs/my-applications?jobId=${job.id}',
            actionLabel: '구인·구직',
          );
      return OfferAcceptOutcome.alreadyFilled;
    }

    if (application.status != ApplicationStatus.offered) {
      return OfferAcceptOutcome.notOfferable;
    }

    _confirm(application, job, byWorker: true);
    return OfferAcceptOutcome.confirmed;
  }

  /// 기술자 — 제안 거절. 업체는 다른 지원자를 보면 됩니다.
  OfferDeclineOutcome declineOffer(String applicationId) {
    final application = byId(applicationId);
    if (application == null ||
        application.status != ApplicationStatus.offered) {
      return OfferDeclineOutcome.notOfferable;
    }

    state = [
      for (final a in state)
        a.id == application.id
            ? a.copyWith(status: ApplicationStatus.rejected)
            : a,
    ];

    final job = _jobOf(application.jobId);
    _ref
        .read(notificationCenterProvider)
        .emit(
          kind: AlertKind.offerDeclined,
          title: '${application.workerName} 님이 제안을 거절했습니다',
          body: job == null
              ? '다른 지원자를 보세요'
              : '${job.siteName} · 다른 지원자에게 제안해 보세요',
          targetRoute: 'jobs',
          targetPath: job == null ? '' : '/jobs/${job.id}/applicants',
          actionLabel: '지원자 보기',
        );

    return OfferDeclineOutcome.declined;
  }

  /// 업체 — 바로 채용 (현장에서 이미 아는 사람에게는 제안 없이 확정).
  ///
  /// 지원이 '확정'이 되고, 계약이 생겨 업체 스케줄의 그 현장·날짜에 배치됩니다.
  /// 정원이 차면 남은 '지원·제안 보냄'은 그대로 두고 버튼만 닫습니다
  /// ('모집이 끝났습니다') — 남의 제안을 함부로 내리지 않고, 늦게 누른 사람에게
  /// 그 순간 '이미 체결된 건입니다'로 답합니다.
  HireOutcome hire(String applicationId, {bool allowGradeMismatch = false}) {
    final application = byId(applicationId);
    if (application == null || !application.status.isOpen) {
      return HireOutcome.notHireable;
    }
    // 인맥 제안은 기술자가 수락하기 전에는 업체가 바로 채용할 수 없습니다.
    if (application.fromNetwork &&
        application.status == ApplicationStatus.offered) {
      return HireOutcome.offerPending;
    }

    final job = _jobOf(application.jobId);
    if (job == null) return HireOutcome.jobMissing;
    // 업체가 모집을 마감했거나 정원이 차 자동 마감된 공고 — 남은 지원은 만료·모집 마감으로
    // 정리되고 채용하지 않습니다 (2026-12-19 조민2 검수 3 · 자동 마감 통일).
    if (job.status != JobPostStatus.open) return HireOutcome.jobClosed;
    if (hiredCountForJob(job.id) >= job.headcount) return HireOutcome.full;
    // 모집하지 않는 등급의 지원자 — 화면이 확인 경고를 띄운 뒤
    // allowGradeMismatch로 다시 부릅니다 (2026-12-19 조민2 검수 8 팀장 확정).
    final mismatch = isHireGradeMismatch(job, application.techTier);
    if (mismatch && !allowGradeMismatch) {
      return HireOutcome.gradeNotRecruited;
    }
    if (!mismatch &&
        isGradeRecruited(job, application.techTier) &&
        seatsLeftForGrade(job, application.techTier) <= 0) {
      return HireOutcome.gradeFull;
    }

    _confirm(application, job, byWorker: false);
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
    _ref
        .read(notificationCenterProvider)
        .emit(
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

  /// 확정 한 길 — [hire]와 [acceptOffer]가 같이 씁니다.
  ///
  /// 지원을 '확정'으로 올리고 계약을 만들어 현장에 배치합니다.
  /// [byWorker]면 기술자가 수락한 것이라 업체에게도 알림을 남깁니다.
  void _confirm(
    JobApplication application,
    JobPostingMock job, {
    required bool byWorker,
  }) {
    state = [
      for (final a in state)
        a.id == application.id
            ? a.copyWith(status: ApplicationStatus.hired)
            : a,
    ];

    // 계약 — 업체 스케줄의 현장에 그 기술자를 배치합니다.
    final grades = job.effectiveGradeRequirements;
    final isPool = job.recruitGrades.isNotEmpty;
    int headcountOf(SkillLevel level) {
      if (isPool) {
        // 복수 등급 공개 모집 — 등급별 정원이 없어서, 실제로 채용한 등급에
        // 총 모집 인원을 둡니다 (예: 기공·준공 · 1명에서 준공 채용 → 준공 1명).
        return level.label == application.techTier ? job.headcount : 0;
      }
      return grades
          .where((g) => g.skillLevel == level)
          .fold<int>(0, (sum, g) => sum + g.headcount);
    }

    final siteId = _ref
        .read(employerSitesProvider.notifier)
        .ensureSiteForHire(
          siteName: job.siteName,
          startDate: job.workStartDate,
          endDate: job.workEndDate,
          trade: job.tradeName,
          senior: headcountOf(SkillLevel.senior),
          mid: headcountOf(SkillLevel.mid),
          junior: headcountOf(SkillLevel.junior),
        );

    // 등급별 일당은 정산 기준 — 지원자가 골라 지원한 등급에 맞는 일당을 씁니다.
    final gradeReq = grades
        .where((g) => g.skillLevel.label == application.techTier)
        .firstOrNull;
    final contractDailyWage = gradeReq != null && gradeReq.dailyWageWon > 0
        ? gradeReq.dailyWageWon
        : job.dailyWage;
    final contractTrade = application.trade.isNotEmpty
        ? application.trade
        : job.tradeName;

    // 확정 등급 구성 (스펙 1.2, v1.10.0): 업체가 컨펌한 제안 구성이 있으면 그것,
    // 없으면 공고의 희망 구성. 이 구성이 그대로 계약 확정 구성이 됩니다.
    final desiredMix = <String, int>{
      for (final g in grades)
        if (g.headcount > 0) g.skillLevel.label: g.headcount,
    };
    // 희망 등급과 다른 등급을 확인 후 채용한 경우에는 계약 등급 구성을
    // 실제 채용한 사람의 등급으로 적습니다 (희망 구성이 계약서에 남지 않게).
    // 복수 등급 공개 모집도 실제로 골라 채용된 등급으로 적습니다.
    final mismatchHire = isHireGradeMismatch(job, application.techTier);
    final isTeamContract = job.recruitAsTeam;
    final gradeMix =
        application.confirmedGradeMix ??
        (mismatchHire
            ? <String, int>{application.techTier: 1}
            : (isPool
                  ? <String, int>{
                      application.techTier: isTeamContract
                          ? job.headcount
                          : 1,
                    }
                  : (desiredMix.isEmpty
                        ? <String, int>{application.techTier: 1}
                        : desiredMix)));

    _ref
        .read(contractsProvider.notifier)
        .add(
          ContractMock(
            id: 'contract-${application.id}',
            jobId: job.id,
            siteId: siteId,
            workerName: application.workerName,
            workerPhone: application.phone,
            trade: contractTrade,
            techTier: application.techTier,
            startDate: job.workStartDate,
            endDate: job.workEndDate,
            dailyWage: contractDailyWage,
            employerName: job.employer.nickname,
            employerPhone: job.employerPhone,
            payMethod: payMethodOf(job),
            // 체결 당시 조건 스냅샷 — 공고가 마감돼도 내 일감 현황에서 계속 봅니다.
            snapshot: JobConditionSnapshot.fromJob(
              job,
              payMethod: payMethodOf(job),
              takenAt: DateTime.now(),
            ),
            contractType: isTeamContract
                ? ContractType.team
                : ContractType.personal,
            teamLeaderName: isTeamContract ? application.workerName : '',
            teamGradeHeadcounts: isTeamContract
                ? gradeMix
                : const <String, int>{},
            // 계약 문서 한 장 (스펙 1.2) — 일당으로 시작하고 양쪽 확인으로 잠깁니다.
            contractMethod: ContractMethod.daily,
            gradeComposition: gradeMix,
          ),
        );

    // 정원이 찼으면 공고는 자동 마감 (스펙 1.1) — `closeJob`과 똑같이
    // 남은 미확정 지원·제안을 `만료 · 모집 마감`으로 조용히 정리합니다
    // (2026-12-19 팀장 확정 — 정원 충족 자동 마감 통일).
    if (hiredCountForJob(job.id) >= job.headcount) {
      _ref.read(jobBoardJobsProvider.notifier).fillJob(job.id);
      // onJobClosed가 비어 있는 테스트 주입에서도 똑같이 정리되도록 직접 한 번 더.
      expireOpenForJob(job.id);
    }

    // 기술자에게 — 채용 확정 한 줄.
    _ref
        .read(notificationCenterProvider)
        .emit(
          kind: AlertKind.applicationHired,
          title: '${job.siteName} 채용이 확정되었습니다',
          body:
              '${job.employer.nickname} · ${_md(job.workStartDate)} 시작 · '
              '일당 ${MoneyFormat.won(job.dailyWage)}',
          targetRoute: 'jobs',
          targetPath: '/jobs/my-applications?jobId=${job.id}',
          actionLabel: '구인·구직',
        );

    // 업체에게 — 기술자가 먼저 수락했다는 한 줄. (업체가 직접 채용하면 필요 없음)
    if (byWorker) {
      _ref
          .read(notificationCenterProvider)
          .emit(
            kind: AlertKind.offerAccepted,
            title: '${application.workerName} 님이 수락했습니다 · 채용 확정',
            body: '${job.siteName} · 계약과 스케줄에 올렸습니다',
            targetRoute: 'jobs',
            targetPath: '/jobs/${job.id}/applicants',
            actionLabel: '지원자 보기',
          );
    }
  }

  void _close(String applicationId, ApplicationExpireReason reason) {
    state = [
      for (final a in state)
        a.id == applicationId
            ? a.copyWith(
                status: ApplicationStatus.expired,
                expireReason: reason,
              )
            : a,
    ];
  }

  /// 업체가 공고 모집을 마감하면(`closeJob`) 그 공고의 **미확정 지원을 모두**
  /// `만료 · 모집 마감`으로 정리합니다 (2026-12-19 조민2 검수 3 — 분당 아파트 도배
  /// 이현우·오세영 사례).
  ///
  /// - 대상은 아직 끝나지 않은 지원(`지원`·`제안 보냄`) 전부 — 인맥 제안 포함
  /// - 확정(`hired`)·거절(`rejected`)·이미 만료된 건은 그대로 둡니다
  /// - 마감은 조용히 정리합니다 — 지원자에게 별도 알림을 보내지 않습니다
  int expireOpenForJob(
    String jobId, {
    ApplicationExpireReason reason = ApplicationExpireReason.headcountFilled,
  }) {
    final ids = state
        .where((a) => a.jobId == jobId && a.status.isOpen)
        .map((a) => a.id)
        .toSet();
    if (ids.isEmpty) return 0;
    state = [
      for (final a in state)
        ids.contains(a.id)
            ? a.copyWith(status: ApplicationStatus.expired, expireReason: reason)
            : a,
    ];
    return ids.length;
  }

  /// 저장값·초기 시드 정리 — 마감(`closed`)·정원 충족(`filled`)·근무일이 지난 공고,
  /// 그리고 이미 정원을 다 채운 공고의 미확정 지원·제안을 `만료 · 모집 마감`으로
  /// 맞춥니다 (2026-12-19 팀장 확정 — 자동 마감 통일 + 시드 정리).
  ///
  /// - 정원을 다 채웠는데 아직 `open`인 공고는 `filled`로 닫습니다
  /// - 확정·거절·이미 만료된 지원은 건드리지 않습니다
  /// - 조용히 정리합니다 — 별도 알림을 보내지 않습니다
  int normalizeInactiveJobs() {
    final today = DateTime.now();
    final jobsNotifier = _ref.read(jobBoardJobsProvider.notifier);
    var expired = 0;
    for (final job in List<JobPostingMock>.from(_ref.read(jobBoardJobsProvider))) {
      final full = job.headcount > 0 && hiredCountForJob(job.id) >= job.headcount;
      final inactive =
          job.status == JobPostStatus.closed ||
          job.status == JobPostStatus.filled ||
          job.isPastOn(today);
      if (!inactive && !full) continue;
      if (full && job.status == JobPostStatus.open) {
        jobsNotifier.update(job.copyWith(status: JobPostStatus.filled));
      }
      expired += expireOpenForJob(job.id);
    }
    return expired;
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

/// 채용으로 맺어진 목업 계약 — 업체 스케줄의 배치 명단과 기술자 '내 스케줄'이
/// **같은 이 목록**을 봅니다. (기술자 출역 한 줄은 계약에서 만들어집니다)
///
/// 입금 확인도 여기서 바뀝니다. 기술자가 그 날 [입금 확인]을 누르면 계약의
/// 그 날짜에 확인 시각이 적히고, 출역 막대(점→체크)와 이번 달 합계가 따라 바뀝니다.
///
/// ★ **Supabase 로 옮길 때 이 클래스만** `contracts`·`contract_days` 조회와
///   갱신으로 바꾸면 됩니다. 화면은 [contractsProvider] 하나만 봅니다.
class ContractsNotifier extends StateNotifier<List<ContractMock>> {
  ContractsNotifier(this._ref, {bool persist = true})
    // ignore: prefer_initializing_formals — named 파라미터는 밑줄 이름을 못 씁니다
    : _persist = persist,
      super(
        List<ContractMock>.from([
          ...Mocks.contracts,
          ...Mocks.employerPlacements,
        ]),
      ) {
    if (_persist) {
      addListener((_) => _saveSoon());
      _hydrate();
    }
  }

  /// 화면이 쓰는 다른 창구들(현장 이름·알림)을 읽기 위한 ref.
  final Ref _ref;

  /// 이 기기에 남기는가 (새로고침 유지 — 추가 검수 8)
  final bool _persist;
  bool _hydrated = false;
  bool _dirtyBeforeHydrate = false;

  Future<void> _hydrate() async {
    final raw = await OkLocalStore.read(OkLocalStore.contractsKey);
    if (!mounted) return;
    if (raw is List && raw.isNotEmpty) {
      final restored = <ContractMock>[
        for (final row in raw)
          if (OkLocalCodec.contractFromJson(row) case final ContractMock c) c,
      ];
      if (restored.isNotEmpty) {
        // 기기에 남은 목업 배치 계약의 업체명을 새 목업과 맞춥니다 (2026-12-19 검수 2).
        // site-2 배치 계약에 현장명(분당 정자 오피스)이 업체명으로 저장돼 있던 것을
        // 내 회사명(봉담 인테리어)으로 이관합니다. 사용자가 만든 계약은 그대로입니다.
        final freshById = {for (final c in Mocks.employerPlacements) c.id: c};
        state = [
          for (final c in restored)
            if (freshById[c.id] case final fresh?)
              c.copyWith(
                employerName: fresh.employerName,
                employerPhone: fresh.employerPhone,
              )
            else
              c,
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
    OkLocalStore.write(OkLocalStore.contractsKey, [
      for (final c in state) OkLocalCodec.contractToJson(c),
    ]);
  }

  List<ContractMock> forSite(String siteId) =>
      List<ContractMock>.unmodifiable(state.where((c) => c.siteId == siteId));

  ContractMock? byId(String contractId) {
    for (final contract in state) {
      if (contract.id == contractId) return contract;
    }
    return null;
  }

  void update(ContractMock contract) {
    state = [for (final c in state) c.id == contract.id ? contract : c];
  }

  /// 업체 [미출역] / [미출역 정정] (스펙 1.3)
  void setNoShow(String contractId, bool value) {
    final contract = byId(contractId);
    if (contract == null) return;
    update(contract.copyWith(noShow: value));
  }

  /// 업체 [입금 완료] — 데이터·알림만 쌓고 최종 완료는 기술자 확인 (스펙 1.4)
  ///
  /// 검증(구름이 검수 6): 이미 표시한 계약·작업 종료일 전·0품만 있는 계약은
  /// 표시하지 않고 까닭을 돌려줍니다. 화면은 이 값으로 안내만 합니다.
  PaymentMarkOutcome markPaymentSent(
    String contractId,
    String method, {
    DateTime? at,
  }) {
    final contract = byId(contractId);
    if (contract == null) return PaymentMarkOutcome.notFound;
    if (contract.paymentSent) return PaymentMarkOutcome.alreadySent;

    final now = at ?? DateTime.now();
    // 정산 대상(0품 제외)이 하나도 없으면 표시하지 않습니다.
    if (contract.payableDays.isEmpty) return PaymentMarkOutcome.noPayableDays;

    update(contract.copyWith(paymentSentMethod: method, paymentSentAt: now));
    return PaymentMarkOutcome.sent;
  }

  void add(ContractMock contract) {
    state = [contract, ...state.where((c) => c.id != contract.id)];
  }

  // ── 추가 계약(2차·3차…) — 잠긴 원 계약을 풀지 않고 새 차수 얹기 (스펙 1.3) ──

  /// 원 계약(최상위 root) — 추가 계약이면 [parentContractId]를 따라 올라갑니다.
  ContractMock? rootOf(String contractId) {
    var current = byId(contractId);
    if (current == null) return null;
    var guard = 0;
    while (current!.parentContractId != null &&
        current.parentContractId!.isNotEmpty &&
        guard < 100) {
      final parent = byId(current.parentContractId!);
      if (parent == null) break;
      current = parent;
      guard++;
    }
    return current;
  }

  /// 같은 현장·상대방 아래 이어진 계약 한 줄기 — 원 계약(1차) + 추가 계약(2차·3차…).
  /// 차수 순으로 돌려줍니다.
  List<ContractMock> familyOf(String contractId) {
    final root = rootOf(contractId);
    if (root == null) return const <ContractMock>[];
    final rows =
        state
            .where((c) => c.id == root.id || c.parentContractId == root.id)
            .toList()
          ..sort((a, b) => a.contractRound.compareTo(b.contractRound));
    return List<ContractMock>.unmodifiable(rows);
  }

  /// 다음에 만들 추가 계약 차수 — 이미 2차가 있으면 3차, 4차… (무한 반복)
  int nextRoundFor(String contractId) {
    final family = familyOf(contractId);
    var max = 1;
    for (final c in family) {
      if (c.contractRound > max) max = c.contractRound;
    }
    return max + 1;
  }

  /// 잠긴 계약을 풀지 않고 **추가 계약(2차·3차…)**을 새로 만듭니다.
  ///
  /// - 원 계약과 같은 현장·상대방(업체·워커·현장·공종) 아래 별도 계약으로 생깁니다.
  /// - 문서는 확정 대기(양쪽 확인 전)로 시작해, 기존 계약과 똑같이 확인·잠금·
  ///   달력·정산 흐름을 탑니다.
  /// - [parentContractId]를 원 계약(최상위 root)에 붙이고 `contractRound`를 다음
  ///   차수로 찍습니다.
  ContractMock? addAdditionalContract(
    String parentContractId, {
    required ContractMethod method,
    required DateTime startDate,
    required DateTime endDate,
    required int dailyWage,
    double poom = 1.0,
    double? contractPoom,
    int? contractAmount,
    String payMethod = '',
    String memo = '',
    Map<String, int>? gradeComposition,
  }) {
    final root = rootOf(parentContractId);
    if (root == null) return null;
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    if (end.isBefore(start)) return null;
    if (dailyWage <= 0) return null;

    final round = nextRoundFor(parentContractId);
    var id = 'contract-${root.id}-r$round';
    var suffix = 1;
    while (byId(id) != null) {
      id = 'contract-${root.id}-r$round-${suffix++}';
    }
    final resolvedPayMethod = payMethod.trim().isNotEmpty
        ? payMethod.trim()
        : (root.payMethod.trim().isNotEmpty ? root.payMethod : '당일');
    final next = ContractMock(
      id: id,
      jobId: root.jobId,
      siteId: root.siteId,
      workerName: root.workerName,
      workerPhone: root.workerPhone,
      trade: root.trade,
      techTier: root.techTier,
      startDate: start,
      endDate: end,
      dailyWage: dailyWage,
      employerName: root.employerName,
      employerPhone: root.employerPhone,
      payMethod: resolvedPayMethod,
      snapshot: root.snapshot,
      // 추가 계약은 개인 계약으로 다룹니다(팀 계약의 등급별 인원수는 복제하지 않음).
      contractType: ContractType.personal,
      teamLeaderName: root.teamLeaderName,
      employerConfirmedAt: null,
      workerConfirmedAt: null,
      contractMethod: method,
      gradeComposition:
          gradeComposition ??
          (root.effectiveGradeComposition.isNotEmpty
              ? root.effectiveGradeComposition
              : (root.techTier.isNotEmpty
                    ? <String, int>{root.techTier: 1}
                    : const <String, int>{})),
      contractPoom: contractPoom,
      contractAmount: contractAmount,
      contractMemo: memo.trim(),
      poom: poom,
      parentContractId: root.id,
      contractRound: round,
    );
    add(next);
    _ref
        .read(notificationCenterProvider)
        .emit(
          kind: AlertKind.system,
          title: '추가 계약($round차)이 생성되었습니다',
          body:
              '${root.trade.isNotEmpty ? root.trade : '현장'} · 원 계약은 그대로 두고 '
              '새 차수 계약을 양쪽 확인으로 잠급니다',
          targetRoute: 'jobs',
          actionLabel: '계약 보기',
          audience: AlertAudience.both,
        );
    return next;
  }

  // ── 계약 방식·최종 확정 문서 한 장 (스펙 1.2, v1.10.0) ──────────────

  /// 계약 문서 한 장의 내용을 고칩니다 — 계약 방식(일당/도급 총 품수/도급 총 금액/
  /// 현장 방문 견적 확정)·총 품수·총 금액·등급 구성·메모.
  /// **양쪽 확인으로 잠긴 문서는 고칠 수 없습니다** (DB `contracts_guard_lock`).
  ContractDocumentOutcome updateContractDocument(
    String contractId, {
    ContractMethod? method,
    double? contractPoom,
    int? contractAmount,
    String? memo,
    Map<String, int>? gradeComposition,
  }) {
    final contract = byId(contractId);
    if (contract == null) return ContractDocumentOutcome.notFound;
    if (contract.isDocumentLocked) return ContractDocumentOutcome.locked;
    final next = contract.copyWith(
      contractMethod: method,
      contractPoom: contractPoom,
      contractAmount: contractAmount,
      contractMemo: memo,
      gradeComposition: gradeComposition,
    );
    update(next);
    return ContractDocumentOutcome.saved;
  }

  /// 계약 문서 확인 버튼 — 업체 또는 기술자 한쪽이 누른 시각을 남깁니다.
  /// 양쪽 확인 시각이 모두 찍히면 그 순간 문서가 잠깁니다 (스펙 1.2 “양쪽 확인 시 잠금”).
  ContractDocumentOutcome confirmContractDocument(
    String contractId, {
    required bool byEmployer,
    DateTime? at,
  }) {
    final contract = byId(contractId);
    if (contract == null) return ContractDocumentOutcome.notFound;
    if (contract.isDocumentLocked) return ContractDocumentOutcome.locked;
    final now = at ?? DateTime.now();
    if (byEmployer) {
      if (contract.employerConfirmedAt != null) {
        return ContractDocumentOutcome.unchanged;
      }
      update(contract.copyWith(employerConfirmedAt: now));
    } else {
      if (contract.workerConfirmedAt != null) {
        return ContractDocumentOutcome.unchanged;
      }
      update(contract.copyWith(workerConfirmedAt: now));
    }
    final after = byId(contractId);
    if (after != null && after.isDocumentLocked) {
      _ref
          .read(notificationCenterProvider)
          .emit(
            kind: AlertKind.system,
            title: '계약 확정 문서가 잠겼습니다',
            body: '${after.trade} · 양쪽 확인 완료 — 계약 방식·금액·품수를 더 고칠 수 없습니다',
            targetRoute: 'schedule',
            actionLabel: '보기',
            audience: AlertAudience.both,
          );
    }
    return ContractDocumentOutcome.saved;
  }

  /// 기술자 — 그 계약의 그 날 입금 확인.
  ///
  /// 이미 확인한 날이면 아무 일도 없습니다(되돌리는 자리는 두지 않았습니다).
  /// 확인하면 그 현장의 업체에게 한 줄 남깁니다.
  bool confirmPaid(String contractId, DateTime day) {
    final contract = byId(contractId);
    if (contract == null) return false;
    if (contract.isPaidOn(day)) return false;

    final d = DateTime(day.year, day.month, day.day);
    final now = DateTime.now();

    state = [
      for (final c in state)
        c.id == contractId
            ? c.copyWith(
                paidConfirmedAt: <DateTime, DateTime>{
                  ...c.paidConfirmedAt,
                  d: now,
                },
              )
            : c,
    ];

    final site = _siteOf(contract.siteId);
    _ref
        .read(notificationCenterProvider)
        .emit(
          id: 'payment-confirmed-$contractId-${d.year}${d.month}${d.day}',
          kind: AlertKind.paymentConfirm,
          title: '${site?.siteName ?? contract.trade} 입금 확인 완료',
          body: '${contract.workerName} 님이 ${_md(d)} 입금을 확인했습니다',
          targetRoute: 'schedule',
          actionLabel: '스케줄 보기',
          // 업체가 보는 알림 — 기술자가 확인했다는 소식
          audience: AlertAudience.order,
        );

    return true;
  }

  /// 기술자 — **계약 한 건의 입금 확인 전부** (내 일감 현황의 [입금 확인]).
  ///
  /// 날짜별로 하나씩 누르지 않고, 아직 확인 안 된 정산 날(0품 제외)을 모두 채웁니다.
  /// 작업 종료일 전에는 규칙상 누를 수 없으므로 [confirmable]로 막아 둡니다 (스펙 1.4).
  bool confirmPaymentAll(String contractId, {DateTime? at}) {
    final contract = byId(contractId);
    if (contract == null) return false;
    if (!contract.settlementOn(at ?? DateTime.now()).canConfirm) return false;
    final unpaid = contract.unpaidDays;
    if (unpaid.isEmpty) return false;

    final now = at ?? DateTime.now();
    state = [
      for (final c in state)
        c.id == contractId
            ? c.copyWith(
                paidConfirmedAt: <DateTime, DateTime>{
                  ...c.paidConfirmedAt,
                  for (final day in unpaid) day: now,
                },
              )
            : c,
    ];

    final site = _siteOf(contract.siteId);
    _ref
        .read(notificationCenterProvider)
        .emit(
          id: 'payment-confirmed-all-$contractId-${now.millisecondsSinceEpoch}',
          kind: AlertKind.paymentConfirm,
          title: '${site?.siteName ?? contract.trade} 입금 확인 완료',
          body: '${contract.workerName} 님이 ${unpaid.length}일치 입금을 확인했습니다',
          targetRoute: 'schedule',
          actionLabel: '스케줄 보기',
          // 업체가 보는 알림 — 기술자가 확인했다는 소식
          audience: AlertAudience.order,
        );

    return true;
  }

  /// 업체 — '입금 확인 요청'. 그 현장 계약에 요청 시각을 남겨
  /// 기술자 날짜 카드에 '업체 요청'으로 보입니다. (금액·날짜는 바뀌지 않습니다)
  void markPaymentRequested(String siteId, {DateTime? at}) {
    final now = at ?? DateTime.now();
    state = [
      for (final c in state)
        c.siteId == siteId ? c.copyWith(paymentRequestedAt: now) : c,
    ];
  }

  // ── 스펙 1.4 (2026-12-18): 최종 확인 · 3일 자동 확정 · 미입금 이의 제기 3일 유예 ──

  /// 한쪽만 확인하고 상대가 **3일 무응답**인 계약을 자동 확정합니다 (스펙 1.4).
  ///
  /// 업체가 [입금 완료]를 표시한 뒤 기술자가 3일 동안 확인하지 않으면,
  /// 남은 정산 날을 자동으로 확인 처리하고 `autoConfirmedAt`을 남깁니다.
  /// 돌려주는 값: 이번에 자동 확정된 계약 수
  int autoConfirmDue({DateTime? at}) {
    final now = at ?? DateTime.now();
    var count = 0;
    final next = <ContractMock>[];
    for (final contract in state) {
      final due = contract.settlementAutoConfirmAt;
      final waiting =
          contract.paymentSent &&
          contract.payableDays.isNotEmpty &&
          contract.unpaidDays.isNotEmpty;
      if (!waiting || due == null || due.isAfter(now)) {
        next.add(contract);
        continue;
      }
      count++;
      next.add(
        contract.copyWith(
          paidConfirmedAt: <DateTime, DateTime>{
            ...contract.paidConfirmedAt,
            for (final day in contract.unpaidDays) day: now,
          },
          autoConfirmedAt: now,
        ),
      );
    }
    if (count == 0) return 0;
    state = next;
    _ref
        .read(notificationCenterProvider.notifier)
        .emit(
          kind: AlertKind.paymentConfirm,
          title: '무응답 자동 확정 $count건',
          body:
              '상대가 3일 동안 확인하지 않아 자동 확정했습니다. '
              '실제 미입금이면 미입금 이의 제기를 할 수 있습니다.',
          targetRoute: 'schedule',
          actionLabel: '보기',
          audience: AlertAudience.both,
        );
    return count;
  }

  /// 기술자·팀장 — **미입금 이의 제기** (스펙 1.4).
  ///
  /// 누른다고 바로 `미지불`이 되지 않습니다. 업체에게만 알림이 가고
  /// **3일 유예**가 시작됩니다. 유예가 지나도 미확인이면 그때 `미지불`입니다.
  UnpaidClaimOutcome claimUnpaid(String contractId, {DateTime? at}) {
    final contract = byId(contractId);
    if (contract == null) return UnpaidClaimOutcome.notFound;
    final now = at ?? DateTime.now();
    if (contract.payableDays.isEmpty || contract.unpaidDays.isEmpty) {
      return UnpaidClaimOutcome.resolvedClaim;
    }
    final today = DateTime(now.year, now.month, now.day);
    if (!today.isAfter(contract.payDueDate)) {
      return UnpaidClaimOutcome.notDue;
    }
    if (contract.unpaidClaimAt != null) {
      return UnpaidClaimOutcome.alreadyClaimed;
    }

    update(contract.copyWith(unpaidClaimAt: now));

    final site = _siteOf(contract.siteId);
    _ref
        .read(notificationCenterProvider.notifier)
        .emit(
          id: 'unpaid-claim-$contractId',
          kind: AlertKind.paymentConfirm,
          title: '${site?.siteName ?? contract.trade} 미입금 이의 제기',
          body:
              '${contract.workerName} 님이 미입금 이의를 제기했습니다 · '
              '3일 유예 (${_md(now.add(kUnpaidClaimGrace))}까지 전화로 해결)',
          targetRoute: 'schedule',
          actionLabel: '스케줄 보기',
          // 업체에게만 갑니다 — 유예 동안 전화로 풀 기회를 줍니다.
          audience: AlertAudience.order,
        );
    return UnpaidClaimOutcome.claimed;
  }

  /// 유예 중 이의 철회 — 표시 없이 원래대로 돌아갑니다 (스펙 1.4).
  UnpaidClaimOutcome withdrawUnpaidClaim(String contractId, {DateTime? at}) {
    final contract = byId(contractId);
    if (contract == null) return UnpaidClaimOutcome.notFound;
    final now = at ?? DateTime.now();
    if (contract.unpaidClaimAt == null) return UnpaidClaimOutcome.noClaim;
    if (contract.unpaidClaimStateOn(now) == UnpaidClaimState.confirmed) {
      return UnpaidClaimOutcome.graceOver;
    }
    update(contract.copyWith(clearUnpaidClaim: true));

    final site = _siteOf(contract.siteId);
    _ref
        .read(notificationCenterProvider.notifier)
        .emit(
          id: 'unpaid-claim-withdraw-$contractId',
          kind: AlertKind.paymentConfirm,
          title: '${site?.siteName ?? contract.trade} 이의 철회',
          body: '${contract.workerName} 님이 미입금 이의를 철회했습니다',
          targetRoute: 'schedule',
          actionLabel: '스케줄 보기',
          audience: AlertAudience.order,
        );
    return UnpaidClaimOutcome.withdrawn;
  }

  /// 계약 기간 변경 (스펙 1.3) — **줄어들면 통보, 늘어나면 상대 수락**.
  ///
  /// 단축은 즉시 반영하고 알림만 남깁니다(단가 자동 조정 안내).
  /// 연장은 수락 대기 한 줄만 만들고, 수락([acceptChange]) 때 종료일이 바뀝니다.
  ContractPeriodOutcome changeEndDate(
    String contractId,
    DateTime newEnd, {
    DateTime? at,
    String byLabel = '업체',
  }) {
    final contract = byId(contractId);
    if (contract == null) return ContractPeriodOutcome.notFound;
    final now = at ?? DateTime.now();
    if (contract.lockedAt(now)) return ContractPeriodOutcome.locked;

    final target = DateTime(newEnd.year, newEnd.month, newEnd.day);
    final current = DateTime(
      contract.endDate.year,
      contract.endDate.month,
      contract.endDate.day,
    );
    if (target == current) return ContractPeriodOutcome.unchanged;
    if (target.isBefore(
      DateTime(
        contract.startDate.year,
        contract.startDate.month,
        contract.startDate.day,
      ),
    )) {
      return ContractPeriodOutcome.invalidRange;
    }

    final kind = periodChangeKind(current, target);
    final changes = _ref.read(contractChangeProvider.notifier);
    final scope = '${contract.workerName} · 계약 기간';
    final before = _md(current);
    final after = _md(target);

    if (kind == ContractChangeKind.periodExtend) {
      changes.requestAccept(
        contractId: contract.id,
        siteId: contract.siteId,
        scopeLabel: scope,
        kind: kind,
        before: before,
        after: after,
        byLabel: byLabel,
        targetDate: target,
      );
      return ContractPeriodOutcome.pendingAccept;
    }

    update(contract.copyWith(endDate: target));
    changes.logNotify(
      contractId: contract.id,
      siteId: contract.siteId,
      scopeLabel: scope,
      kind: kind,
      before: before,
      after: after,
      byLabel: byLabel,
      title: '계약 기간이 ${before}→${after}로 줄었습니다 (단가 자동 조정)',
    );
    return ContractPeriodOutcome.shortened;
  }

  /// 상대 수락 — 늘어나는 변경을 계약에 반영하고 수락으로 표시합니다.
  bool acceptChange(String changeId, {DateTime? at}) {
    final changes = _ref.read(contractChangeProvider.notifier);
    final change = changes.byId(changeId);
    if (change == null || !change.isWaiting) return false;
    final now = at ?? DateTime.now();
    final target = change.targetDate;
    if (change.kind == ContractChangeKind.periodExtend && target != null) {
      final contract = byId(change.contractId);
      if (contract == null || contract.lockedAt(now)) return false;
      update(contract.copyWith(endDate: target));
    }
    return changes.accept(changeId);
  }

  /// 상대 거절 — 계약 값은 그대로 두고 기록만 남깁니다.
  bool declineChange(String changeId) =>
      _ref.read(contractChangeProvider.notifier).decline(changeId);

  EmployerSiteMock? _siteOf(String siteId) {
    for (final site in _ref.read(employerSitesProvider).sites) {
      if (site.id == siteId) return site;
    }
    return null;
  }
}

final contractsProvider =
    StateNotifierProvider<ContractsNotifier, List<ContractMock>>(
      (ref) => ContractsNotifier(ref),
    );

/// [입금 완료] 표시 결과 — 화면은 이 값으로 안내 문구만 고릅니다.
enum PaymentMarkOutcome {
  sent,
  alreadySent,

  /// 0품(휴무·우천)만 있어 정산 대상이 없습니다.
  noPayableDays,
  notFound,
}

/// 미입금 이의 제기 결과 (스펙 1.4)
enum UnpaidClaimOutcome {
  /// 이의를 접수했습니다 — 업체 알림 + 3일 유예 시작(미지불 표시 아직 없음)
  claimed,
  withdrawn,

  /// 아직 지급 기한이 지나지 않았습니다.
  notDue,

  /// 이미 이의를 제기했습니다.
  alreadyClaimed,

  /// 3일 유예가 지나 미지불로 확정된 건입니다.
  graceOver,

  /// 이의 제기가 없는 건입니다.
  noClaim,

  /// 이미 입금 확인이 끝났거나 정산 대상 날이 없습니다.
  resolvedClaim,
  notFound,
}

/// 계약 확정 문서 조작 결과 (스펙 1.2)
enum ContractDocumentOutcome {
  saved,
  unchanged,

  /// 양쪽 확인으로 잠긴 문서 — 방식·금액·품수를 고칠 수 없습니다.
  locked,
  notFound,
}

/// 계약 기간 변경 결과 (스펙 1.3 — 줄어들면 통보, 늘어나면 수락)
enum ContractPeriodOutcome {
  /// 단축 — 바로 반영하고 통보만 했습니다.
  shortened,

  /// 연장 — 상대 수락 대기 한 줄을 만들었습니다(계약 값은 그대로).
  pendingAccept,
  unchanged,
  invalidRange,

  /// 정산이 확정(잠금)된 계약은 기간을 고칠 수 없습니다.
  locked,
  notFound,
}
