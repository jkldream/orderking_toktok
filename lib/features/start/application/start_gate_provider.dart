import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 시작 화면을 한 번 지나갔는지 저장하는 키.
///
/// - 값이 없으면(false) 앱을 켤 때마다 시작 화면이 먼저 뜹니다.
/// - [먼저 둘러보기]로 들어가면 true 로 저장 → 다음 실행부터는 바로 홈.
/// - My > 로그아웃(둘러보기 처음으로)은 이 값을 지워 다시 시작 화면으로 돌립니다.
///
/// Supabase 로그인을 붙이면 이 키 대신 세션(로그인 상태)을 봅니다.
/// 그때 바꿀 곳은 이 파일 하나입니다.
const okStartPassedKey = 'ok_start_passed';

/// 앱을 켰을 때 어디로 갈지.
enum StartGateStatus {
  /// 저장된 값을 읽는 중 (아주 짧습니다)
  loading,

  /// 시작 화면(로그인/둘러보기)
  start,

  /// 홈(업체 스케줄)
  home,
}

final startGateProvider =
    StateNotifierProvider<StartGateNotifier, StartGateStatus>((ref) {
      return StartGateNotifier();
    });

class StartGateNotifier extends StateNotifier<StartGateStatus> {
  StartGateNotifier() : super(StartGateStatus.loading) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final passed = prefs.getBool(okStartPassedKey) ?? false;
      state = passed ? StartGateStatus.home : StartGateStatus.start;
    } catch (_) {
      // 저장소를 못 읽어도 앱은 열려야 하므로 시작 화면부터 보여 줍니다.
      state = StartGateStatus.start;
    }
  }

  /// [먼저 둘러보기] — 지금은 데모 데이터로 홈(업체 스케줄)에 들어갑니다.
  Future<void> enterDemo() async {
    state = StartGateStatus.home;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(okStartPassedKey, true);
    } catch (_) {}
  }

  /// 로그아웃(둘러보기 처음으로) — 다음 실행부터 시작 화면이 뜹니다.
  Future<void> backToStart() async {
    state = StartGateStatus.start;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(okStartPassedKey);
    } catch (_) {}
  }
}
