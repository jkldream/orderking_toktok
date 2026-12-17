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

/// 활동 지역 한 곳 — 시/도 + 시/군/구 (구 단위 선택, 2026-12-18 팀장 직접 검수 37·38)
typedef ActivityRegion = ({String sido, String sigungu});

/// 업체가 등록할 수 있는 활동 지역 수 — 최대 5곳 (검수 37)
const int kMaxActivityRegions = 5;

/// 업체 회사 정보 — 회사명·사업자등록번호(선택)·활동 지역(최대 5)·담당자·전화번호.
@immutable
class CompanyProfile {
  CompanyProfile({
    this.companyName = '',
    this.bizNumber = '',
    List<ActivityRegion>? regions,
    String? sido,
    String? sigungu,
    this.managerName = '',
    this.phone = '',
  }) : regions = List<ActivityRegion>.unmodifiable(
         (regions ??
                 ((sido ?? '').trim().isEmpty && (sigungu ?? '').trim().isEmpty
                     ? const <ActivityRegion>[]
                     : <ActivityRegion>[
                         (sido: sido ?? '', sigungu: sigungu ?? ''),
                       ]))
             .take(kMaxActivityRegions),
       );

  final String companyName;

  /// 사업자등록번호 — 선택 항목 (없으면 비워 둡니다)
  final String bizNumber;

  /// 활동 지역 — 최대 5곳까지 등록 (순서대로 보여 줍니다)
  final List<ActivityRegion> regions;

  /// 담당자 이름 — 공고·계약에서 업체 담당자로 보이는 이름
  final String managerName;

  final String phone;

  /// 첫 활동 지역의 시/도 — 옛 화면 호환
  String get sido => regions.isEmpty ? '' : regions.first.sido;

  /// 첫 활동 지역의 시/군/구 — 옛 화면 호환
  String get sigungu => regions.isEmpty ? '' : regions.first.sigungu;

  /// 대표 지역 — 공고에 실리는 지역(첫 곳). 여러 곳은 쉼표로 잇습니다.
  String get region =>
      regions.isEmpty ? '' : '${regions.first.sido} ${regions.first.sigungu}'.trim();

  /// "경기 화성시 · 서울 강남구" 처럼 사람이 읽는 한 줄
  String get regionsLabel => regions
      .map((r) => '${r.sido} ${r.sigungu}'.trim())
      .where((v) => v.isNotEmpty)
      .join(' · ');

  /// 활동 지역을 더 넣을 수 있는가 (최대 5곳)
  bool get canAddRegion => regions.length < kMaxActivityRegions;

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
      regions: const [(sido: '경기', sigungu: '화성시')],
    );
  }

  CompanyProfile copyWith({
    String? companyName,
    String? bizNumber,
    List<ActivityRegion>? regions,
    String? managerName,
    String? phone,
  }) {
    return CompanyProfile(
      companyName: companyName ?? this.companyName,
      bizNumber: bizNumber ?? this.bizNumber,
      regions: regions ?? this.regions,
      managerName: managerName ?? this.managerName,
      phone: phone ?? this.phone,
    );
  }

  /// 활동 지역 추가 — 5곳을 넘기면 더 넣지 않습니다.
  CompanyProfile withRegionAdded(ActivityRegion region) {
    if (!canAddRegion) return this;
    return copyWith(regions: [...regions, region]);
  }

  /// 활동 지역 빼기 (index)
  CompanyProfile withoutRegion(int index) {
    if (index < 0 || index >= regions.length) return this;
    final next = [...regions]..removeAt(index);
    return copyWith(regions: next);
  }

  /// 그 자리의 활동 지역 바꾸기
  CompanyProfile withRegionAt(int index, ActivityRegion region) {
    if (index < 0 || index >= regions.length) return this;
    final next = [...regions];
    next[index] = region;
    return copyWith(regions: next);
  }

  Map<String, Object?> toJson() => {
    'company_name': companyName,
    'biz_number': bizNumber,
    'regions': [
      for (final r in regions) {'sido': r.sido, 'sigungu': r.sigungu},
    ],
    // 옛 저장 값과 호환 — 첫 지역을 그대로 남깁니다.
    'sido': sido,
    'sigungu': sigungu,
    'manager_name': managerName,
    'phone': phone,
  };

  factory CompanyProfile.fromJson(Map<String, Object?> json) {
    String text(Object? v) => v is String ? v : '';
    final rawRegions = json['regions'];
    final regions = <ActivityRegion>[
      if (rawRegions is List)
        for (final row in rawRegions)
          if (row is Map)
            (sido: text(row['sido']), sigungu: text(row['sigungu'])),
    ];
    return CompanyProfile(
      companyName: text(json['company_name']),
      bizNumber: text(json['biz_number']),
      regions: regions.isEmpty
          ? ((text(json['sido']).isEmpty && text(json['sigungu']).isEmpty)
                ? const <ActivityRegion>[]
                : <ActivityRegion>[
                    (sido: text(json['sido']), sigungu: text(json['sigungu'])),
                  ])
          : regions,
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
      regions: [
        for (final r in next.regions)
          if (r.sido.trim().isNotEmpty || r.sigungu.trim().isNotEmpty)
            (sido: r.sido.trim(), sigungu: r.sigungu.trim()),
      ],
      managerName: next.managerName.trim(),
      phone: next.phone.trim(),
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(okCompanyProfileKey, jsonEncode(state.toJson()));
    } catch (_) {}
  }
}
