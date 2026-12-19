import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/worker/dashboard/application/worker_shift_builder.dart';
import 'package:order_king/shared/models/ui_models.dart';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// 기술자 '내 스케줄' — 이번 달 출역 장부.
///
/// 출역은 **계약([contractsProvider])에서 만들어집니다.** 업체가 채용(체결)하면
/// 계약이 생기고, 그 날짜 구간이 곧 이 달력의 막대가 됩니다.
/// 업체 스케줄의 현장 이름·색을 그대로 쓰므로 두 화면의 현장이 같은 이름입니다.
///
/// 기술자는 여기서 날짜를 골라 상세를 보고, 입금 확인이 안 된 날은
/// **[입금 확인]** 을 눌러 계약의 그 날을 채웁니다.
/// (일정 고치기·이의 신고 자리는 없습니다 — 일정이 다르면 업체와 통화합니다)
class WorkerScheduleState {
  const WorkerScheduleState({
    required this.shifts,
    required this.focusedMonth,
    required this.selectedDate,
  });

  /// 기술자의 출역 전체 — 계약에서 만들어 낸 목록
  final List<WorkerShiftMock> shifts;

  /// 달력이 보고 있는 달 (1일 기준)
  final DateTime focusedMonth;

  /// 상세를 보여 줄 날
  final DateTime selectedDate;

  /// 보고 있는 달의 출역 — 날짜 순으로 정렬
  List<WorkerShiftMock> get monthShifts {
    final list =
        shifts
            .where(
              (s) =>
                  s.date.year == focusedMonth.year &&
                  s.date.month == focusedMonth.month,
            )
            .toList()
          ..sort((a, b) {
            final byDay = a.date.compareTo(b.date);
            if (byDay != 0) return byDay;
            return a.id.compareTo(b.id);
          });
    return list;
  }

  bool get hasMonthShifts => monthShifts.isNotEmpty;

  /// 그날 출역 (반나절 두 현장이면 두 줄)
  List<WorkerShiftMock> shiftsOn(DateTime day) => shifts
      .where(
        (s) =>
            s.date.year == day.year &&
            s.date.month == day.month &&
            s.date.day == day.day,
      )
      .toList();

  /// 이번 달 출역한 날 (하루에 두 현장이어도 1일, **0품 휴무일은 제외**)
  List<DateTime> get monthDays {
    final keys = <int, DateTime>{};
    for (final shift in monthShifts) {
      if (shift.poom <= 0) continue;
      keys[shift.date.year * 10000 + shift.date.month * 100 + shift.date.day] =
          shift.day;
    }
    final days = keys.values.toList()..sort();
    return days;
  }

  int get monthDayCount => monthDays.length;

  /// 이번 달 **0품 휴무일** (우천·현장 사정) — 정산에서 빠지는 날
  List<DateTime> get monthRestDays {
    final keys = <int, DateTime>{};
    for (final shift in monthShifts) {
      if (shift.poom > 0) continue;
      keys[shift.date.year * 10000 + shift.date.month * 100 + shift.date.day] =
          shift.day;
    }
    return keys.values.toList()..sort();
  }

  /// 품수를 고친 날 (`*` 표시 대상)
  List<WorkerShiftMock> get changedShifts =>
      monthShifts.where((s) => s.changed).toList();

  /// 이번 달 품수 합계
  double get monthPoom => monthShifts.fold<double>(0, (sum, s) => sum + s.poom);

  /// 이번 달 노임 합계
  int get monthAmount => monthShifts.fold<int>(0, (sum, s) => sum + s.amount);

  /// 입금 확인 완료 — 날짜 수와 금액
  ///
  /// **하루에 두 현장이면 그 날 전부 확인됐을 때만 1일**로 셀니다.
  /// (한 곳만 확인한 날을 '완료'로 세면 일수와 금액이 서로 안 맞습니다 — 2026-12-18 검수 2)
  int get paidDayCount {
    final byDay = <int, List<WorkerShiftMock>>{};
    for (final shift in monthShifts.where((s) => s.poom > 0)) {
      byDay
          .putIfAbsent(
            shift.date.year * 10000 + shift.date.month * 100 + shift.date.day,
            () => <WorkerShiftMock>[],
          )
          .add(shift);
    }
    return byDay.values.where((list) => list.every((s) => s.paid)).length;
  }

  int get paidAmount =>
      monthShifts.where((s) => s.paid).fold<int>(0, (sum, s) => sum + s.amount);

  /// 체결 예정 — 날짜 수와 금액
  int get upcomingDayCount => monthDayCount - paidDayCount;

  int get upcomingAmount => monthAmount - paidAmount;

  /// 그날 전부 입금 확인이 끝났는지 (하나라도 남았으면 false)
  bool isDayPaid(DateTime day) {
    final list = shiftsOn(day);
    return list.isNotEmpty && list.every((s) => s.paid);
  }

  WorkerScheduleState copyWith({
    List<WorkerShiftMock>? shifts,
    DateTime? focusedMonth,
    DateTime? selectedDate,
  }) {
    return WorkerScheduleState(
      shifts: shifts ?? this.shifts,
      focusedMonth: focusedMonth ?? this.focusedMonth,
      selectedDate: selectedDate ?? this.selectedDate,
    );
  }
}

class WorkerScheduleNotifier extends StateNotifier<WorkerScheduleState> {
  WorkerScheduleNotifier(this._ref, {List<WorkerShiftMock>? initialShifts})
    : super(
        WorkerScheduleState(
          shifts: List<WorkerShiftMock>.unmodifiable(
            initialShifts ?? const <WorkerShiftMock>[],
          ),
          focusedMonth: DateTime(DateTime.now().year, DateTime.now().month),
          selectedDate: _dateOnly(DateTime.now()),
        ),
      ) {
    if (initialShifts == null) rebuild();
  }

  final Ref _ref;

  /// 계약이 바뀌면(채용·입금 확인) 출역을 다시 만듭니다.
  /// 현장 이름·색과 공고(업체명)도 함께 봅니다.
  ///
  /// 품수는 업체·팀장의 조정 장부([poomLedgerProvider])가 있으면 그 값을 씁니다
  /// — 업체가 0.5품·우천 0품으로 고친 날이 내 달력에 ** 바로** 반영됩니다.
  void rebuild() {
    // **내 계약만** — 업체 현장 배치 목업(다른 기술자들)과, 업체 모드에서
    // 다른 지원자를 채용해 생긴 계약은 내 출역이 아닙니다 (2026-12-19 정다현 님
    // 피클 P1). `buildWorkerJobBoard`와 같은 기준([Mocks.myProfile.nickname])으로
    // 지금 로그인한 워커의 계약만 남깁니다.
    final myName = Mocks.myProfile.nickname.trim();
    final myContracts = _ref
        .read(contractsProvider)
        .where(
          (c) =>
              !c.isMockPlacement && c.workerName.trim() == myName,
        )
        .toList();
    final ledger = _ref.read(poomLedgerProvider);

    // 계약 → (날짜 → 사유). 같은 날을 여러 번 고쳤다면 마지막(최근) 로그가 남습니다.
    final reasons = <String, Map<int, String>>{};
    for (final log in ledger.logs.reversed) {
      reasons.putIfAbsent(log.contractId, () => {})[poomDayKey(log.day)] =
          log.reason.label;
    }

    final shifts = buildWorkerShifts(
      contracts: myContracts,
      sites: _ref.read(employerSitesProvider).sites,
      jobs: _ref.read(jobBoardJobsProvider),
      poomValues: ledger.values,
      poomReasons: reasons,
    );
    state = state.copyWith(shifts: shifts);
  }

  void selectDate(DateTime day) {
    final d = _dateOnly(day);
    state = state.copyWith(
      selectedDate: d,
      // 이웃 달 칸을 누르면 그 달로 따라갑니다.
      focusedMonth: DateTime(d.year, d.month),
    );
  }

  void shiftMonth(int delta) {
    final month = DateTime(
      state.focusedMonth.year,
      state.focusedMonth.month + delta,
    );
    final selected = state.selectedDate;
    final sameMonth =
        selected.year == month.year && selected.month == month.month;
    state = state.copyWith(
      focusedMonth: month,
      selectedDate: sameMonth ? selected : DateTime(month.year, month.month, 1),
    );
  }

  /// 그 줄의 그 날 입금 확인 — 계약의 그 날짜를 채웁니다.
  /// (계약 없이 만든 목업 줄은 바꿀 곳이 없어 아무 일도 하지 않습니다)
  bool confirmPaid(WorkerShiftMock shift) {
    if (shift.contractId.isEmpty) return false;
    return _ref
        .read(contractsProvider.notifier)
        .confirmPaid(shift.contractId, shift.date);
  }

  /// 미입금 이의 제기 (스펙 1.4) — 업체 알림 + 3일 유예.
  UnpaidClaimOutcome claimUnpaid(WorkerShiftMock shift) =>
      shift.contractId.isEmpty
      ? UnpaidClaimOutcome.notFound
      : _ref
            .read(contractsProvider.notifier)
            .claimUnpaid(shift.contractId);

  /// 유예 중 이의 철회
  UnpaidClaimOutcome withdrawUnpaidClaim(WorkerShiftMock shift) =>
      shift.contractId.isEmpty
      ? UnpaidClaimOutcome.notFound
      : _ref
            .read(contractsProvider.notifier)
            .withdrawUnpaidClaim(shift.contractId);
}

final workerScheduleProvider =
    StateNotifierProvider<WorkerScheduleNotifier, WorkerScheduleState>((ref) {
      final notifier = WorkerScheduleNotifier(ref);

      // 계약·현장·공고가 바뀌면 출역을 다시 만듭니다.
      // (채용 → 달력에 막대, 현장 색 변경 → 막대 색, 입금 확인 → 점이 체크로)
      ref.listen(contractsProvider, (_, _) => notifier.rebuild());
      ref.listen(employerSitesProvider, (_, _) => notifier.rebuild());
      ref.listen(jobBoardJobsProvider, (_, _) => notifier.rebuild());
      // 업체가 품수를 고치면(우천 0품·반나절) 내 달력에 즉시 반영합니다.
      ref.listen(poomLedgerProvider, (_, _) => notifier.rebuild());

      return notifier;
    });
