// ─────────────────────────────────────────────────────────────────────
// 새 구인 알림 스위치 저장소 (임시).
//
// ★ Supabase 연결 시 이 저장소만 교체합니다.
//    화면은 jobAlertProvider 가 주는 켜짐/꺼짐 값만 읽고 쓰므로,
//    DB(알림 구독)로 바꿀 때도 화면 코드는 그대로 둡니다.
//    (지금은 shared_preferences 한 칸에 true/false — 이 기기에만 남습니다)
//
// 실제 발송은 DB 연결 뒤에 붙습니다: 공고가 올라오면 내 지역·공종을 보고
// 알림을 남기는 일은 서버가 맡습니다. 지금 스위치는 '내가 받겠다'는 값을
// 기억해 두는 데까지만 합니다.
// ─────────────────────────────────────────────────────────────────────
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const okJobAlertKey = 'ok_job_alert_on';

/// 기술자 '새 구인 알림' — 켜면 내 조건의 새 공고를 알려 줍니다.
///
/// 기본값은 **꺼짐**(받겠다고 고른 사람만 켭니다). 켜고 끈 값은 앱을 다시
/// 열어도 그대로 남습니다.
final jobAlertProvider = StateNotifierProvider<JobAlertNotifier, bool>((ref) {
  return JobAlertNotifier();
});

class JobAlertNotifier extends StateNotifier<bool> {
  JobAlertNotifier() : super(false) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(okJobAlertKey);
      if (saved == null) return;
      state = saved;
    } catch (_) {
      // 저장소를 못 읽어도 기본값(꺼짐)으로 동작합니다.
    }
  }

  Future<void> setEnabled(bool on) async {
    if (state == on) return;
    state = on;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(okJobAlertKey, on);
    } catch (_) {}
  }
}
