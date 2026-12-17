import 'package:order_king/core/constants/app_mode.dart';

/// 홈의 주소에 실리는 상태 — **모드와 탭 번호**.
///
/// 홈은 경로가 아니라 [HomeShell]의 [PageView]가 메뉴를 넘기므로, 예전에는
/// 어느 탭에 있든 브라우저 주소가 `#/home` 하나로 고정이었습니다
/// (북마크·공유·뒤로 가기가 안 됨 — 2026-12-17 구름이 1차 검수 0-1).
///
/// 지금은 탭을 옮길 때마다 주소가
/// `/home?mode=worker&tab=3` 처럼 함께 바뀝니다.
/// - `mode`: `order`(업체) / `worker`(기술자). 없으면 `last_mode`(마지막 모드)를 따릅니다.
/// - `tab`: 0부터 세는 아래 메뉴 번호. 없으면 그 모드의 첫 탭입니다.
///
/// 주소가 곧 상태이므로, 주소로 들어오면(북마크·공유·뒤로 가기) 그 탭으로 열립니다.
class HomeLink {
  const HomeLink({this.mode, this.tab});

  /// 주소에 적힌 모드 (없으면 null → 마지막 모드)
  final AppMode? mode;

  /// 주소에 적힌 탭 번호 (없으면 null → 첫 탭)
  final int? tab;

  /// `/home?mode=...&tab=...` 주소 하나를 읽습니다.
  factory HomeLink.fromUri(Uri uri) {
    final params = uri.queryParameters;
    final modeKey = params['mode']?.toUpperCase();
    final mode = modeKey == null || modeKey.isEmpty
        ? null
        : AppMode.values
              .where((m) => m.storageKey == modeKey && m != AppMode.common)
              .firstOrNull;
    final tab = int.tryParse(params['tab'] ?? '');
    return HomeLink(mode: mode, tab: tab);
  }

  /// 지금 상태를 주소로 적습니다.
  static String locationFor(AppMode mode, int tab) {
    final safeMode = mode == AppMode.worker ? 'worker' : 'order';
    return '/home?mode=$safeMode&tab=$tab';
  }

  @override
  bool operator ==(Object other) =>
      other is HomeLink && other.mode == mode && other.tab == tab;

  @override
  int get hashCode => Object.hash(mode, tab);

  @override
  String toString() => 'HomeLink(mode: $mode, tab: $tab)';
}
