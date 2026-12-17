import 'package:flutter/foundation.dart';

/// 알림을 **누가 보는가** — 업체 모드·기술자 모드에서 서로의 알림이 섞이지 않게.
///
/// 한 기기 목업이라 업체·기술자 화면이 같은 알림 창구를 쓰지만, 알림의 **주인**은
/// 한쪽입니다. 전에는 업체가 제안을 보내면 기술자용 '체결 요청'이 업체 알림함에도
/// 같이 떠서 섮였습니다(구름이 추가 검수 12).
enum AlertAudience {
  order('업체'),
  worker('기술자'),
  both('공통');

  const AlertAudience(this.label);

  final String label;
}

/// 알림 종류 — 아이콘과 '누르면 갈 화면'이 종류마다 다릅니다.
///
/// DB로 옮길 때 `notifications.kind` 컬럼 값이 됩니다.
/// (team_invite / hire_offer / application_received / application_hired /
///  application_rejected / offer_sent / offer_received / offer_accepted /
///  offer_declined / offer_closed / payment_confirm / settlement_confirm / system)
enum AlertKind {
  teamInvite,
  hireOffer,

  /// 업체에게 — 내 공고에 지원이 들어왔습니다.
  applicationReceived,

  /// 기술자에게 — 지원이 채용으로 확정되었습니다.
  applicationHired,

  /// 기술자에게 — 지원이 거절되었습니다.
  applicationRejected,

  /// 업체에게 — 체결 제안을 보냈습니다. (보낸 사람 확인용)
  offerSent,

  /// 기술자에게 — 체결 요청이 왔습니다. ('체결하기'로 답하는 자리)
  offerReceived,

  /// 업체에게 — 기술자가 제안을 수락해 채용이 확정되었습니다.
  offerAccepted,

  /// 업체에게 — 기술자가 제안을 거절했습니다.
  offerDeclined,

  /// 기술자에게 — 누르려는 사이 자리가 먼저 찼습니다. ('이미 체결된 건입니다')
  offerClosed,
  paymentConfirm,
  settlementConfirm,
  system,
}

/// 종류별 기본 주인 — 발송 지점에서 따로 정할 수 있습니다(입금 알림은 양쪽).
AlertAudience defaultAudienceOf(AlertKind kind) => switch (kind) {
  AlertKind.teamInvite => AlertAudience.worker,
  AlertKind.hireOffer => AlertAudience.worker,
  AlertKind.applicationReceived => AlertAudience.order,
  AlertKind.applicationHired => AlertAudience.worker,
  AlertKind.applicationRejected => AlertAudience.worker,
  AlertKind.offerSent => AlertAudience.order,
  AlertKind.offerReceived => AlertAudience.worker,
  AlertKind.offerAccepted => AlertAudience.order,
  AlertKind.offerDeclined => AlertAudience.order,
  AlertKind.offerClosed => AlertAudience.worker,
  AlertKind.paymentConfirm => AlertAudience.both,
  AlertKind.settlementConfirm => AlertAudience.worker,
  AlertKind.system => AlertAudience.both,
};

/// 알림 한 건.
///
/// **Supabase `notifications` 테이블의 한 행**이 될 모양입니다.
/// 만들기는 [NotificationCenter.emit] 한 곳만 거치고, 화면은 읽기만 합니다.
@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    this.read = false,
    this.targetRoute = '',
    this.targetPath = '',
    this.actionLabel,
    this.audience = AlertAudience.both,
  });

  /// 알림 ID (스키마 후보: notifications.id)
  final String id;

  /// 알림 종류 (스키마 후보: notifications.kind)
  final AlertKind kind;

  /// 한 줄 제목 — 목록에서 굵게 나옵니다.
  final String title;

  /// 두 번째 줄 본문 — 금액·현장·대기 상태 같은 사실
  final String body;

  /// 만든 시각 (스키마 후보: notifications.created_at)
  final DateTime createdAt;

  /// 읽었는가 (스키마 후보: notifications.read_at is not null)
  final bool read;

  /// 누르면 갈 곳 — 아래 메뉴 id ('team' · 'schedule' · 'jobs' · 'my').
  /// 비어 있으면 목록에서 읽음 처리만 하고 화면은 그대로 둡니다.
  /// (스키마 후보: notifications.target_route)
  final String targetRoute;

  /// 메뉴보다 더 깊은 화면 — 있으면 그 경로로 바로 들어갑니다.
  /// (예: '/jobs/my-applications?jobId=job-3', '/jobs/job-3/applicants')
  /// (스키마 후보: notifications.target_path)
  final String targetPath;

  /// 항목 오른쪽에 붙는 동작 이름 (예: '확인하러 가기'). 없으면 안 붙입니다.
  final String? actionLabel;

  /// 이 알림을 보는 쪽 — 업체 화면인가, 기술자 화면인가 (모드별 알림 분리)
  final AlertAudience audience;

  /// 그 모드에서 보이는 알림인가
  bool visibleIn({required bool isWorker}) => switch (audience) {
    AlertAudience.both => true,
    AlertAudience.worker => isWorker,
    AlertAudience.order => !isWorker,
  };

  AppNotification copyWith({bool? read}) => AppNotification(
    id: id,
    kind: kind,
    title: title,
    body: body,
    createdAt: createdAt,
    read: read ?? this.read,
    targetRoute: targetRoute,
    targetPath: targetPath,
    actionLabel: actionLabel,
    audience: audience,
  );
}
