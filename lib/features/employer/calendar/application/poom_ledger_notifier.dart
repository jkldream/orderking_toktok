import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/persistence/ok_local_codec.dart';
import 'package:order_king/core/persistence/ok_local_store.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';

/// 품수 조정 사유 5종 (스펙 1.4)
enum PoomReason {
  absence('결근'),
  earlyLeave('조퇴'),
  rain('우천'),
  extraWork('추가작업'),
  other('기타');

  const PoomReason(this.label);

  final String label;
}

/// 모바일 품수 칩 — 0 / 0.5 / 1 / 1.5 / 2 / 2.5 / 3 (야간·연장 포함 최대 3.0품)
const List<double> kPoomChips = [0, 0.5, 1, 1.5, 2, 2.5, 3];

int poomDayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

DateTime poomDayFromKey(int key) =>
    DateTime(key ~/ 10000, (key % 10000) ~/ 100, key % 100);

/// 품수 수정 한 줄 — 하단 로그에 '기술자·날짜·사유·전→후'로 찍힙니다.
class PoomExceptionLog {
  const PoomExceptionLog({
    required this.contractId,
    required this.siteId,
    required this.workerName,
    required this.day,
    required this.reason,
    required this.before,
    required this.after,
    required this.at,
  });

  final String contractId;
  final String siteId;
  final String workerName;
  final DateTime day;
  final PoomReason reason;
  final double before;
  final double after;
  final DateTime at;
}

class PoomLedgerState {
  const PoomLedgerState({this.values = const {}, this.logs = const []});

  /// 계약 id → (날짜 key → 품수). 저장되지 않은 날은 1.0품입니다.
  final Map<String, Map<int, double>> values;

  /// 최근 수정이 위로 (스펙 1.4 exception_log)
  final List<PoomExceptionLog> logs;

  /// 달력 `*` 표시에 쓰는 수정된 날들
  Set<int> get changedDayKeys => logs.map((log) => poomDayKey(log.day)).toSet();
}

/// 체결된 계약의 **날짜별 품수 장부**.
///
/// - 체결되는 순간 계약 전 기간이 1.0품으로 자동 채워집니다(스펙 1.4).
/// - 업체/팀장만 고칩니다 — 화면 쪽에서 기술자에게는 수정 버튼을 주지 않습니다.
/// - 0.5품 단위, 최대 3.0품. 수정하면 사유와 함께 [logs]에 남습니다.
/// - 0품(우천·결근)으로 내려도 공종 마감일은 밀리지 않습니다(스펙 1.4).
class PoomLedgerNotifier extends StateNotifier<PoomLedgerState> {
  PoomLedgerNotifier({DateTime Function()? clock, bool persist = true})
    : _clock = clock ?? DateTime.now,
      // ignore: prefer_initializing_formals
      _persist = persist,
      super(const PoomLedgerState()) {
    if (_persist) {
      addListener((_) => _saveSoon());
      _hydrate();
    }
  }

  final DateTime Function() _clock;

  /// 이 기기에 남기는가 (새로고침 유지 — 추가 검수 8)
  final bool _persist;
  bool _hydrated = false;

  Future<void> _hydrate() async {
    final raw = await OkLocalStore.read(OkLocalStore.poomKey);
    if (!mounted) return;
    final restored = OkLocalCodec.poomFromJson(raw);
    if (restored.values.isNotEmpty || restored.logs.isNotEmpty) {
      state = restored;
    }
    _hydrated = true;
  }

  void _saveSoon() {
    if (!_persist || !_hydrated) return;
    OkLocalStore.write(OkLocalStore.poomKey, OkLocalCodec.poomToJson(state));
  }

  /// 그 계약의 그날 품수 (수정한 적 없으면 계약의 기본 품수 — 보통 1.0)
  double poomFor(ContractMock contract, DateTime day) =>
      state.values[contract.id]?[poomDayKey(day)] ?? contract.poomOn(day);

  /// 계약 전 기간 누적 품수
  double totalPoom(ContractMock contract) {
    var total = 0.0;
    for (final day in contract.days) {
      total += poomFor(contract, day);
    }
    return total;
  }

  /// 계약 전 기간 예상 노임 = 누적 품수 × 일당 (스펙 1.4 산식)
  int totalWage(ContractMock contract) =>
      (totalPoom(contract) * contract.dailyWage).round();

  /// 이 계약에서 품수를 고친 날들
  Set<int> changedDaysOf(String contractId) => state.logs
      .where((log) => log.contractId == contractId)
      .map((log) => poomDayKey(log.day))
      .toSet();

  /// 하루 품수 수정 — 사유 필수.
  void setDay({
    required ContractMock contract,
    required DateTime day,
    required double value,
    required PoomReason reason,
  }) {
    final key = poomDayKey(day);
    final before = poomFor(contract, day);
    final after = value.clamp(0.0, 3.0);
    if (before == after) return;

    final nextValues = {
      ...state.values,
      contract.id: {...?state.values[contract.id], key: after},
    };
    state = PoomLedgerState(
      values: nextValues,
      logs: [
        PoomExceptionLog(
          contractId: contract.id,
          siteId: contract.siteId,
          workerName: contract.workerName,
          day: DateTime(day.year, day.month, day.day),
          reason: reason,
          before: before,
          after: after,
          at: _clock(),
        ),
        ...state.logs,
      ],
    );
  }

  /// 전 기간 일괄 적용 — 그 계약의 모든 날을 같은 품수·사유로.
  void setAll({
    required ContractMock contract,
    required double value,
    required PoomReason reason,
  }) {
    final nextValues = {...state.values};
    final additions = <PoomExceptionLog>[];
    final now = _clock();
    final clamped = value.clamp(0.0, 3.0);
    final perContract = {...?nextValues[contract.id]};
    for (final d in contract.days) {
      final key = poomDayKey(d);
      final before = perContract[key] ?? contract.poomOn(d);
      if (before == clamped) continue;
      perContract[key] = clamped;
      additions.add(
        PoomExceptionLog(
          contractId: contract.id,
          siteId: contract.siteId,
          workerName: contract.workerName,
          day: d,
          reason: reason,
          before: before,
          after: clamped,
          at: now,
        ),
      );
    }
    if (additions.isEmpty) return;
    nextValues[contract.id] = perContract;
    state = PoomLedgerState(
      values: nextValues,
      logs: [...additions.reversed, ...state.logs],
    );
  }
}

final poomLedgerProvider =
    StateNotifierProvider<PoomLedgerNotifier, PoomLedgerState>(
      (ref) => PoomLedgerNotifier(),
    );
