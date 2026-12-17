import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/notifications/application/notification_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';

export 'package:order_king/features/common/notifications/application/notification_models.dart';

/// 알림 창구 — 앱 안의 모든 알림은 [emit] **한 곳**으로만 만들어집니다.
///
/// - 화면(팀·스케줄·구인)은 목록을 직접 건드리지 않고 [emit]만 부릅니다.
/// - 읽음 처리는 [markRead] / [markAllRead] 두 개뿐입니다.
/// - 최근 것이 위로, 100건까지만 남깁니다.
///
/// ★ **Supabase `notifications` 테이블로 옮길 때 이 파일의 emit/markRead만
///   교체하면 됩니다.** 종 배지와 알림 목록 화면은 이 클래스만 봅니다.
///   (푸시는 DB를 붙인 뒤에 — [emit] 안에서 FCM/웹푸시를 부르는 자리가 됩니다)
class NotificationCenter extends ChangeNotifier {
  NotificationCenter({
    List<AppNotification> initial = const <AppNotification>[],
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _items = List<AppNotification>.from(initial)
         ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  /// 보관 상한 — 넘치면 오래된 것부터 버립니다.
  static const int maxItems = 100;

  final DateTime Function() _clock;
  final List<AppNotification> _items;

  /// 최근 것이 위로.
  List<AppNotification> get items => List<AppNotification>.unmodifiable(_items);

  bool get isEmpty => _items.isEmpty;

  /// 안 읽은 개수 — 상단 종 배지가 이 값을 씁니다.
  int get unreadCount => _items.where((n) => !n.read).length;

  /// 그 모드에서 보이는 알림만 (업체·기술자 알림 섞임 방지 — 추가 검수 12)
  List<AppNotification> itemsFor({required bool isWorker}) =>
      List<AppNotification>.unmodifiable(
        _items.where((n) => n.visibleIn(isWorker: isWorker)),
      );

  /// 그 모드의 안 읽은 개수 — 종 배지도 모드별로 셉니다.
  int unreadCountFor({required bool isWorker}) => _items
      .where((n) => !n.read && n.visibleIn(isWorker: isWorker))
      .length;

  /// 알림을 만드는 **유일한 통로**.
  ///
  /// [id]를 주면 같은 id는 한 번만 남습니다. (같은 '입금 확인 요청'을 다시
  /// 눌러도 목록이 두 줄로 늘지 않게) 새로 만들었으면 그 알림을, 이미 있으면
  /// null을 돌려줍니다.
  AppNotification? emit({
    required AlertKind kind,
    required String title,
    required String body,
    String targetRoute = '',
    String targetPath = '',
    String? actionLabel,
    String? id,
    DateTime? createdAt,
    AlertAudience? audience,
  }) {
    if (id != null && _items.any((n) => n.id == id)) return null;

    final at = createdAt ?? _clock();
    final notification = AppNotification(
      id: id ?? 'n-${at.microsecondsSinceEpoch}-${_items.length}',
      kind: kind,
      title: title,
      body: body,
      createdAt: at,
      targetRoute: targetRoute,
      targetPath: targetPath,
      actionLabel: actionLabel,
      // 모드를 지정하지 않으면 종류별 기본 주인 — 업체/기술자 알림이 섞이지 않게.
      audience: audience ?? defaultAudienceOf(kind),
    );

    _items.insert(0, notification);
    if (_items.length > maxItems) {
      _items.removeRange(maxItems, _items.length);
    }
    notifyListeners();
    return notification;
  }

  /// 한 건 읽음.
  void markRead(String id) {
    final index = _items.indexWhere((n) => n.id == id);
    if (index < 0 || _items[index].read) return;
    _items[index] = _items[index].copyWith(read: true);
    notifyListeners();
  }

  /// 모두 읽음 — 안 읽은 것이 없으면 아무 일도 하지 않습니다.
  void markAllRead() {
    if (unreadCount == 0) return;
    for (var i = 0; i < _items.length; i++) {
      if (!_items[i].read) _items[i] = _items[i].copyWith(read: true);
    }
    notifyListeners();
  }

  /// 전부 지우기 — 테스트·데모 초기화용.
  void clear() {
    if (_items.isEmpty) return;
    _items.clear();
    notifyListeners();
  }
}

/// 앱 전체가 쓰는 알림 창구 하나.
/// 시작할 때 [Mocks.notifications]의 지난 알림으로 채웁니다.
final notificationCenterProvider = ChangeNotifierProvider<NotificationCenter>(
  (ref) => NotificationCenter(initial: Mocks.notifications),
);

/// 상단 종 배지 숫자 — **지금 모드의 안 읽은 알림 수**. 0이면 헤더가 배지를 숨깁니다.
final notificationBadgeCountProvider = Provider<int>(
  (ref) => ref
      .watch(notificationCenterProvider)
      .unreadCountFor(isWorker: ref.watch(modeProvider) == AppMode.worker),
);
