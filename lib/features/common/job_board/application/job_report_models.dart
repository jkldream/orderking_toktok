/// 신고 접수함 — 공고 `⋯ > 신고` (허위/스팸/금전요구 3종, 스펙 1.1)
///
/// 처리 흐름(스펙 2.4.2): 관리자 신고 목록 탭에서 운영자가
/// `[공고 내리기]`(숨김) / `[문제없음]` 두 버튼 중 하나로 처리합니다.
/// 숨김 처리하면 공고가 `is_hidden`이 되고 작성자에게 알림이 갑니다.
///
/// (스키마 후보: `job_reports` — reason 허위/스팸/금전요구, status 접수/숨김/문제없음,
///  reporter_id, handled_by·handled_at)
enum JobReportStatus {
  received('접수'),
  hidden('숨김'),
  noIssue('문제없음');

  const JobReportStatus(this.label);

  final String label;
}

class JobReport {
  const JobReport({
    required this.id,
    required this.jobId,
    required this.jobTitle,
    required this.reason,
    required this.reportedAt,
    this.detail = '',
    this.status = JobReportStatus.received,
    this.handledAt,
  });

  final String id;
  final String jobId;
  final String jobTitle;

  /// 신고 사유 — 허위 / 스팸 / 금전요구
  final String reason;

  /// 상세 사유 — 신고자가 직접 적은 내용 (선택, 비어 있을 수 있음)
  final String detail;

  final DateTime reportedAt;
  final JobReportStatus status;
  final DateTime? handledAt;

  bool get isPending => status == JobReportStatus.received;

  JobReport copyWith({JobReportStatus? status, DateTime? handledAt}) =>
      JobReport(
        id: id,
        jobId: jobId,
        jobTitle: jobTitle,
        reason: reason,
        detail: detail,
        reportedAt: reportedAt,
        status: status ?? this.status,
        handledAt: handledAt ?? this.handledAt,
      );
}
