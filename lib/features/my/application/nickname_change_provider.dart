import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 닉네임 변경 규칙 (스펙 0.2, 확정) — **가입 후 30일 이내 딱 1회만** 변경할 수
/// 있고 이후에는 바꿀 수 없습니다. 닉네임 입력란 아래에 경고를 반드시 표시합니다.
///
/// (스키마 후보: `users.nickname_last_changed`·`nickname_change_count`)
/// 가입일은 목업 단계라 앱을 처음 연 날로 둡니다.
@immutable
class NicknameChangeState {
  const NicknameChangeState({
    required this.joinedAt,
    this.changedAt,
    this.changeCount = 0,
  });

  static const int limitDays = 30;
  static const int maxChanges = 1;

  /// 필수 경고 문구
  static const String warning = '가입 후 30일 내 1회만 변경 가능';

  final DateTime joinedAt;
  final DateTime? changedAt;
  final int changeCount;

  DateTime get deadline => joinedAt.add(const Duration(days: limitDays));

  bool canChange(DateTime now) =>
      changeCount < maxChanges && !now.isAfter(deadline);

  /// 남은 변경 횟수 (0이면 바꿀 수 없음)
  int get remainingChanges =>
      changeCount >= maxChanges ? 0 : maxChanges - changeCount;
}

final nicknameChangeProvider =
    StateNotifierProvider<NicknameChangeNotifier, NicknameChangeState>((ref) {
      return NicknameChangeNotifier();
    });

class NicknameChangeNotifier extends StateNotifier<NicknameChangeState> {
  NicknameChangeNotifier({DateTime Function()? clock, DateTime? joinedAt})
    : _clock = clock ?? DateTime.now,
      super(
        NicknameChangeState(joinedAt: joinedAt ?? (clock ?? DateTime.now)()),
      );

  final DateTime Function() _clock;

  /// 닉네임을 바꿀 때 부릅니다. 허용되면 true를 돌려주고 변경 횟수를 올립니다.
  bool requestChange([DateTime? now]) {
    final t = now ?? _clock();
    if (!state.canChange(t)) return false;
    state = NicknameChangeState(
      joinedAt: state.joinedAt,
      changedAt: t,
      changeCount: state.changeCount + 1,
    );
    return true;
  }
}
