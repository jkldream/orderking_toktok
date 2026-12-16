import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 세무 내보내기 동의 (스펙 4.5 — 초안, 확정 방향 반영).
///
/// 내보내기 전에 동의를 받고 기록을 남깁니다.
/// (스키마 후보: `user_terms_agreements.export_consent_agreed`·`export_consent_at`)
/// 자기 신고만으로 개방하고, 사업자 인증은 추후입니다 (스펙 2.4.1).
@immutable
class TaxExportConsent {
  const TaxExportConsent({this.agreed = false, this.agreedAt});

  final bool agreed;
  final DateTime? agreedAt;
}

final taxExportConsentProvider =
    StateNotifierProvider<TaxExportConsentNotifier, TaxExportConsent>(
      (ref) => TaxExportConsentNotifier(),
    );

class TaxExportConsentNotifier extends StateNotifier<TaxExportConsent> {
  TaxExportConsentNotifier({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      super(const TaxExportConsent());

  final DateTime Function() _clock;

  /// [동의하고 내보내기] — 처음 동의한 시각을 남깁니다 (이미 동의했으면 그대로).
  DateTime agree() {
    if (state.agreed && state.agreedAt != null) return state.agreedAt!;
    final now = _clock();
    state = TaxExportConsent(agreed: true, agreedAt: now);
    return now;
  }

  void reset() => state = const TaxExportConsent();
}
