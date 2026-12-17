import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/self_identity.dart';
import 'package:order_king/features/common/contacts/application/directory_providers.dart';
import 'package:order_king/shared/models/ui_models.dart';

export 'package:order_king/features/common/contacts/application/directory_providers.dart'
    show DirectoryEvent, DirectoryEventType;

/// 기술자 인맥 장부 상태 — 함께 일한 기술자·팀원 목록, 활동 이력, 숨김.
///
/// 스펙 3.4·1.8(확정):
/// - **내가 부르거나 함께 일한 사람만** 저장합니다. **업체 저장은 금지** —
///   업체와의 이력은 계약·스케줄 기록에만 남습니다.
/// - 기록은 **영구 유지**하고, 숨기기는 **본인이** 하며 되돌릴 수 있습니다.
/// - 분류(A/B/C)·메모·이력은 업체 인맥 장부와 같은 결이되, 메모에는
///   PhoneGuard를 적용하지 않습니다(본인만 보는 메모, 스펙 1.8).
/// - 함께 일한 기록이 없는 사람을 검색해 아무나 추가하는 동선은 두지 않습니다.
///   ([Mocks.teamInviteCandidates] 같은 '함께 일한 기술자' 후보에서만 등록)
@immutable
class WorkerDirectoryState {
  const WorkerDirectoryState({
    required this.contacts,
    required this.events,
    required this.hiddenIds,
  });

  final List<DirectoryContactMock> contacts;
  final List<DirectoryEvent> events;
  final Set<String> hiddenIds;

  DirectoryContactMock? byId(String workerId) {
    for (final c in contacts) {
      if (c.workerId == workerId) return c;
    }
    return null;
  }

  bool isHidden(String workerId) => hiddenIds.contains(workerId);

  /// 숨기지 않은 인맥 — 기본 목록 (저장 N명 수에 셉니다)
  List<DirectoryContactMock> get visibleContacts =>
      contacts.where((c) => !hiddenIds.contains(c.workerId)).toList();

  List<DirectoryContactMock> get hiddenContacts =>
      contacts.where((c) => hiddenIds.contains(c.workerId)).toList();

  /// 최근 이력이 위로
  List<DirectoryEvent> eventsFor(String workerId) =>
      events.where((e) => e.workerId == workerId).toList()
        ..sort((a, b) => b.at.compareTo(a.at));

  WorkerDirectoryState copyWith({
    List<DirectoryContactMock>? contacts,
    List<DirectoryEvent>? events,
    Set<String>? hiddenIds,
  }) => WorkerDirectoryState(
    contacts: contacts ?? this.contacts,
    events: events ?? this.events,
    hiddenIds: hiddenIds ?? this.hiddenIds,
  );
}

/// 이 인맥 카드가 **나 자신**인가 — 목록·후보에서 빼는 기준 (2026-12-18 검수 3).
bool isSelfDirectoryContact(DirectoryContactMock contact) =>
    isMySelfProfileId(contact.workerId) ||
    isMySelfName(contact.nickname) ||
    isMySelfPhone(contact.phone);

final workerDirectoryProvider =
    StateNotifierProvider<WorkerDirectoryNotifier, WorkerDirectoryState>((ref) {
      return WorkerDirectoryNotifier();
    });

class WorkerDirectoryNotifier extends StateNotifier<WorkerDirectoryState> {
  WorkerDirectoryNotifier({
    List<DirectoryContactMock>? initialContacts,
    List<DirectoryEvent>? initialEvents,
    Set<String>? initialHiddenIds,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(
         WorkerDirectoryState(
           // 내 계정은 인맥 장부에 들어가지 않습니다 (검수 3).
           contacts: List<DirectoryContactMock>.from(
             (initialContacts ?? Mocks.workerContacts)
                 .where((c) => !isSelfDirectoryContact(c)),
           ),
           events: List<DirectoryEvent>.from(initialEvents ?? const []),
           hiddenIds: Set<String>.from(initialHiddenIds ?? const <String>{}),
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
      id: 'wdir-evt-${now.microsecondsSinceEpoch}-${_seq++}',
      workerId: workerId,
      type: type,
      summary: summary,
      at: now,
      fromGrade: fromGrade,
      toGrade: toGrade,
    );
    state = state.copyWith(events: [event, ...state.events]);
  }

  /// 등급 변경 — 최우선 A · 예비 B · 제외 C
  bool setGrade(String workerId, DirectoryGrade grade) {
    final contact = state.byId(workerId);
    if (contact == null || contact.grade == grade) return false;
    final from = contact.grade;
    state = state.copyWith(
      contacts: [
        for (final c in state.contacts)
          c.workerId == workerId ? c.copyWith(grade: grade) : c,
      ],
    );
    _addEvent(
      workerId: workerId,
      type: DirectoryEventType.gradeChanged,
      summary: '등급 변경 · ${from.label} ${from.code} → ${grade.label} ${grade.code}',
      fromGrade: from,
      toGrade: grade,
    );
    return true;
  }

  /// 메모 저장 — 본인만 보는 메모라 PhoneGuard를 적용하지 않습니다 (스펙 1.8)
  bool setMemo(String workerId, String memo) {
    final contact = state.byId(workerId);
    if (contact == null) return false;
    final trimmed = memo.trim();
    if (trimmed == contact.memo) return false;
    state = state.copyWith(
      contacts: [
        for (final c in state.contacts)
          c.workerId == workerId ? c.copyWith(memo: trimmed) : c,
      ],
    );
    _addEvent(
      workerId: workerId,
      type: DirectoryEventType.memoChanged,
      summary: trimmed.isEmpty ? '메모를 비웠습니다' : '메모 수정 · $trimmed',
    );
    return true;
  }

  /// 숨기기 / 숨김 해제 — 기록은 지우지 않고 본인만 숨깁니다 (되돌리기 가능)
  bool toggleHidden(String workerId) {
    final contact = state.byId(workerId);
    if (contact == null) return false;
    final hidden = state.hiddenIds.contains(workerId);
    final next = Set<String>.from(state.hiddenIds);
    if (hidden) {
      next.remove(workerId);
    } else {
      next.add(workerId);
    }
    state = state.copyWith(hiddenIds: next);
    _addEvent(
      workerId: workerId,
      type: hidden ? DirectoryEventType.shown : DirectoryEventType.hidden,
      summary: hidden ? '숨김 해제 · 목록에 다시 보입니다' : '숨김 · 기록은 그대로 남습니다',
    );
    return true;
  }

  /// 함께 일한 기술자 등록 — 기록이 있는 후보만 받습니다.
  /// 내 계정은 후보에 있어도 등록되지 않습니다 (검수 3).
  bool addWorkedContact(DirectoryContactMock contact) {
    if (isSelfDirectoryContact(contact)) return false;
    if (state.byId(contact.workerId) != null) return false;
    state = state.copyWith(contacts: [...state.contacts, contact]);
    _addEvent(
      workerId: contact.workerId,
      type: DirectoryEventType.registered,
      summary: '함께 일한 기술자로 인맥에 등록 · 공종 ${contact.tradeCode} · ${contact.techTier}',
    );
    return true;
  }

  /// 팀 초대로 연결한 기록
  void recordTeamInvite(String workerId, {required String teamName}) {
    _addEvent(
      workerId: workerId,
      type: DirectoryEventType.teamInvite,
      summary: '팀 초대 · $teamName',
    );
  }
}

/// 함께 일한 기술자 후보 — 아직 인맥 장부에 없는 사람.
/// (아무나 검색해 추가하지 않고, 함께 일한 기록이 있는 사람만 보여 줍니다)
List<DirectoryContactMock> workerWorkedCandidates({
  required List<DirectoryContactMock> contacts,
  DateTime? now,
}) {
  final t = now ?? DateTime.now();
  final today = DateTime(t.year, t.month, t.day);
  final existing = contacts.map((c) => c.nickname).toSet();
  return [
    for (final (index, candidate) in Mocks.teamInviteCandidates.indexed)
      if (!existing.contains(candidate.name) &&
          !isMySelfName(candidate.name) &&
          !isMySelfPhone(candidate.phone))
        DirectoryContactMock(
          workerId: 'w-cand-${candidate.id}',
          nickname: candidate.name,
          tradeCode: candidate.trade,
          techTier: candidate.techTier,
          phone: candidate.phone,
          grade: DirectoryGrade.reserve,
          memo: '',
          lastWorked: today.subtract(Duration(days: index + 1)),
          contractCount: 1,
        ),
  ];
}
