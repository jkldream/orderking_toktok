import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/shared/models/ui_models.dart';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

int _dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

DateTime _fromKey(int key) =>
    DateTime(key ~/ 10000, (key % 10000) ~/ 100, key % 100);

/// 공정 스케줄 편집 중 임시 칠하기 상태
class ProcessScheduleSession {
  const ProcessScheduleSession({
    required this.siteId,
    required this.siteName,
    required this.drafts,
    this.activeProcessName,
  });

  final String siteId;
  final String siteName;

  /// 공정명 → 색 인덱스·선택한 날들
  final Map<String, ProcessPaintDraft> drafts;
  final String? activeProcessName;

  ProcessPaintDraft? get activeDraft =>
      activeProcessName == null ? null : drafts[activeProcessName!];

  ProcessScheduleSession copyWith({
    Map<String, ProcessPaintDraft>? drafts,
    String? activeProcessName,
    bool clearActive = false,
  }) {
    return ProcessScheduleSession(
      siteId: siteId,
      siteName: siteName,
      drafts: drafts ?? this.drafts,
      activeProcessName:
          clearActive ? null : (activeProcessName ?? this.activeProcessName),
    );
  }
}

class ProcessPaintDraft {
  const ProcessPaintDraft({
    required this.name,
    required this.dayKeys,
    this.colorOverrideArgb,
  });

  final String name;

  /// null이면 공정 표준색, 있으면 사용자 지정 ARGB
  final int? colorOverrideArgb;
  final Set<int> dayKeys;

  ProcessPaintDraft copyWith({
    int? colorOverrideArgb,
    bool clearColorOverride = false,
    Set<int>? dayKeys,
  }) {
    return ProcessPaintDraft(
      name: name,
      colorOverrideArgb: clearColorOverride
          ? null
          : (colorOverrideArgb ?? this.colorOverrideArgb),
      dayKeys: dayKeys ?? this.dayKeys,
    );
  }
}

class EmployerSitesState {
  EmployerSitesState({
    required this.sites,
    required this.focusedMonth,
    required this.selectedDate,
    this.expandedSiteId,
    this.processSession,
  });

  final List<EmployerSiteMock> sites;
  final DateTime focusedMonth;
  final DateTime selectedDate;
  final String? expandedSiteId;
  final ProcessScheduleSession? processSession;

  bool get isProcessScheduleMode => processSession != null;

  List<EmployerSiteMock> get sitesOnSelectedDay =>
      sites.where((s) => s.coversDay(selectedDate)).toList();

  /// 공정 모드일 때는 편집 중인 현장만 제외한 타임라인 (또는 빈 목록)
  List<EmployerSiteMock> get calendarSites {
    final session = processSession;
    if (session == null) return sites;
    return sites.where((s) => s.id != session.siteId).toList();
  }

  EmployerSiteMock? siteById(String id) {
    for (final s in sites) {
      if (s.id == id) return s;
    }
    return null;
  }

  EmployerSitesState copyWith({
    List<EmployerSiteMock>? sites,
    DateTime? focusedMonth,
    DateTime? selectedDate,
    String? expandedSiteId,
    ProcessScheduleSession? processSession,
    bool clearExpanded = false,
    bool clearProcessSession = false,
  }) {
    return EmployerSitesState(
      sites: sites ?? this.sites,
      focusedMonth: focusedMonth ?? this.focusedMonth,
      selectedDate: selectedDate ?? this.selectedDate,
      expandedSiteId:
          clearExpanded ? null : (expandedSiteId ?? this.expandedSiteId),
      processSession: clearProcessSession
          ? null
          : (processSession ?? this.processSession),
    );
  }
}

class EmployerSitesNotifier extends StateNotifier<EmployerSitesState> {
  EmployerSitesNotifier({List<EmployerSiteMock>? initialSites})
      : super(
          EmployerSitesState(
            sites: List<EmployerSiteMock>.from(initialSites ?? Mocks.sites),
            focusedMonth: DateTime(DateTime.now().year, DateTime.now().month),
            selectedDate: _dateOnly(DateTime.now()),
          ),
        );

  void selectDate(DateTime day) {
    if (state.isProcessScheduleMode) {
      paintDay(day);
      return;
    }
    final d = _dateOnly(day);
    state = state.copyWith(
      selectedDate: d,
      focusedMonth: DateTime(d.year, d.month),
      clearExpanded: true,
    );
  }

  void shiftMonth(int delta) {
    final m = DateTime(
      state.focusedMonth.year,
      state.focusedMonth.month + delta,
    );
    final sel = state.selectedDate;
    final inMonth = sel.year == m.year && sel.month == m.month;
    state = state.copyWith(
      focusedMonth: m,
      selectedDate: inMonth ? sel : DateTime(m.year, m.month, 1),
      clearExpanded: state.isProcessScheduleMode ? false : true,
    );
  }

  void toggleExpanded(String siteId) {
    if (state.isProcessScheduleMode) return;
    if (state.expandedSiteId == siteId) {
      state = state.copyWith(clearExpanded: true);
    } else {
      state = state.copyWith(expandedSiteId: siteId);
    }
  }

  void deleteSite(String siteId) {
    if (state.isProcessScheduleMode) return;
    final next = state.sites.where((s) => s.id != siteId).toList();
    state = state.copyWith(
      sites: next,
      clearExpanded: state.expandedSiteId == siteId,
    );
  }

  void updateSiteDetails({
    required String siteId,
    required String siteName,
    required String address,
    required String clientName,
    required String clientPhone,
  }) {
    if (state.isProcessScheduleMode) return;
    final trimmed = siteName.trim();
    if (trimmed.isEmpty) return;

    state = state.copyWith(
      sites: state.sites.map((site) {
        if (site.id != siteId) return site;
        return site.copyWith(
          siteName: trimmed,
          address: address.trim(),
          clientName: clientName.trim(),
          clientPhone: clientPhone.trim(),
        );
      }).toList(),
    );
  }

  void setSiteColor(String siteId, int colorIndex) {
    if (state.isProcessScheduleMode) return;
    state = state.copyWith(
      sites: state.sites.map((site) {
        if (site.id != siteId) return site;
        return site.copyWith(
          rainbowIndex: SiteColorPalette.normalizeIndex(colorIndex),
        );
      }).toList(),
    );
  }

  /// 채용으로 공고의 현장이 스케줄에 올라온다.
  ///
  /// 같은 이름의 현장이 이미 있으면 그대로 쓰고, 없으면 공고의 기간·공종으로
  /// 새 현장을 만들어 그 달을 펴 둡니다. 돌려주는 값은 계약이 가리킬 현장 id.
  String ensureSiteForHire({
    required String siteName,
    required DateTime startDate,
    required DateTime endDate,
    required String trade,
    int senior = 0,
    int mid = 0,
    int junior = 0,
  }) {
    for (final site in state.sites) {
      if (site.siteName == siteName) return site.id;
    }

    final start = _dateOnly(startDate);
    final end = _dateOnly(endDate);
    final days = end.difference(start).inDays + 1;
    final monthSites = state.sites.where(
      (s) => s.startDate.year == start.year && s.startDate.month == start.month,
    );
    final id =
        'site-hire-${start.millisecondsSinceEpoch}-${state.sites.length}';

    final site = EmployerSiteMock(
      id: id,
      siteName: siteName,
      startDate: start,
      endDate: end,
      rainbowIndex: SiteColorPalette.nextSiteColorIndex(monthSites.length),
      processes: [
        SiteProcessMock(
          id: 'proc-hire-$id',
          name: trade,
          startDate: start,
          endDate: end,
          seniorHeadcount: senior,
          midHeadcount: mid,
          juniorHeadcount: junior,
        ),
      ],
      progressPercent: 0,
      elapsedDays: 0,
      remainingDays: days,
      activeTrade: trade,
      seniorPlanned: senior,
      midPlanned: mid,
      juniorPlanned: junior,
      seniorManDaysPlanned: senior * days,
      midManDaysPlanned: mid * days,
      juniorManDaysPlanned: junior * days,
      lifecycleBadge: '🚧 공정진행',
    );

    state = state.copyWith(
      sites: [site, ...state.sites],
      focusedMonth: DateTime(start.year, start.month),
      selectedDate: start,
      expandedSiteId: site.id,
    );

    return id;
  }

  void addSite(String name) {
    if (state.isProcessScheduleMode) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    final start = _dateOnly(state.selectedDate);
    final monthSites = state.sites.where(
      (s) =>
          s.startDate.year == start.year && s.startDate.month == start.month,
    );
    final nextIndex = SiteColorPalette.nextSiteColorIndex(monthSites.length);
    final site = EmployerSiteMock(
      id: 'site-${DateTime.now().millisecondsSinceEpoch}',
      siteName: trimmed,
      startDate: start,
      endDate: start.add(const Duration(days: 6)),
      rainbowIndex: nextIndex,
      processes: const [],
      progressPercent: 0,
      elapsedDays: 0,
      remainingDays: 7,
      activeTrade: '',
      lifecycleBadge: '🚧 공정진행',
    );

    state = state.copyWith(
      sites: [site, ...state.sites],
      selectedDate: start,
      focusedMonth: DateTime(start.year, start.month),
      expandedSiteId: site.id,
    );
  }

  /// 공정추가 → 페인팅 모드 진입 (기존 공정은 드래프트로 시드)
  void enterProcessSchedule(String siteId) {
    final site = state.siteById(siteId);
    if (site == null) return;

    final drafts = <String, ProcessPaintDraft>{};
    for (final p in site.processes) {
      final keys = <int>{};
      for (var d = _dateOnly(p.startDate);
          !d.isAfter(_dateOnly(p.endDate));
          d = d.add(const Duration(days: 1))) {
        keys.add(_dayKey(d));
      }
      drafts[p.name] = ProcessPaintDraft(
        name: p.name,
        colorOverrideArgb: p.colorOverrideArgb,
        dayKeys: keys,
      );
    }

    state = state.copyWith(
      processSession: ProcessScheduleSession(
        siteId: site.id,
        siteName: site.siteName,
        drafts: drafts,
        activeProcessName: drafts.isEmpty ? null : drafts.keys.first,
      ),
      focusedMonth: DateTime(site.startDate.year, site.startDate.month),
      clearExpanded: true,
    );
  }

  void exitProcessSchedule() {
    state = state.copyWith(clearProcessSession: true);
  }

  void selectProcessToPaint(String processName) {
    final session = state.processSession;
    if (session == null) return;

    // 같은 공정 다시 누르면 선택 해제(= 칠한 일정 확정 표시)
    if (session.activeProcessName == processName) {
      clearActiveProcess();
      return;
    }

    final drafts = Map<String, ProcessPaintDraft>.from(session.drafts);
    if (!drafts.containsKey(processName)) {
      drafts[processName] = ProcessPaintDraft(
        name: processName,
        dayKeys: {},
      );
    }
    state = state.copyWith(
      processSession: session.copyWith(
        drafts: drafts,
        activeProcessName: processName,
      ),
    );
  }

  /// 활성 공정 선택 해제 — 칠한 날짜는 dayKeys에 유지되고 얇은 바로 확정 표시
  void clearActiveProcess() {
    final session = state.processSession;
    if (session == null || session.activeProcessName == null) return;
    state = state.copyWith(
      processSession: session.copyWith(clearActive: true),
    );
  }

  void setProcessColor(String processName, int colorOverrideArgb) {
    final session = state.processSession;
    if (session == null) return;
    final draft = session.drafts[processName];
    if (draft == null) return;

    final drafts = Map<String, ProcessPaintDraft>.from(session.drafts);
    drafts[processName] =
        draft.copyWith(colorOverrideArgb: colorOverrideArgb);
    state = state.copyWith(
      processSession: session.copyWith(drafts: drafts),
    );
  }

  void paintDay(DateTime day) {
    final session = state.processSession;
    final active = session?.activeProcessName;
    if (session == null || active == null) return;

    final draft = session.drafts[active];
    if (draft == null) return;

    final d = _dateOnly(day);
    final key = _dayKey(d);
    final nextKeys = Set<int>.from(draft.dayKeys);
    if (nextKeys.contains(key)) {
      nextKeys.remove(key);
    } else {
      nextKeys.add(key);
    }

    final drafts = Map<String, ProcessPaintDraft>.from(session.drafts);
    drafts[active] = draft.copyWith(dayKeys: nextKeys);
    state = state.copyWith(
      processSession: session.copyWith(drafts: drafts),
      selectedDate: d,
      focusedMonth: DateTime(d.year, d.month),
    );
  }

  /// 드래그 칠하기 — 토글이 아니라 추가만
  void paintDayAdd(DateTime day) {
    final session = state.processSession;
    final active = session?.activeProcessName;
    if (session == null || active == null) return;

    final draft = session.drafts[active];
    if (draft == null) return;

    final d = _dateOnly(day);
    final key = _dayKey(d);
    if (draft.dayKeys.contains(key)) return;

    final drafts = Map<String, ProcessPaintDraft>.from(session.drafts);
    drafts[active] = draft.copyWith(dayKeys: {...draft.dayKeys, key});
    state = state.copyWith(
      processSession: session.copyWith(drafts: drafts),
      selectedDate: d,
    );
  }

  /// 칠해 둔 공정(이름·시작/끝·색)을 그 현장의 공정 목록으로 옮겨 적습니다.
  ///
  /// '공정 폼 저장'과 '공정 스케줄 확정'이 **같은 변환**을 씁니다 — 두 버튼이
  /// 다른 결과를 만들지 않게 한 곳에 둡니다.
  EmployerSiteMock _siteWithDrafts(
    EmployerSiteMock site,
    ProcessScheduleSession session,
  ) {
    final processes = <SiteProcessMock>[];
    DateTime? siteStart;
    DateTime? siteEnd;

    for (final draft in session.drafts.values) {
      if (draft.dayKeys.isEmpty) continue;
      final days = draft.dayKeys.map(_fromKey).toList()..sort();
      final start = days.first;
      final end = days.last;
      SiteProcessMock? prev;
      for (final p in site.processes) {
        if (p.name == draft.name) {
          prev = p;
          break;
        }
      }
      processes.add(
        SiteProcessMock(
          id: prev?.id ?? 'proc-${draft.name}-${start.millisecondsSinceEpoch}',
          name: draft.name,
          colorOverrideArgb: draft.colorOverrideArgb,
          startDate: start,
          endDate: end,
          seniorHeadcount: prev?.seniorHeadcount ?? 0,
          midHeadcount: prev?.midHeadcount ?? 0,
          juniorHeadcount: prev?.juniorHeadcount ?? 0,
        ),
      );
      siteStart = siteStart == null || start.isBefore(siteStart)
          ? start
          : siteStart;
      siteEnd = siteEnd == null || end.isAfter(siteEnd) ? end : siteEnd;
    }

    final start = siteStart ?? site.startDate;
    final end = siteEnd ?? site.endDate;
    final span = end.difference(start).inDays + 1;
    return site.copyWith(
      processes: processes,
      startDate: start,
      endDate: end,
      activeTrade: processes.isEmpty ? '' : processes.first.name,
      remainingDays: span,
    );
  }

  /// 공정 폼 저장 — 지금 칠한 공정을 **그 현장에 바로** 적어 둡니다.
  ///
  /// 확정([saveProcessSchedule])과 달리 화면에 남아 이어서 칠할 수 있고, 저장한
  /// 공정은 현장 카드의 공정 일정표와 달력 막대에 그대로 보입니다.
  /// (템플릿으로 쌓는 일은 DB 연결 뒤에 붙입니다 — 지금은 이 현장의 공정만)
  /// 돌려주는 값: 저장된 공정 수 (0이면 칠한 것이 없어 아무것도 바뀌지 않음)
  int saveProcessForm() {
    final session = state.processSession;
    if (session == null) return 0;
    final site = state.siteById(session.siteId);
    if (site == null) return 0;

    final updated = _siteWithDrafts(site, session);
    final saved = updated.processes.length;
    if (saved == 0 && site.processes.isNotEmpty) {
      // 아무것도 안 칠았으면 기존 일정을 지우지 않습니다.
      return 0;
    }

    state = state.copyWith(
      sites: state.sites
          .map((s) => s.id == site.id ? updated : s)
          .toList(),
    );
    return saved;
  }

  void saveProcessSchedule() {
    final session = state.processSession;
    if (session == null) return;

    state = state.copyWith(
      sites: state.sites
          .map((site) => site.id == session.siteId
              ? _siteWithDrafts(site, session)
              : site)
          .toList(),
      selectedDate: state.selectedDate,
      expandedSiteId: session.siteId,
      clearProcessSession: true,
    );
  }

  void updateProcessHeadcount({
    required String siteId,
    required String processId,
    int? senior,
    int? mid,
    int? junior,
  }) {
    state = state.copyWith(
      sites: state.sites.map((site) {
        if (site.id != siteId) return site;
        return site.copyWith(
          processes: site.processes.map((p) {
            if (p.id != processId) return p;
            return p.copyWith(
              seniorHeadcount: senior,
              midHeadcount: mid,
              juniorHeadcount: junior,
            );
          }).toList(),
        );
      }).toList(),
    );
  }
}

final employerSitesProvider =
    StateNotifierProvider<EmployerSitesNotifier, EmployerSitesState>(
  (ref) => EmployerSitesNotifier(),
);
