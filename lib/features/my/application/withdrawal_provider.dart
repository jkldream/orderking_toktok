import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 회원 탈퇴와 개인정보 파기 (스펙 1.14, 확정).
///
/// - 탈퇴 시 **이름·전화번호 원본은 즉시 파기**한다.
/// - 정산·계약 기록은 **"탈퇴한 회원"으로 익명 보존**한다.
/// - 탈퇴 후 **30일 재가입 제한**을 둔다.
/// - 전화번호는 **일방향 해시로만 보관**해, **1년 이내 재가입 시 이전 실수
///   이력(취소·노쇼)을 승계**한다. **1년 경과 후 해시는 자동 파기**한다.
///
/// (스키마 후보: `users.phone_hash`·`status`·`withdrawn_at`)
/// 지금은 목업 단계라 이 파일의 해시·기록만 앱 안에 둡니다.

const String _phoneHashSalt = 'orderking.phone.v1';

/// 전화번호 일방향 해시 — 원본은 남기지 않고 해시만 보관합니다.
/// (숫자만 남겨 표기 차이를 없앱니다 — 예: 010-1234-5678 → 01012345678)
String hashPhoneOneWay(String phone) {
  final digits = phone.replaceAll(RegExp('[^0-9]'), '');
  return sha256.convert(utf8.encode('$_phoneHashSalt$digits')).toString();
}

@immutable
class WithdrawalRecord {
  const WithdrawalRecord({
    required this.phoneHash,
    required this.withdrawnAt,
    required this.mistakeCount,
  });

  /// 전화번호 원본 대신 남기는 일방향 해시 (1년 뒤 자동 파기)
  final String phoneHash;

  final DateTime withdrawnAt;

  /// 1년 이내 재가입 시 승계할 실수 이력(취소·노쇼) 건수
  final int mistakeCount;

  /// 30일 재가입 제한이 풀리는 시각
  DateTime get rejoinAllowedAt => withdrawnAt.add(const Duration(days: 30));

  /// 전화번호 해시 자동 파기 시각 (1년 뒤)
  DateTime get hashPurgeAt => withdrawnAt.add(const Duration(days: 365));
}

@immutable
class WithdrawalState {
  const WithdrawalState({this.records = const []});

  final List<WithdrawalRecord> records;

  bool get hasWithdrawn => records.isNotEmpty;
}

final withdrawalProvider =
    StateNotifierProvider<WithdrawalNotifier, WithdrawalState>(
      (ref) => WithdrawalNotifier(),
    );

class WithdrawalNotifier extends StateNotifier<WithdrawalState> {
  WithdrawalNotifier({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      super(const WithdrawalState());

  final DateTime Function() _clock;

  /// 탈퇴 실행 — 전화번호는 해시로만 남기고, 원본 전화번호·이름은 저장하지 않습니다.
  WithdrawalRecord withdraw({
    required String phone,
    required int mistakeCount,
  }) {
    final now = _clock();
    final record = WithdrawalRecord(
      phoneHash: hashPhoneOneWay(phone),
      withdrawnAt: now,
      mistakeCount: mistakeCount,
    );
    state = WithdrawalState(
      records: [
        ...state.records.where((r) => r.phoneHash != record.phoneHash),
        record,
      ],
    );
    return record;
  }

  WithdrawalRecord? _recordFor(String phone) {
    final hash = hashPhoneOneWay(phone);
    WithdrawalRecord? found;
    for (final r in state.records) {
      if (r.phoneHash == hash) found = r;
    }
    return found;
  }

  /// 탈퇴 후 30일 재가입 제한 중인가
  bool isRejoinBlocked(String phone, {DateTime? now}) {
    final record = _recordFor(phone);
    if (record == null) return false;
    final t = now ?? _clock();
    return t.isBefore(record.rejoinAllowedAt);
  }

  /// 1년 이내 재가입 시 승계할 실수 이력 건수.
  /// 1년이 지났으면 해시를 자동 파기하고 0을 돌려줍니다.
  int inheritedMistakes(String phone, {DateTime? now}) {
    final record = _recordFor(phone);
    if (record == null) return 0;
    final t = now ?? _clock();
    if (!t.isBefore(record.hashPurgeAt)) {
      state = WithdrawalState(
        records: state.records.where((r) => r.phoneHash != record.phoneHash).toList(),
      );
      return 0;
    }
    return record.mistakeCount;
  }
}
