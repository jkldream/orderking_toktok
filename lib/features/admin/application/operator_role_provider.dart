import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 운영자 역할 — My 맨 아래 `관리자` 행을 보일지 정합니다 (스펙 2.4.2·3.5).
///
/// 확정 사항(2026-12-17, 구름이 1차 검수 3.5-1):
/// - `관리자(운영자 전용)` 는 **운영자 계정/역할일 때만** 보입니다.
///   업체·기술자 일반 사용자에게는 메뉴 자체가 보이지 않습니다.
/// - 실제 서비스에서는 로그인한 계정의 **DB 관리자 권한(RLS 역할)** 에서 옵니다.
///   그 권한과 앱의 4자리 잠금이 이중 잠금입니다(2.4.2).
///
/// 지금은 v1 로그인이 붙기 전(데모)이라 기본값이 `false` 이고,
/// **개발용 진입**으로만 켜고 끕니다(2026-12-18 기술자 2차 검수 4):
/// 일반 사용자가 보는 라이브 화면에는 '운영자 역할' 칸이 아예 그려지지 않습니다.
/// - 디버그 빌드(`kDebugMode`) — 개발·테스트에서만
/// - 숨은 제스처 — 설정 화면 제목 '설정'을 길게 누르기
/// - 숨은 주소 — `#/...?operator=1` 로 들어오기
///
/// 로그인이 붙으면 이 Provider 하나만 DB 역할로 바꾸면 됩니다.
final operatorRoleProvider = StateProvider<bool>((ref) => false);

/// 설정 화면에 '운영자 역할' 칸을 그릴지 — **이 함수 하나**로 판단합니다.
///
/// 일반 사용자(라이브)는 네 조건 모두 거짓이라 칸이 보이지 않습니다.
/// 이미 운영자 역할이 켜져 있으면 끌 수 있게 함께 보여 줍니다.
bool operatorSwitchVisible({
  required bool debugMode,
  required bool unlockedByGesture,
  required bool isOperator,
  required String fragment,
}) =>
    debugMode ||
    unlockedByGesture ||
    isOperator ||
    fragment.contains('operator=1');

/// 지금 이 화면에서 칸을 그릴지 — [operatorSwitchVisible]에 실제 값을 넣습니다.
bool operatorSwitchVisibleForRef(
  WidgetRef ref, {
  required bool unlockedByGesture,
}) => operatorSwitchVisible(
  debugMode: kDebugMode,
  unlockedByGesture: unlockedByGesture,
  isOperator: ref.read(operatorRoleProvider),
  fragment: Uri.base.fragment,
);
