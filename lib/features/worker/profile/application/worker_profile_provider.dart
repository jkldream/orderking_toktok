// ─────────────────────────────────────────────────────────────────────
// 기술자 내 프로필 저장소 (임시).
//
// ★ Supabase 연결 시 이 저장소만 교체합니다.
//    화면은 workerProfileProvider 가 주는 WorkerProfile 값만 읽고 쓰므로,
//    DB로 바꿀 때도 화면 코드는 그대로 둡니다.
//    (지금은 shared_preferences 한 칸에 JSON으로 저장 — 이 기기에만 남습니다)
// ─────────────────────────────────────────────────────────────────────
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

const okWorkerProfileKey = 'ok_worker_profile';

/// 기술자 프로필 — 이름·공종·등급·경력·활동 지역·전화번호·한 줄 소개,
/// 안심 서류(기초안전교육 이수·보유 자격 텍스트), 이력 타임스탬프 공개 여부.
@immutable
class WorkerProfile {
  const WorkerProfile({
    this.name = '',
    this.trade = '',
    this.skillTier = '기공',
    this.careerYears = 0,
    this.sido = '',
    this.sigungu = '',
    this.phone = '',
    this.intro = '',
    this.safetyTrainingDone = false,
    this.certifications = '',
    this.historyPublic = true,
  });

  final String name;

  /// 공종 — 목공·타일·도장 등 ([Mocks.registerTradeOptions])
  final String trade;

  /// 기술 등급 — 초공 / 준공 / 기공 (스펙 0.3 자기 신고)
  final String skillTier;

  /// 경력 연차 (년)
  final int careerYears;

  /// 활동 지역 — 시/도 + 시/군/구
  final String sido;
  final String sigungu;

  final String phone;

  /// 한 줄 소개
  final String intro;

  /// 기초안전교육 이수 여부 — 서류 이미지는 서버에 저장하지 않고 체크로만 표시 (스펙 1.10)
  final bool safetyTrainingDone;

  /// 보유 자격 — 텍스트로만 표시 (스펙 1.10)
  final String certifications;

  /// 이력 타임스탬프 공개/비공개 (스펙 3.5) — 공개면 닉네임 덩어리 상세에 활동 시각 표시
  final bool historyPublic;

  /// 화면에 보여 줄 지역 한 줄 ('경기 화성 봉담')
  String get region =>
      [sido, sigungu].where((v) => v.trim().isNotEmpty).join(' ');

  /// 저장에 꼭 필요한 두 가지 — 이름과 전화번호.
  /// (서로 연락할 수 있어야 구인이 성사되므로 이 둘만 필수로 둡니다)
  bool get canSave => name.trim().isNotEmpty && phone.trim().isNotEmpty;

  /// 지원에 필요한 최소 정보가 있나 (스펙 0.3 — 지원 버튼에서만 확인).
  /// 전화번호가 없으면 체결 뒤 연락할 길이 없어 지원 시점에 받습니다.
  bool get isApplyReady => phone.trim().isNotEmpty;

  /// 데모 기본값 — 첫 화면이 비어 보이지 않게 목업 프로필로 시작합니다.
  factory WorkerProfile.demo() {
    final profile = Mocks.myProfile;
    return WorkerProfile(
      name: profile.nickname,
      trade: profile.trade,
      skillTier: '기공',
      careerYears: profile.careerYears,
      sido: '경기',
      sigungu: profile.region,
      phone: profile.phone,
    );
  }

  WorkerProfile copyWith({
    String? name,
    String? trade,
    String? skillTier,
    int? careerYears,
    String? sido,
    String? sigungu,
    String? phone,
    String? intro,
    bool? safetyTrainingDone,
    String? certifications,
    bool? historyPublic,
  }) {
    return WorkerProfile(
      name: name ?? this.name,
      trade: trade ?? this.trade,
      skillTier: skillTier ?? this.skillTier,
      careerYears: careerYears ?? this.careerYears,
      sido: sido ?? this.sido,
      sigungu: sigungu ?? this.sigungu,
      phone: phone ?? this.phone,
      intro: intro ?? this.intro,
      safetyTrainingDone: safetyTrainingDone ?? this.safetyTrainingDone,
      certifications: certifications ?? this.certifications,
      historyPublic: historyPublic ?? this.historyPublic,
    );
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'trade': trade,
    'skill_tier': skillTier,
    'career_years': careerYears,
    'sido': sido,
    'sigungu': sigungu,
    'phone': phone,
    'intro': intro,
    'safety_training_done': safetyTrainingDone,
    'certifications': certifications,
    'history_public': historyPublic,
  };

  factory WorkerProfile.fromJson(Map<String, Object?> json) {
    int years(Object? v) => switch (v) {
      int value => value,
      String value => int.tryParse(value) ?? 0,
      _ => 0,
    };
    String text(Object? v) => v is String ? v : '';
    bool flag(Object? v) => v is bool ? v : (v == 'true' || v == 1);
    return WorkerProfile(
      name: text(json['name']),
      trade: text(json['trade']),
      skillTier: text(json['skill_tier']).isEmpty ? '기공' : text(json['skill_tier']),
      careerYears: years(json['career_years']),
      sido: text(json['sido']),
      sigungu: text(json['sigungu']),
      phone: text(json['phone']),
      intro: text(json['intro']),
      safetyTrainingDone: flag(json['safety_training_done']),
      certifications: text(json['certifications']),
      historyPublic: json.containsKey('history_public')
          ? flag(json['history_public'])
          : true,
    );
  }
}

final workerProfileProvider =
    StateNotifierProvider<WorkerProfileNotifier, WorkerProfile>((ref) {
      return WorkerProfileNotifier();
    });

class WorkerProfileNotifier extends StateNotifier<WorkerProfile> {
  WorkerProfileNotifier() : super(WorkerProfile.demo()) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(okWorkerProfileKey);
      if (raw == null || raw.isEmpty) return;
      final json = jsonDecode(raw);
      if (json is Map<String, Object?>) {
        state = WorkerProfile.fromJson(json);
      }
    } catch (_) {
      // 저장된 값이 깨져 있으면 데모 기본값으로 둡니다.
    }
  }

  /// 저장 — 화면이 준 값을 그대로 남깁니다. (빈 값은 trim)
  Future<void> save(WorkerProfile next) async {
    state = WorkerProfile(
      name: next.name.trim(),
      trade: next.trade.trim(),
      skillTier: next.skillTier.trim().isEmpty ? '기공' : next.skillTier.trim(),
      careerYears: next.careerYears,
      sido: next.sido.trim(),
      sigungu: next.sigungu.trim(),
      phone: next.phone.trim(),
      intro: next.intro.trim(),
      safetyTrainingDone: next.safetyTrainingDone,
      certifications: next.certifications.trim(),
      historyPublic: next.historyPublic,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(okWorkerProfileKey, jsonEncode(state.toJson()));
    } catch (_) {}
  }

  /// 안심 서류 — 기초안전교육 이수 여부·보유 자격(텍스트)만 저장합니다.
  /// 서류 이미지는 올리지도, 서버에 저장하지도 않습니다 (스펙 1.10).
  Future<void> saveSafetyDocs({
    required bool trainingDone,
    required String certifications,
  }) => save(
    state.copyWith(
      safetyTrainingDone: trainingDone,
      certifications: certifications,
    ),
  );

  /// 이력 타임스탬프 공개/비공개 (스펙 3.5)
  Future<void> setHistoryPublic(bool value) =>
      save(state.copyWith(historyPublic: value));
}
