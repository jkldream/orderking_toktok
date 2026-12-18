import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 기기에 남겨 두는 목업 저장소 — **웹에서는 브라우저 localStorage**입니다.
/// (shared_preferences 가 웹에서 localStorage 를 씁니다)
///
/// 목적: 웹에서 새로고침해도 방금 등록한 현장·공고·지원·계약이 사라지지 않게.
/// 범위: 화면이 직접 만드는 업체 흐름(현장·공고·지원·계약·현장 일지·품수 조정)만.
///
/// ★ **Supabase 5단계로 넘어갈 때 이 파일과 각 Notifier 의 hydrate/persist 두 줄만
///   지우면 됩니다.** 저장 키 이름은 `ok_local_`로 시작하고, DB 표 이름과 겹치지
///   않게 `_v1`을 붙였습니다. 서버가 붙은 뒤에는 이 저장소를 읽지 않습니다.
abstract final class OkLocalStore {
  OkLocalStore._();

  static const sitesKey = 'ok_local_sites_v1';
  static const jobsKey = 'ok_local_jobs_v1';
  static const applicationsKey = 'ok_local_applications_v1';
  static const contractsKey = 'ok_local_contracts_v1';
  static const workLogsKey = 'ok_local_worklogs_v1';
  static const poomKey = 'ok_local_poom_v1';

  /// 계약 변경 통보·수락 기록 (`contract_events` 자리) — 2026-12-18 검수 5.
  /// 계약 값은 저장되는데 변경 기록만 메모리에 있어, 새로고침하면 '기간이 줄었는데
  /// 그 통보 기록은 사라지는' 어긋남이 생겼습니다. 이제 함께 남깁니다.
  static const changesKey = 'ok_local_changes_v1';

  static const allKeys = [
    sitesKey,
    jobsKey,
    applicationsKey,
    contractsKey,
    workLogsKey,
    poomKey,
    changesKey,
  ];

  /// 저장된 값을 읽습니다. 없거나 깨졌으면 null (그때는 목업으로 시작).
  static Future<Object?> read(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return null;
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  /// 값을 저장합니다. 저장에 실패해도 화면은 계속 동작해야 합니다.
  static Future<void> write(String key, Object value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(value));
    } catch (_) {}
  }

  /// 이 기기에 남긴 데모 데이터를 모두 지웁니다 (초기 목업으로 되돌리기).
  static Future<void> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in allKeys) {
        await prefs.remove(key);
      }
    } catch (_) {}
  }
}
