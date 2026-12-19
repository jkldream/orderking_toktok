import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 인맥 장부 활동 이력의 종류 (스펙 1.8 — `worker_directory_events`)
enum DirectoryEventType {
  gradeChanged('등급 변경'),
  memoChanged('메모 수정'),
  proposalSent('일 제안'),
  registered('인맥 등록'),
  hidden('숨김'),
  shown('숨김 해제'),
  teamInvite('팀 초대');

  const DirectoryEventType(this.label);

  final String label;
}

/// 인맥 활동 이력 한 줄 — 등급 변경의 재료가 되는 기록 (스펙 1.8·4.2.1)
@immutable
class DirectoryEvent {
  const DirectoryEvent({
    required this.id,
    required this.workerId,
    required this.type,
    required this.summary,
    required this.at,
    this.fromGrade,
    this.toGrade,
  });

  final String id;
  final String workerId;
  final DirectoryEventType type;

  /// 화면에 보여 줄 한 줄 설명
  final String summary;
  final DateTime at;
  final DirectoryGrade? fromGrade;
  final DirectoryGrade? toGrade;
}

@immutable
class EmployerDirectoryState {
  const EmployerDirectoryState({required this.contacts, required this.events});

  final List<DirectoryContactMock> contacts;
  final List<DirectoryEvent> events;

  DirectoryContactMock? byId(String workerId) {
    for (final c in contacts) {
      if (c.workerId == workerId) return c;
    }
    return null;
  }

  DirectoryContactMock? byName(String nickname) {
    for (final c in contacts) {
      if (c.nickname == nickname) return c;
    }
    return null;
  }

  /// 최근 이력이 위로
  List<DirectoryEvent> eventsFor(String workerId) =>
      events.where((e) => e.workerId == workerId).toList()
        ..sort((a, b) => b.at.compareTo(a.at));
}

/// 업체 인맥 장부 — 최우선 A · 예비 B · 제외 C 분류, 메모, 활동 이력.
///
/// - 등급 변경·메모 수정·일 제안이 모두 [DirectoryEvent]로 쌓입니다
///   (스펙 1.8 `worker_directory_events` — 내부 평가 점수의 재료).
/// - 제외 C로 두어도 차단하지 않습니다. 그 기술자가 다시 지원하면 지원자
///   목록에 빨간 경고 마커가 붙습니다 (스펙 1.8·2.3).
/// - 이 장부는 나만 보는 비공개 기록입니다 (상대에게 노출되지 않음).
/// 초기 목업 인맥의 기본 활동 이력 (2026-12-19 조민2 검수 3).
///
/// 카드에는 `체결 9건 · 취소 0건 · 재고용 7건` 같은 실적이 있는데 상세 시트의
/// '활동 이력'이 "아직 기록이 없습니다"로 비어 보이지 않도록, 연락처마다
/// 인맥 등록·일 제안·(최우선은) 분류 변경 기록을 기본으로 붙입니다.
List<DirectoryEvent> defaultDirectoryEvents(
  List<DirectoryContactMock> contacts, {
  DateTime? now,
}) {
  final t = now ?? DateTime.now();
  DateTime at(DateTime? lastWorked, int daysBefore, int hour) {
    final base = lastWorked ?? DateTime(t.year, t.month, t.day);
    return DateTime(base.year, base.month, base.day - daysBefore, hour);
  }

  final events = <DirectoryEvent>[];
  for (final c in contacts) {
    if (c.isTeam) {
      final mix = c.teamMixLabel.isEmpty ? '' : ' (${c.teamMixLabel})';
      events.add(
        DirectoryEvent(
          id: 'dir-evt-seed-${c.workerId}-proposal',
          workerId: c.workerId,
          type: DirectoryEventType.proposalSent,
          summary: '일 제안 · ${c.tradeCode} 팀$mix',
          at: at(c.lastWorked, 1, 9),
        ),
      );
    } else {
      events.add(
        DirectoryEvent(
          id: 'dir-evt-seed-${c.workerId}-proposal',
          workerId: c.workerId,
          type: DirectoryEventType.proposalSent,
          summary: '일 제안 · ${c.tradeCode} ${c.techTier}',
          at: at(c.lastWorked, 1, 9),
        ),
      );
    }
    if (c.grade == DirectoryGrade.ace) {
      events.add(
        DirectoryEvent(
          id: 'dir-evt-seed-${c.workerId}-grade',
          workerId: c.workerId,
          type: DirectoryEventType.gradeChanged,
          summary:
              '분류 변경 · ${DirectoryGrade.reserve.label} → '
              '${DirectoryGrade.ace.label}',
          fromGrade: DirectoryGrade.reserve,
          toGrade: DirectoryGrade.ace,
          at: at(c.lastWorked, 8, 10),
        ),
      );
    }
    events.add(
      DirectoryEvent(
        id: 'dir-evt-seed-${c.workerId}-registered',
        workerId: c.workerId,
        type: DirectoryEventType.registered,
        summary: '인맥 등록 · ${c.tradeCode} ${c.techTier}',
        at: at(c.lastWorked, 30, 18),
      ),
    );
  }
  return events;
}

class EmployerDirectoryNotifier extends StateNotifier<EmployerDirectoryState> {
  EmployerDirectoryNotifier({
    List<DirectoryContactMock>? initialContacts,
    List<DirectoryEvent>? initialEvents,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(
         EmployerDirectoryState(
           contacts: List<DirectoryContactMock>.from(
             initialContacts ?? Mocks.directory,
           ),
           events: List<DirectoryEvent>.from(
             initialEvents ??
                 defaultDirectoryEvents(
                   initialContacts ?? Mocks.directory,
                   now: (clock ?? DateTime.now)(),
                 ),
           ),
         ),
       );

  final DateTime Function() _clock;
  int _seq = 0;

  void _addEvent({
    required String workerId,
    required DirectoryEventType type,
    required String summary,
    DirectoryGrade? fromGrade,
    DirectoryGrade? toGrade,
  }) {
    final now = _clock();
    final event = DirectoryEvent(
      id: 'dir-evt-${now.microsecondsSinceEpoch}-${_seq++}',
      workerId: workerId,
      type: type,
      summary: summary,
      at: now,
      fromGrade: fromGrade,
      toGrade: toGrade,
    );
    state = EmployerDirectoryState(
      contacts: state.contacts,
      events: [event, ...state.events],
    );
  }

  /// 등급 변경 — 최우선 A · 예비 B · 제외 C. 바뀐 게 없으면 아무 일도 없습니다.
  bool setGrade(String workerId, DirectoryGrade grade) {
    final contact = state.byId(workerId);
    if (contact == null || contact.grade == grade) return false;
    final from = contact.grade;
    state = EmployerDirectoryState(
      contacts: [
        for (final c in state.contacts)
          c.workerId == workerId ? c.copyWith(grade: grade) : c,
      ],
      events: state.events,
    );
    _addEvent(
      workerId: workerId,
      type: DirectoryEventType.gradeChanged,
      summary: '분류 변경 · ${from.label} → ${grade.label}',
      fromGrade: from,
      toGrade: grade,
    );
    return true;
  }

  /// 메모 저장 (본인만 보는 메모 — PhoneGuard 적용하지 않음, 스펙 1.8)
  bool setMemo(String workerId, String memo) {
    final contact = state.byId(workerId);
    if (contact == null) return false;
    final trimmed = memo.trim();
    if (trimmed == contact.memo) return false;
    state = EmployerDirectoryState(
      contacts: [
        for (final c in state.contacts)
          c.workerId == workerId ? c.copyWith(memo: trimmed) : c,
      ],
      events: state.events,
    );
    _addEvent(
      workerId: workerId,
      type: DirectoryEventType.memoChanged,
      summary: trimmed.isEmpty ? '메모를 비웠습니다' : '메모 수정 · $trimmed',
    );
    return true;
  }

  /// 인맥에게 일 제안을 보낸 기록 남기기 (비공개 공고 자동 생성 또는 공고 선택)
  void recordProposal(String workerId, {required String jobTitle}) {
    _addEvent(
      workerId: workerId,
      type: DirectoryEventType.proposalSent,
      summary: '일 제안 · $jobTitle',
    );
  }
}

final employerDirectoryProvider =
    StateNotifierProvider<EmployerDirectoryNotifier, EmployerDirectoryState>(
      (ref) => EmployerDirectoryNotifier(),
    );
