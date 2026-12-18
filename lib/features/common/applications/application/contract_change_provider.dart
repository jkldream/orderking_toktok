import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/persistence/ok_local_codec.dart';
import 'package:order_king/core/persistence/ok_local_store.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/common/applications/application/contract_change_models.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';

export 'package:order_king/features/common/applications/application/contract_change_models.dart';

/// 계약 중간 변경의 **유일한 창구** — 스펙 1.3 느슨한 연동 원칙.
///
/// - **줄어드는 변경**(기간 단축·인원 감소·등급 하향·품수 조정)은
///   [logNotify]로 장부에 바로 반영하고 상대에게 알림·표시만 남깁니다.
/// - **늘어나는 변경**(기간 연장·인원 증가·등급 상향)은 [requestAccept]로
///   `수락 대기` 한 줄만 만들고, [accept]로 상대가 받아야 계약 값이 바뀝니다.
///   (계약 값을 바꾸는 일은 부르는 쪽이 [ContractChangeStatus.accepted]를 보고 합니다)
/// - 알림은 여기서만 [NotificationCenter.emit]으로 남깁니다.
///
/// 목업 단계라 목록은 이 기기 저장소([OkLocalStore])에 남깁니다. 계약 값(계약 목록)은
/// 이미 저장되므로, **변경 기록도 함께 남겨야 새로고침 뒤에 상태와 기록이 어긋나지
/// 않습니다** (2026-12-18 검수 5). DB로 옮기면 `contract_events`/`exception_log` 한 표가
/// 되고, 알림은 `notifications`로 갑니다.
final contractChangeProvider =
    StateNotifierProvider<ContractChangeNotifier, List<ContractChange>>((ref) {
      return ContractChangeNotifier(
        notifications: ref.read(notificationCenterProvider.notifier),
      );
    });

class ContractChangeNotifier extends StateNotifier<List<ContractChange>> {
  ContractChangeNotifier({
    this.notifications,
    List<ContractChange>? initial,
    DateTime Function()? clock,
    bool persist = true,
  }) : _clock = clock ?? DateTime.now,
       _persist = persist,
       super(List<ContractChange>.from(initial ?? const <ContractChange>[])) {
    if (_persist) {
      addListener((_) => _saveSoon());
      _hydrate();
    }
  }

  final NotificationCenter? notifications;
  final DateTime Function() _clock;

  /// 이 기기에 남기는가 (새로고침 유지 — 검수 5). 테스트는 false로 끕니다.
  final bool _persist;
  bool _hydrated = false;
  int _seq = 0;

  Future<void> _hydrate() async {
    final raw = await OkLocalStore.read(OkLocalStore.changesKey);
    if (!mounted) return;
    if (raw is List) {
      final restored = <ContractChange>[];
      for (final row in raw) {
        final change = OkLocalCodec.changeFromJson(row);
        if (change != null) restored.add(change);
      }
      if (restored.isNotEmpty) state = restored;
    }
    _hydrated = true;
  }

  void _saveSoon() {
    if (!_persist || !_hydrated) return;
    OkLocalStore.write(
      OkLocalStore.changesKey,
      [for (final change in state) OkLocalCodec.changeToJson(change)],
    );
  }

  static String _poom(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  static String _md(DateTime d) => '${d.month}/${d.day}';

  List<ContractChange> forContract(String contractId) =>
      state.where((c) => c.contractId == contractId).toList();

  List<ContractChange> forSite(String siteId) =>
      state.where((c) => c.siteId == siteId).toList();

  /// 아직 상대 수락을 기다리는 변경 — 계약 값은 수락 전에 바뀌지 않았습니다.
  List<ContractChange> get waiting =>
      state.where((c) => c.isWaiting).toList();

  /// 품수 조정 한 날 — **방향과 무관하게 통보만** (스펙 1.3 문단).
  ContractChange logPoom({
    required ContractMock contract,
    required DateTime day,
    required double before,
    required double after,
    required String reason,
    String byLabel = '업체',
  }) {
    final change = ContractChange(
      id: 'cc-${_clock().microsecondsSinceEpoch}-${_seq++}',
      contractId: contract.id,
      siteId: contract.siteId,
      scopeLabel: '${contract.workerName} · ${_md(day)} 품수',
      kind: ContractChangeKind.poomAdjust,
      before: _poom(before),
      after: _poom(after),
      at: _clock(),
      status: ContractChangeStatus.notified,
      byLabel: byLabel,
      reason: reason,
    );
    state = [change, ...state];
    return change;
  }

  /// 줄어드는 변경의 통보 — 계약 값은 부르는 쪽이 이미 바꿨고, 알림만 남깁니다.
  ContractChange logNotify({
    required String contractId,
    required String siteId,
    required String scopeLabel,
    required ContractChangeKind kind,
    required String before,
    required String after,
    String byLabel = '업체',
    String reason = '',
    String title = '',
  }) {
    final change = ContractChange(
      id: 'cc-${_clock().microsecondsSinceEpoch}-${_seq++}',
      contractId: contractId,
      siteId: siteId,
      scopeLabel: scopeLabel,
      kind: kind,
      before: before,
      after: after,
      at: _clock(),
      status: ContractChangeStatus.notified,
      byLabel: byLabel,
      reason: reason,
    );
    state = [change, ...state];
    notifications?.emit(
      kind: AlertKind.system,
      title: title.isEmpty ? '${kind.label}을 알립니다' : title,
      body:
          '$scopeLabel · $before→$after'
          '${reason.isEmpty ? '' : ' · $reason'} · 통보만(수락 절차 없음)',
      targetRoute: 'jobs',
      actionLabel: '확인',
      // 받는 쪽은 기술자 — 업체 알림함에는 쌓지 않습니다.
      audience: AlertAudience.worker,
    );
    return change;
  }

  /// 늘어나는 변경의 요청 — **수락 전에는 계약 값이 바뀌지 않습니다.**
  ContractChange requestAccept({
    required String contractId,
    required String siteId,
    required String scopeLabel,
    required ContractChangeKind kind,
    required String before,
    required String after,
    String byLabel = '업체',
    String reason = '',
    DateTime? targetDate,
  }) {
    final change = ContractChange(
      id: 'cc-${_clock().microsecondsSinceEpoch}-${_seq++}',
      contractId: contractId,
      siteId: siteId,
      scopeLabel: scopeLabel,
      kind: kind,
      before: before,
      after: after,
      at: _clock(),
      status: ContractChangeStatus.pending,
      byLabel: byLabel,
      reason: reason,
      targetDate: targetDate,
    );
    state = [change, ...state];
    notifications?.emit(
      kind: AlertKind.system,
      title: '${kind.label} 요청 — 수락을 기다립니다',
      body:
          '$scopeLabel · $before→$after'
          '${reason.isEmpty ? '' : ' · $reason'} · 돈이 늘어나는 변경입니다',
      targetRoute: 'jobs',
      actionLabel: '확인',
      audience: AlertAudience.worker,
    );
    return change;
  }

  ContractChange? byId(String id) {
    for (final change in state) {
      if (change.id == id) return change;
    }
    return null;
  }

  /// 상대 수락 — 이때 비로소 늘어난 조건이 계약에 반영됩니다(부르는 쪽이 반영).
  bool accept(String id) {
    final change = byId(id);
    if (change == null || !change.isWaiting) return false;
    state = [
      for (final c in state)
        c.id == id ? c.copyWith(status: ContractChangeStatus.accepted) : c,
    ];
    notifications?.emit(
      kind: AlertKind.system,
      title: '${change.kind.label}을 수락했습니다',
      body: '${change.scopeLabel} · ${change.before}→${change.after} 수락',
      targetRoute: 'schedule',
      actionLabel: '보기',
      audience: AlertAudience.order,
    );
    return true;
  }

  /// 상대 거절 — 계약 값은 그대로 두고 기록만 남깁니다.
  bool decline(String id) {
    final change = byId(id);
    if (change == null || !change.isWaiting) return false;
    state = [
      for (final c in state)
        c.id == id ? c.copyWith(status: ContractChangeStatus.declined) : c,
    ];
    notifications?.emit(
      kind: AlertKind.system,
      title: '${change.kind.label} 요청을 거절했습니다',
      body: '${change.scopeLabel} · 계약 조건은 그대로입니다',
      targetRoute: 'schedule',
      actionLabel: '보기',
      audience: AlertAudience.order,
    );
    return true;
  }
}
