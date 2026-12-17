import 'package:flutter/services.dart';

/// 구인공고 Q&A(댓글/답글)용 개인 연락처 감지 (.cursorrules 규칙 3).
///
/// UI는 이 클래스의 결과만 watch하고, 감지/차단 판단은 Notifier가 호출한다.
abstract final class PhoneGuard {
  /// 등록 차단 시 입력창 하단에 보여줄 경고 문구
  static const warningMessage = '개인 연락처 노출 시 서비스 이용이 금지될 수 있습니다';

  /// 010/01X로 시작하는 휴대폰·유사 숫자 조합을 감지한다.
  static bool containsPhoneNumber(String input) {
    final normalized = input.replaceAll(RegExp(r'[\s\-().]'), '');
    if (normalized.isEmpty) return false;

    // 010-1234-5678, 01012345678, 01X...
    if (RegExp(r'01[016789]\d{7,8}').hasMatch(normalized)) {
      return true;
    }

    // 숫자만 연속 10~11자리이며 0으로 시작하는 경우 (변형 우회 방지)
    if (RegExp(r'(?<!\d)0\d{9,10}(?!\d)').hasMatch(normalized)) {
      return true;
    }

    return false;
  }
}

/// 현장 설명 입력칸에서 **전화번호가 들어오는 입력 자체를 막는** formatter.
///
/// 2026-12-18 팀장 직접 검수 29: 전화번호 패턴이 감지되면 입력이 붙지 않고,
/// [onBlocked]로 화면이 안내를 띄웁니다. (저장도 같은 규칙으로 막힙니다)
class PhoneBlockingFormatter extends TextInputFormatter {
  PhoneBlockingFormatter({this.onBlocked});

  final VoidCallback? onBlocked;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (PhoneGuard.containsPhoneNumber(newValue.text) &&
        !PhoneGuard.containsPhoneNumber(oldValue.text)) {
      onBlocked?.call();
      return oldValue;
    }
    return newValue;
  }
}
