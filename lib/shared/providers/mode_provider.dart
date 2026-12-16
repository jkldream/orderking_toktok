import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _lastModeKey = 'last_mode';

/// 업체 / 기술자 모드.
/// (7월 코드의 '공통' 탭은 다섯 메뉴 안으로 들어와서 더 이상 쓰지 않습니다.
///  저장된 값이 COMMON이면 업체로 엽니다.)
final modeProvider = StateNotifierProvider<ModeNotifier, AppMode>(
  (ref) => ModeNotifier(),
);

class ModeNotifier extends StateNotifier<AppMode> {
  ModeNotifier() : super(AppMode.order) {
    _loadLastMode();
  }

  Future<void> _loadLastMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_lastModeKey);
      if (saved == null) return;
      state = AppMode.values.firstWhere(
        (mode) => mode.storageKey == saved,
        orElse: () => AppMode.order,
      );
      if (state == AppMode.common) state = AppMode.order;
    } catch (_) {}
  }

  Future<void> setMode(AppMode mode) async {
    // '공통'은 없어진 메뉴입니다.
    final next = mode == AppMode.common ? AppMode.order : mode;
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastModeKey, next.storageKey);
    } catch (_) {}
  }
}
