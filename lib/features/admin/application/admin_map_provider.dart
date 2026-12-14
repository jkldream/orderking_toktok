import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 지도 타일을 켤지.
///
/// 실제 화면에서는 OpenStreetMap 타일을 불러오고, 위젯 테스트에서는
/// 네트워크를 타지 않도록 false로 덮어씁니다. (핀은 그대로 그려집니다)
final adminMapTilesEnabledProvider = Provider<bool>((ref) => true);
