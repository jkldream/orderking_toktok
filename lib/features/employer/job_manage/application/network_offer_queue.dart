import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 인맥 순차 제의의 **대기 줄** (스펙 1.8).
///
/// 여러 명을 체크해 순번 1·2·3을 정하면 `[1순번에게 보내기]`로 **한 명에게만**
/// 제안이 갑니다. 나머지는 이 대기 줄에 서 있고, 업체가 `[다음 순번에게]`를
/// 눌러야 다음 사람에게 넘어갑니다 — 자동 이월·만료는 없습니다.
class NetworkQueueEntry {
  const NetworkQueueEntry({
    required this.workerName,
    required this.trade,
    required this.techTier,
    required this.phone,
    required this.gradeCode,
    required this.order,
  });

  final String workerName;
  final String trade;
  final String techTier;
  final String phone;
  final String gradeCode;
  final int order;

  NetworkQueueEntry copyWith({int? order}) => NetworkQueueEntry(
    workerName: workerName,
    trade: trade,
    techTier: techTier,
    phone: phone,
    gradeCode: gradeCode,
    order: order ?? this.order,
  );
}

class NetworkOfferQueueNotifier
    extends StateNotifier<Map<String, List<NetworkQueueEntry>>> {
  NetworkOfferQueueNotifier() : super(const {});

  List<NetworkQueueEntry> entriesFor(String jobId) =>
      List<NetworkQueueEntry>.unmodifiable(state[jobId] ?? const []);

  bool hasQueue(String jobId) => entriesFor(jobId).isNotEmpty;

  /// 이미 대기 중인 사람은 다시 넣지 않습니다.
  void enqueue(String jobId, List<NetworkQueueEntry> entries) {
    if (entries.isEmpty) return;
    final current = [...?state[jobId]];
    for (final entry in entries) {
      if (current.any((e) => e.workerName == entry.workerName)) continue;
      current.add(
        NetworkQueueEntry(
          workerName: entry.workerName,
          trade: entry.trade,
          techTier: entry.techTier,
          phone: entry.phone,
          gradeCode: entry.gradeCode,
          order: current.length + 1,
        ),
      );
    }
    state = {
      ...state,
      jobId: [
        for (var i = 0; i < current.length; i++)
          current[i].copyWith(order: i + 1),
      ],
    };
  }

  NetworkQueueEntry? firstFor(String jobId) {
    final list = entriesFor(jobId);
    return list.isEmpty ? null : list.first;
  }

  void removeFirst(String jobId) {
    final current = [...?state[jobId]];
    if (current.isEmpty) return;
    current.removeAt(0);
    state = {
      ...state,
      jobId: [
        for (var i = 0; i < current.length; i++)
          current[i].copyWith(order: i + 1),
      ],
    };
  }

  void clear(String jobId) {
    final next = {...state}..remove(jobId);
    state = next;
  }
}

final networkOfferQueueProvider =
    StateNotifierProvider<
      NetworkOfferQueueNotifier,
      Map<String, List<NetworkQueueEntry>>
    >((ref) => NetworkOfferQueueNotifier());
