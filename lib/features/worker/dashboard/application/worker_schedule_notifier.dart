import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/shared/models/ui_models.dart';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// 기술자 '내 스케줄' — 이번 달 출역 장부.
///
/// 업체 달력([EmployerSitesNotifier])과 달리 **고치는 동작이 없습니다.**
/// 기술자는 업체가 배정한 날을 그대로 보고, 날짜를 골라 상세만 봅니다.
/// (달 이동·날짜 선택만 있음 — 추가·수정·삭제·이의 신고 없음)
class WorkerScheduleState {
  const WorkerScheduleState({
    required this.shifts,
    required this.focusedMonth,
    required this.selectedDate,
  });

  /// 기술자의 출역 전체 (목업: [Mocks.workerShifts])
  final List<WorkerShiftMock> shifts;

  /// 달력이 보고 있는 달 (1일 기준)
  final DateTime focusedMonth;

  /// 상세를 보여 줄 날
  final DateTime selectedDate;

  /// 보고 있는 달의 출역 — 날짜 순으로 정렬
  List<WorkerShiftMock> get monthShifts {
    final list = shifts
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

  /// 이번 달 출역한 날 (하루에 두 현장이어도 1일)
  List<DateTime> get monthDays {
    final keys = <int, DateTime>{};
    for (final shift in monthShifts) {
      keys[shift.date.year * 10000 + shift.date.month * 100 + shift.date.day] =
          shift.day;
    }
    final days = keys.values.toList()..sort();
    return days;
  }

  int get monthDayCount => monthDays.length;

  /// 이번 달 품수 합계
  double get monthPoom =>
      monthShifts.fold<double>(0, (sum, s) => sum + s.poom);

  /// 이번 달 노임 합계
  int get monthAmount =>
      monthShifts.fold<int>(0, (sum, s) => sum + s.amount);

  /// 입금 확인 완료 — 날짜 수와 금액
  int get paidDayCount {
    final keys = <int>{};
    for (final shift in monthShifts.where((s) => s.paid)) {
      keys.add(
        shift.date.year * 10000 + shift.date.month * 100 + shift.date.day,
      );
    }
    return keys.length;
  }

  int get paidAmount => monthShifts
      .where((s) => s.paid)
      .fold<int>(0, (sum, s) => sum + s.amount);

  /// 체결 예정 — 날짜 수와 금액
  int get upcomingDayCount => monthDayCount - paidDayCount;

  int get upcomingAmount => monthAmount - paidAmount;

  /// 그날 전부 입금 확인이 끝났는지 (하나라도 남았으면 false)
  bool isDayPaid(DateTime day) {
    final list = shiftsOn(day);
    return list.isNotEmpty && list.every((s) => s.paid);
  }

  WorkerScheduleState copyWith({
    DateTime? focusedMonth,
    DateTime? selectedDate,
  }) {
    return WorkerScheduleState(
      shifts: shifts,
      focusedMonth: focusedMonth ?? this.focusedMonth,
      selectedDate: selectedDate ?? this.selectedDate,
    );
  }
}

class WorkerScheduleNotifier extends StateNotifier<WorkerScheduleState> {
  WorkerScheduleNotifier({List<WorkerShiftMock>? initialShifts})
      : super(
          WorkerScheduleState(
            shifts: List<WorkerShiftMock>.unmodifiable(
              initialShifts ?? Mocks.workerShifts,
            ),
            focusedMonth: DateTime(DateTime.now().year, DateTime.now().month),
            selectedDate: _dateOnly(DateTime.now()),
          ),
        );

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
}

final workerScheduleProvider =
    StateNotifierProvider<WorkerScheduleNotifier, WorkerScheduleState>(
  (ref) => WorkerScheduleNotifier(),
);
