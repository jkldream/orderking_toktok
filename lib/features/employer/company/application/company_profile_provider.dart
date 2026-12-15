// ─────────────────────────────────────────────────────────────────────
// 업체 회사 정보 저장소 (임시).
//
// ★ Supabase 연결 시 이 저장소만 교체합니다.
//    화면은 companyProfileProvider 가 주는 CompanyProfile 값만 읽고 쓰므로,
//    DB로 바꿀 때도 화면 코드는 그대로 둡니다.
//    (지금은 shared_preferences 한 칸에 JSON으로 저장 — 이 기기에만 남습니다)
// ─────────────────────────────────────────────────────────────────────
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

const okCompanyProfileKey = 'ok_company_profile';

/// 업체 회사 정보 — 회사명·사업자등록번호(선택)·지역·담당자·전화번호.
@immutable
class CompanyProfile {
  const CompanyProfile({
    this.companyName = '',
    this.bizNumber = '',
    this.sido = '',
    this.sigungu = '',
    this.managerName = '',
    this.phone = '',
  });

  final String companyName;

  /// 사업자등록번호 — 선택 항목 (없으면 비워 둡니다)
  final String bizNumber;

  final String sido;
  final String sigungu;

  /// 담당자 이름 — 공고·계약에서 업체 담당자로 보이는 이름
  final String managerName;

  final String phone;

  String get region =>
      [sido, sigungu].where((v) => v.trim().isNotEmpty).join(' ');

  /// 저장에 꼭 필요한 세 가지 — 회사명·담당자 이름·전화번호.
  bool get canSave =>
      companyName.trim().isNotEmpty &&
      managerName.trim().isNotEmpty &&
      phone.trim().isNotEmpty;

  /// 데모 기본값 — 첫 화면이 비어 보이지 않게 목업 회사 정보로 시작합니다.
  factory CompanyProfile.demo() {
    final profile = Mocks.myProfile;
    return CompanyProfile(
      companyName: profile.companyName,
      managerName: profile.managerName,
      phone: profile.phone,
      sido: '경기',
      sigungu: profile.region,
    );
  }

  CompanyProfile copyWith({
    String? companyName,
    String? bizNumber,
    String? sido,
    String? sigungu,
    String? managerName,
    String? phone,
  }) {
    return CompanyProfile(
      companyName: companyName ?? this.companyName,
      bizNumber: bizNumber ?? this.bizNumber,
      sido: sido ?? this.sido,
      sigungu: sigungu ?? this.sigungu,
      managerName: managerName ?? this.managerName,
      phone: phone ?? this.phone,
    );
  }

  Map<String, Object?> toJson() => {
        'company_name': companyName,
        'biz_number': bizNumber,
        'sido': sido,
        'sigungu': sigungu,
        'manager_name': managerName,
        'phone': phone,
      };

  factory CompanyProfile.fromJson(Map<String, Object?> json) {
    String text(Object? v) => v is String ? v : '';
    return CompanyProfile(
      companyName: text(json['company_name']),
      bizNumber: text(json['biz_number']),
      sido: text(json['sido']),
      sigungu: text(json['sigungu']),
      managerName: text(json['manager_name']),
      phone: text(json['phone']),
    );
  }
}

final companyProfileProvider =
    StateNotifierProvider<CompanyProfileNotifier, CompanyProfile>((ref) {
  return CompanyProfileNotifier();
});

class CompanyProfileNotifier extends StateNotifier<CompanyProfile> {
  CompanyProfileNotifier() : super(CompanyProfile.demo()) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(okCompanyProfileKey);
      if (raw == null || raw.isEmpty) return;
      final json = jsonDecode(raw);
      if (json is Map<String, Object?>) {
        state = CompanyProfile.fromJson(json);
      }
    } catch (_) {
      // 저장된 값이 깨져 있으면 데모 기본값으로 둡니다.
    }
  }

  Future<void> save(CompanyProfile next) async {
    state = CompanyProfile(
      companyName: next.companyName.trim(),
      bizNumber: next.bizNumber.trim(),
      sido: next.sido.trim(),
      sigungu: next.sigungu.trim(),
      managerName: next.managerName.trim(),
      phone: next.phone.trim(),
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(okCompanyProfileKey, jsonEncode(state.toJson()));
    } catch (_) {}
  }
}
