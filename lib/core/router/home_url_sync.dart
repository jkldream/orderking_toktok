import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 홈의 탭·모드가 바뀔 때 **브라우저 주소를 함께 바꾸는 창구** (0-1).
///
/// 주소만 바꾸고 화면(라우터)은 다시 그리지 않습니다.
/// 탭을 옮길 때마다 라우터를 다시 태우면 그리는 도중에 화면 상태가 흔들려
/// (스크롤·페이지 애니메이션이 처음으로 되돌아감) 탭 이동이 튀었습니다.
///
/// 반대 방향(주소 → 화면)은 라우터가 맡습니다. 브라우저 뒤로 가기나
/// 북마크 링크로 주소가 바뀌면 라우터가 `/home?mode=...&tab=...` 을 받아
/// [HomeShell]에 넘기고, 홈이 그 탭을 엽니다.
abstract class HomeUrlSync {
  /// 주소 한 줄을 남깁니다.
  /// [replace]가 true면 지금 기록을 덮어쓰고(처음 열 때), false면 새 기록을 쌓습니다
  /// (그래야 뒤로 가기로 앞 탭에 돌아올 수 있습니다).
  void update(String location, {required bool replace});
}

/// 실제 앱 — 웹에서는 주소창과 방문 기록에 그대로 반영됩니다.
class ShellHomeUrlSync implements HomeUrlSync {
  const ShellHomeUrlSync();

  @override
  void update(String location, {required bool replace}) {
    SystemNavigator.routeInformationUpdated(
      uri: Uri.parse(location),
      replace: replace,
    );
  }
}

/// 테스트에서 주소 기록을 그대로 확인하기 위한 창구.
class RecordingHomeUrlSync implements HomeUrlSync {
  final List<String> locations = <String>[];
  final List<bool> replaces = <bool>[];

  String? get last => locations.isEmpty ? null : locations.last;

  @override
  void update(String location, {required bool replace}) {
    locations.add(location);
    replaces.add(replace);
  }
}

final homeUrlSyncProvider = Provider<HomeUrlSync>(
  (ref) => const ShellHomeUrlSync(),
);
