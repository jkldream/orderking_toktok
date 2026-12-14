import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/utils/phone_guard.dart';

void main() {
  group('PhoneGuard.containsPhoneNumber', () {
    test('하이픈 있는 휴대폰 번호는 true', () {
      expect(PhoneGuard.containsPhoneNumber('010-1234-5678'), isTrue);
    });

    test('문장 속 연속 숫자 연락처는 true', () {
      expect(
        PhoneGuard.containsPhoneNumber('연락처 01012345678 주세요'),
        isTrue,
      );
    });

    test('현장명·일당 문구는 false', () {
      expect(
        PhoneGuard.containsPhoneNumber('현장명 망원동, 일당 25만'),
        isFalse,
      );
    });

    test('빈 문자열·일반 텍스트는 false', () {
      expect(PhoneGuard.containsPhoneNumber(''), isFalse);
      expect(PhoneGuard.containsPhoneNumber('우마 준비 부탁드립니다'), isFalse);
    });

    test('경고 문구 상수가 규칙과 일치한다', () {
      expect(
        PhoneGuard.warningMessage,
        '개인 연락처 노출 시 서비스 이용이 금지될 수 있습니다',
      );
    });
  });
}
