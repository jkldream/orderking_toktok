import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 관리자 잠금 — 숫자 네 자리 (스펙 2.4.2, 확정).
///
/// - 임시 코드 0000은 폐기했습니다.
/// - 실제 잠금 번호는 코드·문서·저장소·슬랙 어디에도 **평문으로 적지 않습니다**.
///   여기에는 솔트를 붙인 SHA-256 해시만 둡니다
///   (스키마 후보: `helper_admin_cache.passcode_hash` — 해시만 저장).
/// - Supabase 연결 뒤에는 이 4자리 잠금 + DB 관리자 권한(RLS)의 이중 잠금입니다.
const int kAdminPasscodeLength = 4;

const String _adminPasscodeSalt = 'orderking.admin.v1';

/// 확정 잠금 번호의 해시 (평문 아님)
const String kAdminPasscodeHash =
    'd12d9495e2afbf9e10a97fc2ec72a3d280754212a258f174610b47dd04030daa';

/// 입력한 네 자리를 잠금 해시와 같은 방식으로 해시합니다.
String hashAdminPasscode(String code, {String salt = _adminPasscodeSalt}) =>
    sha256.convert(utf8.encode('$salt$code')).toString();

/// 잠금 해시 — 테스트에서는 이 Provider를 테스트용 코드의 해시로 바꿔 끼웁니다.
final adminPasscodeHashProvider = Provider<String>(
  (ref) => kAdminPasscodeHash,
);

/// 잠금을 통과했는지. 앱을 다시 열면 다시 잠깁니다.
final adminUnlockedProvider =
    StateNotifierProvider<AdminAccessNotifier, bool>((ref) {
      return AdminAccessNotifier(
        passcodeHash: ref.watch(adminPasscodeHashProvider),
      );
    });

class AdminAccessNotifier extends StateNotifier<bool> {
  AdminAccessNotifier({String? passcodeHash})
    : _passcodeHash = passcodeHash ?? kAdminPasscodeHash,
      super(false);

  final String _passcodeHash;

  /// 네 자리를 다 눌렀을 때 한 번 부릅니다.
  /// 맞으면 true를 돌려주고 잠금을 풉니다.
  bool submit(String code) {
    if (code.length == kAdminPasscodeLength &&
        hashAdminPasscode(code) == _passcodeHash) {
      state = true;
      return true;
    }
    return false;
  }

  /// 관리자 화면에서 나갈 때 다시 잠급니다.
  void lock() => state = false;
}
