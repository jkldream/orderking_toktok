import 'package:flutter/services.dart';

/// 전화번호 입력 검증 — 현장 연락처·구인자 연락처·업체 연락처가 공통으로 씁니다.
///
/// 구름이 2차 검수 1.3: 연락처 칸에 한글/영문이 그대로 저장되던 문제.
/// - 입력 단계: [formatter]로 숫자·하이픈·공백·괄호·`+`만 남깁니다.
/// - 저장 단계: [isValid]로 형식을 확인하고, 아니면 저장을 막습니다.
abstract final class PhoneNumber {
  PhoneNumber._();

  /// 입력으로 받아 주는 문자 (숫자·하이픈·공백·괄호·점·플러스)
  static const _allowedPattern = r'[0-9\-\s().+]';

  /// 010-1234-5678 / 02-123-4567 / +82 10-1234-5678
  static final _allowed = RegExp(_allowedPattern);

  static const hint = '숫자와 하이픈만 (예: 010-1234-5678)';

  static const emptyMessage = '연락처를 입력해 주세요.';

  static const invalidMessage =
      '전화번호는 숫자와 하이픈으로 입력해 주세요. (예: 010-1234-5678)';

  /// 숫자만 남긴 값 — `tel:` 링크와 길이 검사에 씁니다.
  static String digits(String raw) => raw.replaceAll(RegExp(r'[^0-9]'), '');

  /// `tel:` 스킴에 넣을 번호 — `+82`로 시작하면 국내 표기(0…)로 바꿉니다.
  static String telDigits(String raw) {
    final trimmed = raw.trim();
    var d = digits(trimmed);
    if (trimmed.startsWith('+82')) {
      d = '0${d.startsWith('82') ? d.substring(2) : d}';
    }
    return d;
  }

  /// 숫자·하이픈 등 전화번호에 쓸 수 없는 글자가 들어 있는가 (한글·영문 등)
  static bool hasLetters(String raw) =>
      RegExp(r'[^0-9\-\s().+]').hasMatch(raw.trim());

  /// 저장해도 되는 전화번호인가.
  ///
  /// 숫자 9~11자리, 0으로 시작(휴대폰·유선·대표번호), `+82` 국제 표기 허용.
  static bool isValid(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    if (hasLetters(trimmed)) return false;
    final d = telDigits(trimmed);
    if (d.length < 9 || d.length > 11) return false;
    return d.startsWith('0');
  }

  /// 비어 있지 않은데 형식이 틀렸을 때만 오류 문구를 돌려줍니다(선택 입력란용).
  static String? optionalError(String raw) =>
      raw.trim().isEmpty || isValid(raw) ? null : invalidMessage;

  /// 입력 단계에서 글자를 막는 포매터 (붙여넣기로 들어온 한글도 걸러집니다).
  static List<TextInputFormatter> get formatters => [
    FilteringTextInputFormatter.allow(_allowed),
  ];
}
