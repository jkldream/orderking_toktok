import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 관리자가 업체 화면을 열어 본 기록 한 줄.
class AdminVisitEntry {
  const AdminVisitEntry({
    required this.employerId,
    required this.employerName,
    required this.viewedAt,
  });

  final String employerId;
  final String employerName;
  final DateTime viewedAt;
}

/// 열람 기록.
///
/// ★ 읽고 쓰는 곳은 이 파일 하나뿐입니다.
///   나중에 DB로 옮길 때 `admin_visit_logs` 테이블을 붙이고
///   [AdminVisitLogNotifier.record]만 고치면 화면은 그대로 둘 수 있습니다.
final adminVisitLogProvider =
    StateNotifierProvider<AdminVisitLogNotifier, List<AdminVisitEntry>>((ref) {
  return AdminVisitLogNotifier();
});

class AdminVisitLogNotifier extends StateNotifier<List<AdminVisitEntry>> {
  AdminVisitLogNotifier() : super(const <AdminVisitEntry>[]);

  /// 최근 것이 앞에 오게 쌓고, 너무 길어지지 않게 100건만 남깁니다.
  static const int _maxEntries = 100;

  void record({
    required String employerId,
    required String employerName,
    DateTime? at,
  }) {
    final entry = AdminVisitEntry(
      employerId: employerId,
      employerName: employerName,
      viewedAt: at ?? DateTime.now(),
    );
    final next = <AdminVisitEntry>[entry, ...state];
    state = next.length > _maxEntries
        ? next.sublist(0, _maxEntries)
        : next;
  }
}
