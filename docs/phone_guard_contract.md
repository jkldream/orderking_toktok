# PhoneGuard 계약 (구인공고 Q&A 댓글)

`.cursorrules` 규칙 3 — Q&A UI는 아직 없고, **도입 시 반드시** 아래를 따른다.

## 역할 분리

| 레이어 | 할 일 | 하지 말 것 |
|--------|--------|------------|
| `PhoneGuard` (`lib/core/utils/phone_guard.dart`) | 문자열에 연락처가 있는지 판별, 경고 문구 상수 | UI 표시, SnackBar |
| feature `application` Notifier | 입력 변경 시 `containsPhoneNumber` 호출 → `hasPhone` / `canSubmit` state | `setState`, UI 위젯 직접 조작 |
| feature `presentation` | `watch`로 경고 문구(주황/빨강)·등록 버튼 `enabled: !hasPhone` | 정규식·감지 로직 |

## 필수 UX

1. 입력 **즉시**(onChanged) 감지
2. 번호 감지 시 **등록 버튼 비활성**
3. 입력창 하단에 `PhoneGuard.warningMessage`를 **주황/빨강 계열**로 표시

## 상태 예시 (Notifier)

```dart
class QaCommentState {
  final String text;
  final bool hasPhone;
  bool get canSubmit => text.trim().isNotEmpty && !hasPhone;
}

void onTextChanged(String value) {
  state = state.copyWith(
    text: value,
    hasPhone: PhoneGuard.containsPhoneNumber(value),
  );
}
```

## 폴더

```
lib/features/.../job_qa/   # 실제 기능명에 맞게
  application/..._notifier.dart
  presentation/..._page.dart  # 또는 공고 상세의 댓글 섹션 위젯
```

Q&A 화면을 만들 때 이 문서를 체크리스트로 사용한다.
