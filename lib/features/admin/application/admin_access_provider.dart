import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 관리자 잠금 — 숫자 네 자리.
///
/// 지금은 임시 코드 [kAdminTemporaryPasscode] 하나뿐입니다.
/// 실제 서버 인증(관리자 계정·권한)으로 바꿀 때 이 파일의 [submit]만 고치면 됩니다.
const String kAdminTemporaryPasscode = '0000';

/// 잠금 번호 자릿수
const int kAdminPasscodeLength = 4;

/// 잠금을 통과했는지. 앱을 다시 열면 다시 잠깁니다.
final adminUnlockedProvider = StateNotifierProvider<AdminAccessNotifier, bool>((
  ref,
) {
  return AdminAccessNotifier();
});

class AdminAccessNotifier extends StateNotifier<bool> {
  AdminAccessNotifier() : super(false);

  /// 네 자리를 다 눌렀을 때 한 번 부릅니다.
  /// 맞으면 true를 돌려주고 잠금을 풉니다.
  bool submit(String code) {
    if (code == kAdminTemporaryPasscode) {
      state = true;
      return true;
    }
    return false;
  }

  /// 관리자 화면에서 나갈 때 다시 잠급니다.
  void lock() => state = false;
}
