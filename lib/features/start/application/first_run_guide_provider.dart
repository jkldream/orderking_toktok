import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 첫 실행 안내 카드를 이미 봤는지 저장하는 키.
///
/// 둘러보기로 처음 들어왔을 때 업체 달력 위에 한 번만 뜨는 카드입니다.
const okFirstRunGuideSeenKey = 'ok_first_run_guide_seen';

/// 첫 실행 안내 카드를 지금 보여 줄지.
final firstRunGuideProvider =
    StateNotifierProvider<FirstRunGuideNotifier, bool>((ref) {
      return FirstRunGuideNotifier();
    });

class FirstRunGuideNotifier extends StateNotifier<bool> {
  /// 처음에는 그리지 않고, 저장된 값을 읽은 뒤에 보여 줍니다.
  /// (이미 봤으면 끝까지 false — 깜빡임 없음)
  FirstRunGuideNotifier() : super(false) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      state = !(prefs.getBool(okFirstRunGuideSeenKey) ?? false);
    } catch (_) {
      state = false;
    }
  }

  /// [알겠습니다] — 다시는 뜨지 않습니다.
  Future<void> dismiss() async {
    state = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(okFirstRunGuideSeenKey, true);
    } catch (_) {}
  }
}
