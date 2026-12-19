import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/persistence/ok_local_codec.dart';
import 'package:order_king/core/persistence/ok_local_store.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/shared/models/ui_models.dart';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

int _dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

DateTime _fromKey(int key) =>
    DateTime(key ~/ 10000, (key % 10000) ~/ 100, key % 100);

/// 상세 설정 입력값의 허용 범위 — 빈값·0·음수·비정상 숫자를 막는 한 곳.
///
/// 화면(만원 단위)과 모델(원 단위)이 같은 기준을 쓰도록 여기서만 정합니다.
abstract final class SiteInputLimits {
  SiteInputLimits._();

  /// 등급별 필요 인원 — 정수 0~99명
  static const minHeadcount = 0;
  static const maxHeadcount = 99;

  /// 예상 일당 — 1만원 ~ 1,000만원 (만원 입력칸은 1 ~ 1,000)
  static const minDailyWageWon = 10000;
  static const maxDailyWageWon = 10000000;
  static const minDailyWageManwon = 1;
  static const maxDailyWageManwon = 1000;

  /// 자재비 — 0원 ~ 10억원 (만원 입력칸은 0 ~ 100,000)
  static const minMaterialCostWon = 0;
  static const maxMaterialCostWon = 1000000000;
  static const maxMaterialCostManwon = 100000;

  static bool isValidDailyWage(int won) =>
      won >= minDailyWageWon && won <= maxDailyWageWon;

  static bool isValidMaterialCost(int won) =>
      won >= minMaterialCostWon && won <= maxMaterialCostWon;
}

/// 공종 스케줄 편집 중 임시 칠하기 상태
class ProcessScheduleSession {
  const ProcessScheduleSession({
    required this.siteId,
    required this.siteName,
    required this.drafts,
    this.activeProcessName,
    this.isNewSite = false,
  });

  final String siteId;
  final String siteName;

  /// 공종명 → 색 인덱스·선택한 날들
  final Map<String, ProcessPaintDraft> drafts;
  final String? activeProcessName;

  /// [현장 추가] 직후 — 아직 저장되지 않은 새 현장의 팔레트 세팅.
  /// (페이지 이동 없이 달력 아래 영역만 팔레트로 바뀝니다 — 스펙 2.1.1)
  final bool isNewSite;

  ProcessPaintDraft? get activeDraft =>
      activeProcessName == null ? null : drafts[activeProcessName!];

  /// 칠한 날이 있는 공종만 (아코디언·시뮬레이션 대상)
  List<ProcessPaintDraft> get paintedDrafts =>
      drafts.values.where((d) => d.dayKeys.isNotEmpty).toList()..sort((a, b) {
        final first = a.dayKeys.isEmpty
            ? 0
            : a.dayKeys.reduce((x, y) => x < y ? x : y);
        final second = b.dayKeys.isEmpty
            ? 0
            : b.dayKeys.reduce((x, y) => x < y ? x : y);
        return first.compareTo(second);
      });

  /// 시뮬레이션 — 인건비(등급별 인원 × 일당 × 일수)
  int get laborCostWon =>
      paintedDrafts.fold(0, (sum, d) => sum + d.laborCostWon);

  /// 시뮬레이션 — 자재비 합계
  int get materialCostWon =>
      paintedDrafts.fold(0, (sum, d) => sum + d.materialCostWon);

  /// 총 공사 금액 (인건비 + 자재비)
  int get totalCostWon => laborCostWon + materialCostWon;

  /// 공종 진척도 — 칠한 공종 중 인원·일당을 넣은 비율
  int get progressPercent {
    final painted = paintedDrafts;
    if (painted.isEmpty) return 0;
    final filled = painted.where((d) => d.totalHeadcount > 0).length;
    return ((filled / painted.length) * 100).round();
  }

  /// 필요 인원이 비어 있는(0명) 공종 — 저장·확정 전에 막는 필수값 검증.
  /// (추가 검수 1: 상세 설정 필수값 누락 경로)
  List<String> get unstaffedProcessNames => [
    for (final draft in paintedDrafts)
      if (draft.totalHeadcount <= 0) draft.name,
  ];

  /// 저장([완료]·[공종 스케줄 확정]·[구인공고])을 막는 항목 — 비어 있으면 저장 가능.
  List<String> get blockingLabels {
    final issues = <String>[];
    if (paintedDrafts.isEmpty) {
      issues.add('달력에 칠한 공종');
    } else {
      final unstaffed = unstaffedProcessNames;
      if (unstaffed.isNotEmpty) {
        issues.add('필요 인원(${unstaffed.join(', ')})');
      }
    }
    return issues;
  }

  ProcessScheduleSession copyWith({
    Map<String, ProcessPaintDraft>? drafts,
    String? activeProcessName,
    bool clearActive = false,
    String? siteName,
  }) {
    return ProcessScheduleSession(
      siteId: siteId,
      siteName: siteName ?? this.siteName,
      drafts: drafts ?? this.drafts,
      activeProcessName: clearActive
          ? null
          : (activeProcessName ?? this.activeProcessName),
      isNewSite: isNewSite,
    );
  }
}

class ProcessPaintDraft {
  const ProcessPaintDraft({
    required this.name,
    required this.dayKeys,
    this.colorOverrideArgb,
    this.seniorHeadcount = 0,
    this.midHeadcount = 0,
    this.juniorHeadcount = 0,
    this.seniorWageWon = 250000,
    this.midWageWon = 200000,
    this.juniorWageWon = 150000,
    this.materialCostWon = 0,
    this.plannedDaysOverride,
  });

  final String name;

  /// null이면 공종 표준색, 있으면 사용자 지정 ARGB
  final int? colorOverrideArgb;
  final Set<int> dayKeys;

  /// 상세 설정 — 등급별 필요 인원(정수)·예상 일당·자재비 (스펙 2.1.1)
  final int seniorHeadcount;
  final int midHeadcount;
  final int juniorHeadcount;
  final int seniorWageWon;
  final int midWageWon;
  final int juniorWageWon;
  final int materialCostWon;

  /// 이미 저장된 공종을 다시 열 때 — 팔레트에서 칠한 날수(plannedDays)를
  /// 보존합니다. 다시 칠하면 지워지고 dayKeys 수를 씁니다.
  final int? plannedDaysOverride;

  int get totalHeadcount => seniorHeadcount + midHeadcount + juniorHeadcount;

  int get days => (plannedDaysOverride != null && plannedDaysOverride! > 0)
      ? plannedDaysOverride!
      : dayKeys.length;

  int get dailyLaborWon =>
      seniorHeadcount * seniorWageWon +
      midHeadcount * midWageWon +
      juniorHeadcount * juniorWageWon;

  int get laborCostWon => dailyLaborWon * (days == 0 ? 1 : days);

  int get totalCostWon => laborCostWon + materialCostWon;

  ProcessPaintDraft copyWith({
    int? colorOverrideArgb,
    bool clearColorOverride = false,
    Set<int>? dayKeys,
    int? seniorHeadcount,
    int? midHeadcount,
    int? juniorHeadcount,
    int? seniorWageWon,
    int? midWageWon,
    int? juniorWageWon,
    int? materialCostWon,
    int? plannedDaysOverride,
    bool clearPlannedDaysOverride = false,
  }) {
    return ProcessPaintDraft(
      name: name,
      colorOverrideArgb: clearColorOverride
          ? null
          : (colorOverrideArgb ?? this.colorOverrideArgb),
      dayKeys: dayKeys ?? this.dayKeys,
      seniorHeadcount: seniorHeadcount ?? this.seniorHeadcount,
      midHeadcount: midHeadcount ?? this.midHeadcount,
      juniorHeadcount: juniorHeadcount ?? this.juniorHeadcount,
      seniorWageWon: seniorWageWon ?? this.seniorWageWon,
      midWageWon: midWageWon ?? this.midWageWon,
      juniorWageWon: juniorWageWon ?? this.juniorWageWon,
      materialCostWon: materialCostWon ?? this.materialCostWon,
      plannedDaysOverride: clearPlannedDaysOverride
          ? null
          : (plannedDaysOverride ?? this.plannedDaysOverride),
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

  /// 같은 이름의 현장이 이미 있는지 — 중복 현장명 경고에 씁니다.
  /// (앞뒤 공백을 뺀 이름끼리 비교합니다)
  bool hasSiteNamed(String name) {
    final target = name.trim();
    if (target.isEmpty) return false;
    return sites.any((s) => s.siteName.trim() == target);
  }

  List<EmployerSiteMock> get sitesOnSelectedDay =>
      _daySorted(sites.where((s) => s.coversDay(selectedDate)));

  /// 달력 막대와 아래 현장 카드가 **같은 순서**가 되도록 한 기준으로 정렬합니다.
  /// (2026-12-18 팀장 직접 검수 3: 같은 날짜의 막대 순서와 아코디언 박스 순서 일치)
  static List<EmployerSiteMock> _daySorted(Iterable<EmployerSiteMock> input) {
    final list = input.toList()
      ..sort((a, b) {
        final byStart = a.startDate.compareTo(b.startDate);
        if (byStart != 0) return byStart;
        return a.siteName.compareTo(b.siteName);
      });
    return list;
  }

  /// 공종 스케줄을 칠하는 동안에는 다른 현장 막대를 숨기고
  /// 현재 작업 중인 현장만 보여 줍니다. (새 현장은 아직 저장 전이라 막대 없음)
  List<EmployerSiteMock> get calendarSites {
    final session = processSession;
    if (session == null) return _daySorted(sites);
    if (session.isNewSite) return const <EmployerSiteMock>[];
    return sites.where((s) => s.id == session.siteId).toList();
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
      expandedSiteId: clearExpanded
          ? null
          : (expandedSiteId ?? this.expandedSiteId),
      processSession: clearProcessSession
          ? null
          : (processSession ?? this.processSession),
    );
  }
}

class EmployerSitesNotifier extends StateNotifier<EmployerSitesState> {
  EmployerSitesNotifier({
    List<EmployerSiteMock>? initialSites,
    bool persist = true,
  }) : _persist = persist && initialSites == null,
       super(
         EmployerSitesState(
           sites: List<EmployerSiteMock>.from(initialSites ?? Mocks.sites),
           focusedMonth: DateTime(DateTime.now().year, DateTime.now().month),
           selectedDate: _dateOnly(DateTime.now()),
         ),
       ) {
    if (_persist) {
      // 기기에 남긴 현장이 있으면 그것으로 시작합니다 (새로고침 유지, 추가 검수 8).
      addListener((_) => _saveSoon());
      _hydrate();
    }
  }

  /// 이 기기에 남기는가 — 테스트·관리자 열람처럼 남길 필요 없을 때는 끕니다.
  final bool _persist;

  /// 저장된 값을 읽기 전에는 저장하지 않습니다(목업이 저장 값을 덮어쓰지 않게).
  bool _hydrated = false;

  /// 읽기 전에 화면이 바꾼 것이 있으면(빠른 첫 동작) 읽고 난 뒤 한 번 저장합니다.
  bool _dirtyBeforeHydrate = false;

  Future<void> _hydrate() async {
    final raw = await OkLocalStore.read(OkLocalStore.sitesKey);
    if (!mounted) return;
    if (raw is List && raw.isNotEmpty) {
      final restored = <EmployerSiteMock>[
        for (final row in raw)
          if (OkLocalCodec.siteFromJson(row) case final EmployerSiteMock site)
            site,
      ];
      if (restored.isNotEmpty) {
        // 기기에 남은 현장에 **새 목업 현장이 빠져 있으면** 함께 넣습니다.
        // (전에는 저장 값이 목업을 통째로 가려, 새로 만든 데모 현장·공종이
        //  기존 사용자 화면에는 영원히 안 보였습니다 — 2026-12-18 검수 5)
        //
        // 2026-12-19 재검수: 예전에 공고에서 만든 저장 현장(`ensureSiteFromJob`)은
        // 주소·좌표가 비어 있었다 → 같은 이름의 시드 현장·공고에서 채우고, 같은 이름의
        // 시드 현장은 중복으로 넣지 않습니다(기기에 남은 그 현장을 그대로 씁니다).
        final known = {for (final site in restored) site.id};
        final restoredNames = {
          for (final site in restored) site.siteName.trim(),
        };
        final merged = <EmployerSiteMock>[
          for (final site in restored) _backfillFromSeed(site),
          for (final site in Mocks.sites)
            if (!known.contains(site.id) &&
                !restoredNames.contains(site.siteName.trim()))
              site,
        ];
        state = state.copyWith(sites: merged);
      }
    }
    _hydrated = true;
    if (_dirtyBeforeHydrate) {
      _dirtyBeforeHydrate = false;
      _saveSoon();
    }
  }

  /// 기기에 남은 현장 중 **주소·좌표가 비어 있는 현장**을 시드에서 채웁니다
  /// (2026-12-19 재검수 — 저장 현장 시드 주소 보완).
  ///
  /// ① 같은 이름의 시드 현장(`Mocks.sites`) → ② 같은 이름의 시드 공고
  /// (`Mocks.jobPostings`)의 상세 주소·좌표 → ③ 주소에 맞는 주소 목업의 좌표.
  /// 세 곳 어디에도 없으면 그대로 둩니다.
  static EmployerSiteMock _backfillFromSeed(EmployerSiteMock site) {
    final name = site.siteName.trim();
    var address = site.address;
    var lat = site.latitude;
    var lng = site.longitude;
    if (address.trim().isEmpty) {
      for (final seed in Mocks.sites) {
        if (seed.siteName.trim() == name && seed.address.trim().isNotEmpty) {
          address = seed.address;
          lat ??= seed.latitude;
          lng ??= seed.longitude;
          break;
        }
      }
    }
    if (address.trim().isEmpty) {
      for (final job in Mocks.jobPostings) {
        if (job.siteName.trim() == name && job.addressDetail.trim().isNotEmpty) {
          address = job.addressDetail;
          lat ??= job.latitude;
          lng ??= job.longitude;
          break;
        }
      }
    }
    if (address.trim().isNotEmpty && (lat == null || lng == null)) {
      final option = Mocks.addressOptionForAddress(address.trim());
      if (option != null) {
        lat ??= option.latitude;
        lng ??= option.longitude;
      }
    }
    if (address == site.address && lat == site.latitude && lng == site.longitude) {
      return site;
    }
    return site.copyWith(address: address, latitude: lat, longitude: lng);
  }

  void _saveSoon() {
    if (!_persist) return;
    if (!_hydrated) {
      _dirtyBeforeHydrate = true;
      return;
    }
    OkLocalStore.write(
      OkLocalStore.sitesKey,
      [for (final site in state.sites) OkLocalCodec.siteToJson(site)],
    );
  }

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

  /// [현장 마감] — 공사를 끝낸 현장을 기록으로 내립니다 (추가 검수 7).
  /// 마감한 현장은 달력에 남되 배지가 '진행 중'이 아니라 '마감'입니다.
  void closeSite(String siteId) {
    if (state.isProcessScheduleMode) return;
    final now = DateTime.now();
    state = state.copyWith(
      sites: state.sites
          .map(
            (site) => site.id == siteId
                ? site.copyWith(closedAt: now)
                : site,
          )
          .toList(),
    );
  }

  /// [마감 취소] — 잘못 눌렀을 때 되돌립니다.
  void reopenSite(String siteId) {
    if (state.isProcessScheduleMode) return;
    state = state.copyWith(
      sites: state.sites
          .map(
            (site) => site.id == siteId
                ? site.copyWith(clearClosed: true)
                : site,
          )
          .toList(),
    );
  }

  /// 정산 현황(My > 정산 현황)으로 갈 때 펼 현장 —
  /// 입금을 기다리는 현장이 먼저, 없으면 오늘 현장, 그것도 없으면 첫 현장.
  EmployerSiteMock? siteToSettle(DateTime today) {
    final day = _dateOnly(today);
    for (final site in state.sites) {
      if (site.awaitingPayment) return site;
    }
    for (final site in state.sites) {
      if (site.coversDay(day) && !site.isClosed) return site;
    }
    for (final site in state.sites) {
      if (!site.isClosed) return site;
    }
    return state.sites.isEmpty ? null : state.sites.first;
  }

  /// 그 현장을 오늘 기준으로 펼치고 그 날짜를 고릅니다 (정산 현황 딥링크).
  void focusSite(String siteId, {DateTime? today}) {
    if (state.isProcessScheduleMode) return;
    final site = state.siteById(siteId);
    if (site == null) return;
    final day = _dateOnly(today ?? DateTime.now());
    final selected = day.isBefore(_dateOnly(site.startDate))
        ? _dateOnly(site.startDate)
        : (day.isAfter(_dateOnly(site.endDate))
              ? _dateOnly(site.endDate)
              : day);
    state = state.copyWith(
      selectedDate: selected,
      focusedMonth: DateTime(selected.year, selected.month),
      expandedSiteId: site.id,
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

  /// 그 달에 **걸쳐 있는** 현장들 — 달을 넘겨 이어지는 현장도 포함합니다.
  ///
  /// 색 배정과 달력 범례가 같은 기준을 쓰도록 여기 한 곳에서 셉니다.
  /// (전에는 '시작일이 그 달'인 현장만 세어, 전월에서 넘어온 현장과 색이 겹쳤습니다)
  Iterable<EmployerSiteMock> _sitesOverlappingMonth(DateTime day) {
    final mStart = DateTime(day.year, day.month, 1);
    final mEnd = DateTime(day.year, day.month + 1, 0);
    return state.sites.where(
      (s) => !s.endDate.isBefore(mStart) && !s.startDate.isAfter(mEnd),
    );
  }

  /// 같은 달 현장들이 쓰지 않은 색 순번을 차례로 배정합니다 —
  /// 현장마다 색이 겹치지 않도록(0~14, 파스텔 최종 15색 1.15).
  int _nextSiteColorIndex(Iterable<EmployerSiteMock> monthSites) {
    final used = monthSites.map((s) => s.rainbowIndex).toSet();
    for (var i = 0; i < SiteColorPalette.paletteLength; i++) {
      if (!used.contains(i)) return i;
    }
    return SiteColorPalette.nextSiteColorIndex(used.length);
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
    final start = _dateOnly(startDate);
    final end = _dateOnly(endDate);
    for (final site in state.sites) {
      if (site.siteName == siteName) {
        // 이미 있는 현장(공고 시드 현장 포함)이면 그 현장·날짜로 달력을 펴고 펼칩니다
        // (2026-12-19 재검수 — 공고와 1:1인 시드 현장이 있어도 체결 뒤 그 현장이 보이게).
        final day = _todayInRange(start, end);
        final sel = day.isBefore(site.startDate)
            ? site.startDate
            : (day.isAfter(site.endDate) ? site.endDate : day);
        state = state.copyWith(
          focusedMonth: DateTime(sel.year, sel.month),
          selectedDate: sel,
          expandedSiteId: site.id,
        );
        return site.id;
      }
    }

    final days = end.difference(start).inDays + 1;
    final monthSites = _sitesOverlappingMonth(start);
    final id =
        'site-hire-${start.millisecondsSinceEpoch}-${state.sites.length}';

    final site = EmployerSiteMock(
      id: id,
      siteName: siteName,
      startDate: start,
      endDate: end,
      rainbowIndex: _nextSiteColorIndex(monthSites),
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
      lifecycleBadge: '🚧 공종진행',
    );

    state = state.copyWith(
      sites: [site, ...state.sites],
      focusedMonth: DateTime(start.year, start.month),
      selectedDate: start,
      expandedSiteId: site.id,
    );

    return id;
  }

  /// [현장 추가] — 페이지를 넘기지 않고 달력 아래 영역만 공종 팔레트로 바꿉니다.
  /// 날짜는 오늘(선택일) 하나에서 시작하고, 칠한 첫날~마지막 날이 공사 기간이 됩니다.
  void beginNewSiteDraft(String name) {
    if (state.isProcessScheduleMode) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    // 현장을 추가하면 첫 화면은 **오늘 날짜 박스**에서 시작합니다 (검수 4).
    final today = _dateOnly(DateTime.now());
    state = state.copyWith(
      selectedDate: today,
      focusedMonth: DateTime(today.year, today.month),
      processSession: ProcessScheduleSession(
        siteId: '',
        siteName: trimmed,
        drafts: const {},
        isNewSite: true,
      ),
      clearExpanded: true,
    );
  }

  /// 팔레트 [완료] — 칠한 첫날~마지막 날을 공사 기간으로 현장을 만듭니다.
  /// 아무 날도 칠하지 않았으면 저장하지 않습니다(null).
  EmployerSiteMock? finishNewSiteDraft() {
    final session = state.processSession;
    if (session == null || !session.isNewSite) return null;

    final painted = session.paintedDrafts;
    if (painted.isEmpty) return null;
    final allDays = <DateTime>[];
    for (final draft in painted) {
      allDays.addAll(draft.dayKeys.map(_fromKey));
    }
    allDays.sort();
    final start = allDays.isEmpty
        ? _dateOnly(state.selectedDate)
        : allDays.first;
    final end = allDays.isEmpty ? start : allDays.last;

    final monthSites = _sitesOverlappingMonth(start);
    final processes = <SiteProcessMock>[];
    for (final draft in painted) {
      final days = draft.dayKeys.map(_fromKey).toList()..sort();
      processes.add(
        SiteProcessMock(
          id: 'proc-${draft.name}-${start.millisecondsSinceEpoch}',
          name: draft.name,
          colorOverrideArgb: draft.colorOverrideArgb,
          startDate: days.first,
          endDate: days.last,
          seniorHeadcount: draft.seniorHeadcount,
          midHeadcount: draft.midHeadcount,
          juniorHeadcount: draft.juniorHeadcount,
          seniorWageWon: draft.seniorWageWon,
          midWageWon: draft.midWageWon,
          juniorWageWon: draft.juniorWageWon,
          materialCostWon: draft.materialCostWon,
          plannedDays: draft.days,
        ),
      );
    }

    final span = end.difference(start).inDays + 1;
    // 예산·품수·공종별 노무비를 모두 공종 목록 하나에서 계산해
    // 팔레트 시뮬레이션 숫자와 현장 카드 숫자가 같은 식으로 나옵니다.
    final site = _withProcessTotals(
      EmployerSiteMock(
        id: 'site-${DateTime.now().millisecondsSinceEpoch}',
        siteName: session.siteName,
        startDate: start,
        endDate: end,
        rainbowIndex: _nextSiteColorIndex(monthSites),
        processes: processes,
        progressPercent: 0,
        elapsedDays: 0,
        remainingDays: span,
        activeTrade: processes.isEmpty ? '' : processes.first.name,
        lifecycleBadge: '🚧 공종진행',
      ),
      processes,
    );

    state = state.copyWith(
      sites: [site, ...state.sites],
      // 저장 뒤에도 첫 화면은 **오늘 날짜 박스** — 공사 기간 밖이면 시작일로 둡니다 (검수 4)
      selectedDate: _todayInRange(start, end),
      focusedMonth: DateTime(_todayInRange(start, end).year, _todayInRange(start, end).month),
      expandedSiteId: site.id,
      clearProcessSession: true,
    );
    return site;
  }

  /// 오늘이 그 기간 안이면 오늘, 아니면 시작일 (첫 화면 날짜 선택용)
  DateTime _todayInRange(DateTime start, DateTime end) {
    final today = _dateOnly(DateTime.now());
    if (today.isBefore(_dateOnly(start))) return _dateOnly(start);
    if (today.isAfter(_dateOnly(end))) return _dateOnly(start);
    return today;
  }

  /// 상세 설정 — 등급별 인원(정수)·예상 일당·자재비 (스펙 2.1.1)
  int _safeHeadcount(int? value, int fallback) =>
      value == null ? fallback : value.clamp(SiteInputLimits.minHeadcount, SiteInputLimits.maxHeadcount);

  int _safeWage(int? value, int fallback) =>
      value != null && SiteInputLimits.isValidDailyWage(value) ? value : fallback;

  int _safeMaterialCost(int? value, int fallback) =>
      value != null && SiteInputLimits.isValidMaterialCost(value) ? value : fallback;

  /// 상세 설정 — 등급별 인원(정수)·예상 일당·자재비 (스펙 2.1.1)
  ///
  /// 인원은 0~99 정수로, 일당은 1만원~1,000만원, 자재비는 0~10억원으로
  /// 범위를 벗어난 값은 받지 않습니다(기존 값을 유지).
  void updateDraftDetail({
    required String processName,
    int? senior,
    int? mid,
    int? junior,
    int? seniorWageWon,
    int? midWageWon,
    int? juniorWageWon,
    int? materialCostWon,
  }) {
    final session = state.processSession;
    final draft = session?.drafts[processName];
    if (session == null || draft == null) return;

    final next = draft.copyWith(
      seniorHeadcount: _safeHeadcount(senior, draft.seniorHeadcount),
      midHeadcount: _safeHeadcount(mid, draft.midHeadcount),
      juniorHeadcount: _safeHeadcount(junior, draft.juniorHeadcount),
      seniorWageWon: _safeWage(seniorWageWon, draft.seniorWageWon),
      midWageWon: _safeWage(midWageWon, draft.midWageWon),
      juniorWageWon: _safeWage(juniorWageWon, draft.juniorWageWon),
      materialCostWon: _safeMaterialCost(materialCostWon, draft.materialCostWon),
    );
    // 바뀐 것이 없으면 상태를 새로 만들지 않습니다.
    if (next.seniorHeadcount == draft.seniorHeadcount &&
        next.midHeadcount == draft.midHeadcount &&
        next.juniorHeadcount == draft.juniorHeadcount &&
        next.seniorWageWon == draft.seniorWageWon &&
        next.midWageWon == draft.midWageWon &&
        next.juniorWageWon == draft.juniorWageWon &&
        next.materialCostWon == draft.materialCostWon) {
      return;
    }

    final drafts = Map<String, ProcessPaintDraft>.from(session.drafts);
    drafts[processName] = next;
    state = state.copyWith(processSession: session.copyWith(drafts: drafts));
  }

  /// 공종 프리셋 불러오기 — 세션에 빈 공종으로 깔아 둡니다.
  void applyPresetTrades(List<String> trades) {
    final session = state.processSession;
    if (session == null) return;
    final drafts = Map<String, ProcessPaintDraft>.from(session.drafts);
    for (final name in trades) {
      drafts.putIfAbsent(
        name,
        () => ProcessPaintDraft(name: name, dayKeys: {}),
      );
    }
    state = state.copyWith(
      processSession: session.copyWith(
        drafts: drafts,
        activeProcessName: trades.isEmpty
            ? session.activeProcessName
            : trades.first,
      ),
    );
  }

  /// 팔레트에서 공종 빼기 (칠한 날도 함께 지웁니다)
  void removeDraft(String processName) {
    final session = state.processSession;
    if (session == null || !session.drafts.containsKey(processName)) return;
    final drafts = Map<String, ProcessPaintDraft>.from(session.drafts)
      ..remove(processName);
    state = state.copyWith(
      processSession: session.copyWith(
        drafts: drafts,
        clearActive: session.activeProcessName == processName,
      ),
    );
  }

  void addSite(String name) {
    if (state.isProcessScheduleMode) return;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    final start = _dateOnly(state.selectedDate);
    final monthSites = state.sites.where(
      (s) => s.startDate.year == start.year && s.startDate.month == start.month,
    );
    final nextIndex = _nextSiteColorIndex(monthSites);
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
      lifecycleBadge: '🚧 공종진행',
    );

    state = state.copyWith(
      sites: [site, ...state.sites],
      selectedDate: start,
      focusedMonth: DateTime(start.year, start.month),
      expandedSiteId: site.id,
    );
  }

  /// 구인공고 등록 → **스케줄표에도 현장·공종·인원이 함께 올라간다**
  /// (2026-12-18 팀장 직접 검수 25).
  ///
  /// · 고른 현장(siteId)이 있으면 그 현장에 공종을 더합니다.
  /// · 없으면 같은 이름의 현장을 쓰고, 그것도 없으면 새로 만듭니다.
  /// 돌려주는 값은 계약·공고가 가리킬 현장 id.
  String ensureSiteFromJob({
    String siteId = '',
    required String siteName,
    required String trade,
    required DateTime startDate,
    required DateTime endDate,
    int senior = 0,
    int mid = 0,
    int junior = 0,
    int seniorWageWon = 250000,
    int midWageWon = 200000,
    int juniorWageWon = 150000,
    // 2026-12-19 재검수 — 공고의 기본 주소·좌표를 현장에도 함께 저장합니다.
    // 전에는 주소·좌표 없이 현장만 만들어, `기존 현장 불러오기`에서 골라도
    // 주소·좌표가 비어 있었습니다.
    String address = '',
    double? latitude,
    double? longitude,
    String jobId = '',
  }) {
    final name = siteName.trim().isEmpty ? '새 현장' : siteName.trim();
    final start = _dateOnly(startDate);
    final end = _dateOnly(endDate.isBefore(startDate) ? startDate : endDate);

    // 공고에 좌표가 비어 있으면 주소 목업에서 찾아 채웁니다.
    final trimmedAddress = address.trim();
    var lat = latitude;
    var lng = longitude;
    if (trimmedAddress.isNotEmpty && (lat == null || lng == null)) {
      final option = Mocks.addressOptionForAddress(trimmedAddress);
      lat ??= option?.latitude;
      lng ??= option?.longitude;
    }

    EmployerSiteMock? target;
    if (siteId.isNotEmpty) target = state.siteById(siteId);
    if (target == null) {
      for (final s in state.sites) {
        if (s.siteName == name) {
          target = s;
          break;
        }
      }
    }

    final process = SiteProcessMock(
      id: 'proc-${trade}-${start.millisecondsSinceEpoch}',
      name: trade,
      startDate: start,
      endDate: end,
      seniorHeadcount: senior,
      midHeadcount: mid,
      juniorHeadcount: junior,
      seniorWageWon: seniorWageWon,
      midWageWon: midWageWon,
      juniorWageWon: juniorWageWon,
      plannedDays: end.difference(start).inDays + 1,
    );

    if (target != null) {
      final processes = <SiteProcessMock>[
        for (final p in target.processes)
          if (p.name != trade) p,
        process,
      ];
      final siteStart = start.isBefore(target.startDate)
          ? start
          : target.startDate;
      final siteEnd = end.isAfter(target.endDate) ? end : target.endDate;
      final updated = _withProcessTotals(
        target.copyWith(
          startDate: siteStart,
          endDate: siteEnd,
          activeTrade: trade,
          remainingDays: siteEnd.difference(siteStart).inDays + 1,
          // 예전에 주소·좌표 없이 만들어진 현장이면 공고 값으로 채워 줍니다.
          address: target.address.trim().isEmpty && trimmedAddress.isNotEmpty
              ? trimmedAddress
              : null,
          latitude: target.latitude ?? lat,
          longitude: target.longitude ?? lng,
          jobId: target.jobId.isEmpty && jobId.isNotEmpty ? jobId : null,
        ),
        processes,
      );
      state = state.copyWith(
        sites: state.sites.map((s) => s.id == target!.id ? updated : s).toList(),
      );
      return target.id;
    }

    final monthSites = _sitesOverlappingMonth(start);
    final id = 'site-job-${DateTime.now().millisecondsSinceEpoch}';
    final site = _withProcessTotals(
      EmployerSiteMock(
        id: id,
        siteName: name,
        address: trimmedAddress,
        latitude: lat,
        longitude: lng,
        startDate: start,
        endDate: end,
        rainbowIndex: _nextSiteColorIndex(monthSites),
        processes: [process],
        progressPercent: 0,
        elapsedDays: 0,
        remainingDays: end.difference(start).inDays + 1,
        activeTrade: trade,
        jobId: jobId,
        lifecycleBadge: '🚧 공종진행',
      ),
      [process],
    );
    state = state.copyWith(
      sites: [site, ...state.sites],
      focusedMonth: DateTime(start.year, start.month),
      selectedDate: _todayInRange(start, end),
    );
    return id;
  }

  /// 공종추가 → 페인팅 모드 진입 (기존 공종은 드래프트로 시드)
  void enterProcessSchedule(String siteId) {
    final site = state.siteById(siteId);
    if (site == null) return;

    final drafts = <String, ProcessPaintDraft>{};
    for (final p in site.processes) {
      final keys = <int>{};
      for (
        var d = _dateOnly(p.startDate);
        !d.isAfter(_dateOnly(p.endDate));
        d = d.add(const Duration(days: 1))
      ) {
        keys.add(_dayKey(d));
      }
      drafts[p.name] = ProcessPaintDraft(
        name: p.name,
        colorOverrideArgb: p.colorOverrideArgb,
        dayKeys: keys,
        seniorHeadcount: p.seniorHeadcount,
        midHeadcount: p.midHeadcount,
        juniorHeadcount: p.juniorHeadcount,
        seniorWageWon: p.seniorWageWon,
        midWageWon: p.midWageWon,
        juniorWageWon: p.juniorWageWon,
        materialCostWon: p.materialCostWon,
        // 팔레트에서 실제로 칠한 날수(비연속 날짜 포함)를 잃지 않게 보존
        plannedDaysOverride: p.plannedDays > 0 ? p.plannedDays : null,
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

    // 같은 공종 다시 누르면 선택 해제(= 칠한 일정 확정 표시)
    if (session.activeProcessName == processName) {
      clearActiveProcess();
      return;
    }

    final drafts = Map<String, ProcessPaintDraft>.from(session.drafts);
    if (!drafts.containsKey(processName)) {
      drafts[processName] = ProcessPaintDraft(name: processName, dayKeys: {});
    }
    state = state.copyWith(
      processSession: session.copyWith(
        drafts: drafts,
        activeProcessName: processName,
      ),
    );
  }

  /// 활성 공종 선택 해제 — 칠한 날짜는 dayKeys에 유지되고 얇은 바로 확정 표시
  void clearActiveProcess() {
    final session = state.processSession;
    if (session == null || session.activeProcessName == null) return;
    state = state.copyWith(processSession: session.copyWith(clearActive: true));
  }

  void setProcessColor(String processName, int colorOverrideArgb) {
    final session = state.processSession;
    if (session == null) return;
    final draft = session.drafts[processName];
    if (draft == null) return;

    final drafts = Map<String, ProcessPaintDraft>.from(session.drafts);
    drafts[processName] = draft.copyWith(colorOverrideArgb: colorOverrideArgb);
    state = state.copyWith(processSession: session.copyWith(drafts: drafts));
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
    drafts[active] = draft.copyWith(
      dayKeys: nextKeys,
      clearPlannedDaysOverride: true,
    );
    state = state.copyWith(
      processSession: session.copyWith(drafts: drafts),
      selectedDate: d,
      focusedMonth: DateTime(d.year, d.month),
    );
  }

  /// 드래그 지우기 — 이미 칠한 날을 드래그로 지웁니다(없으면 아무 일도 없음).
  void paintDayRemove(DateTime day) {
    final session = state.processSession;
    final active = session?.activeProcessName;
    if (session == null || active == null) return;

    final draft = session.drafts[active];
    if (draft == null) return;

    final d = _dateOnly(day);
    final key = _dayKey(d);
    if (!draft.dayKeys.contains(key)) return;

    final nextKeys = Set<int>.from(draft.dayKeys)..remove(key);
    final drafts = Map<String, ProcessPaintDraft>.from(session.drafts);
    drafts[active] = draft.copyWith(
      dayKeys: nextKeys,
      clearPlannedDaysOverride: true,
    );
    state = state.copyWith(
      processSession: session.copyWith(drafts: drafts),
      selectedDate: d,
    );
  }

  /// 드래그 칠하기 — 추가만 (지우기는 [paintDayRemove])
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
    drafts[active] = draft.copyWith(
      dayKeys: {...draft.dayKeys, key},
      clearPlannedDaysOverride: true,
    );
    state = state.copyWith(
      processSession: session.copyWith(drafts: drafts),
      selectedDate: d,
    );
  }

  /// 칠해 둔 공종(이름·시작/끝·색)을 그 현장의 공종 목록으로 옮겨 적습니다.
  ///
  /// '공종 폼 저장'과 '공종 스케줄 확정'이 **같은 변환**을 씁니다 — 두 버튼이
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
          seniorHeadcount: draft.seniorHeadcount,
          midHeadcount: draft.midHeadcount,
          juniorHeadcount: draft.juniorHeadcount,
          seniorWageWon: draft.seniorWageWon,
          midWageWon: draft.midWageWon,
          juniorWageWon: draft.juniorWageWon,
          materialCostWon: draft.materialCostWon,
          plannedDays: draft.days,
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
    return _withProcessTotals(
      site.copyWith(
        startDate: start,
        endDate: end,
        activeTrade: processes.isEmpty ? '' : processes.first.name,
        remainingDays: span,
      ),
      processes,
    );
  }

  /// 공종 목록이 바뀔 때마다 현장의 합계 숫자를 같은 계산식으로 다시 맞춥니다.
  /// - 예산(총 공사 금액) = Σ (등급별 인원 × 일수 × 일당 + 자재비)
  /// - 계획 인원·투입 품수 = Σ 공종별 인원 / 인원 × 일수
  EmployerSiteMock _withProcessTotals(
    EmployerSiteMock site,
    List<SiteProcessMock> processes,
  ) {
    var budget = 0;
    var senior = 0;
    var mid = 0;
    var junior = 0;
    var seniorManDays = 0;
    var midManDays = 0;
    var juniorManDays = 0;
    for (final p in processes) {
      budget += p.totalCostWon;
      senior += p.seniorHeadcount;
      mid += p.midHeadcount;
      junior += p.juniorHeadcount;
      seniorManDays += p.seniorHeadcount * p.days;
      midManDays += p.midHeadcount * p.days;
      juniorManDays += p.juniorHeadcount * p.days;
    }
    // 공종별 인건비 목록과 비중 Top 3 — 현장 카드의 노무비 숫자도
    // 시뮬레이션과 같은 공종 값에서 다시 계산해 어긋나지 않게 합니다.
    final byTrade = <String, int>{};
    for (final p in processes) {
      byTrade[p.name] = (byTrade[p.name] ?? 0) + p.laborCostWon;
    }
    final laborCosts = byTrade.entries
        .where((e) => e.value > 0)
        .map((e) => (trade: e.key, won: e.value))
        .toList()
      ..sort((a, b) => b.won.compareTo(a.won));
    final totalLabor = laborCosts.fold<int>(0, (a, e) => a + e.won);
    final shares = totalLabor <= 0
        ? const <({String trade, int percent})>[]
        : laborCosts
              .take(3)
              .map(
                (e) => (
                  trade: e.trade,
                  percent: ((e.won / totalLabor) * 100).floor(),
                ),
              )
              .toList();

    return site.copyWith(
      processes: processes,
      budgetWon: budget,
      seniorPlanned: senior,
      midPlanned: mid,
      juniorPlanned: junior,
      seniorManDaysPlanned: seniorManDays,
      midManDaysPlanned: midManDays,
      juniorManDaysPlanned: juniorManDays,
      laborCostsByTrade: laborCosts,
      topTradeShares: shares,
    );
  }

  /// 공종 폼 저장 — 지금 칠한 공종을 **그 현장에 바로** 적어 둡니다.
  ///
  /// 확정([saveProcessSchedule])과 달리 화면에 남아 이어서 칠할 수 있고, 저장한
  /// 공종은 현장 카드의 공종 일정표와 달력 막대에 그대로 보입니다.
  /// (템플릿으로 쌓는 일은 DB 연결 뒤에 붙입니다 — 지금은 이 현장의 공종만)
  /// 돌려주는 값: 저장된 공종 수 (0이면 칠한 것이 없어 아무것도 바뀌지 않음)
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
      sites: state.sites.map((s) => s.id == site.id ? updated : s).toList(),
    );
    return saved;
  }

  void saveProcessSchedule() {
    final session = state.processSession;
    if (session == null) return;

    state = state.copyWith(
      sites: state.sites
          .map(
            (site) => site.id == session.siteId
                ? _siteWithDrafts(site, session)
                : site,
          )
          .toList(),
      selectedDate: state.selectedDate,
      expandedSiteId: session.siteId,
      clearProcessSession: true,
    );
  }

  /// 저장된 공종의 등급별 일당·자재비 수정 — 시뮬레이션 숫자를 나중에 고칩니다.
  void updateProcessCosts({
    required String siteId,
    required String processId,
    int? seniorWageWon,
    int? midWageWon,
    int? juniorWageWon,
    int? materialCostWon,
  }) {
    state = state.copyWith(
      sites: state.sites.map((site) {
        if (site.id != siteId) return site;
        final processes = site.processes.map((p) {
          if (p.id != processId) return p;
          return p.copyWith(
            seniorWageWon: _safeWage(seniorWageWon, p.seniorWageWon),
            midWageWon: _safeWage(midWageWon, p.midWageWon),
            juniorWageWon: _safeWage(juniorWageWon, p.juniorWageWon),
            materialCostWon: _safeMaterialCost(
              materialCostWon,
              p.materialCostWon,
            ),
          );
        }).toList();
        return _withProcessTotals(site, processes);
      }).toList(),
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
        final processes = site.processes.map((p) {
          if (p.id != processId) return p;
          return p.copyWith(
            seniorHeadcount: _safeHeadcount(senior, p.seniorHeadcount),
            midHeadcount: _safeHeadcount(mid, p.midHeadcount),
            juniorHeadcount: _safeHeadcount(junior, p.juniorHeadcount),
          );
        }).toList();
        return _withProcessTotals(site, processes);
      }).toList(),
    );
  }
}

final employerSitesProvider =
    StateNotifierProvider<EmployerSitesNotifier, EmployerSitesState>(
      (ref) => EmployerSitesNotifier(),
    );

/// 공종 프리셋 — 자주 쓰는 공종 구성을 저장·불러오기 (스펙 2.1.1, `trade_presets`)
class TradePresetsNotifier extends StateNotifier<List<TradePreset>> {
  TradePresetsNotifier()
    : super(const [
        TradePreset(
          id: 'preset-residential',
          name: '주거 기본',
          trades: [
            '철거',
            '샷시',
            '설비',
            '목공',
            '전기',
            '타일',
            '도배',
            '바닥재',
            '싱크대',
            '준공청소',
          ],
        ),
        TradePreset(
          id: 'preset-commercial',
          name: '상업 기본',
          trades: [
            '철거',
            '금속',
            '설비',
            '전기',
            '에어컨',
            '소방',
            '목공',
            '유리',
            '타일',
            '도장',
            '필름',
            '간판',
            '준공청소',
          ],
        ),
      ]);

  TradePreset save({required String name, required List<String> trades}) {
    final preset = TradePreset(
      id: 'preset-${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim().isEmpty ? '내 프리셋 ${state.length + 1}' : name.trim(),
      trades: List<String>.unmodifiable(trades),
    );
    state = [...state, preset];
    return preset;
  }
}

final tradePresetsProvider =
    StateNotifierProvider<TradePresetsNotifier, List<TradePreset>>(
      (ref) => TradePresetsNotifier(),
    );

/// 현장 일지 — 날짜별 메모 한 줄 (스펙 2.1.1, v1은 텍스트만)
class WorkLogsNotifier extends StateNotifier<List<WorkLogMock>> {
  WorkLogsNotifier({bool persist = true})
    // ignore: prefer_initializing_formals
    : _persist = persist,
      super(const []) {
    if (_persist) {
      addListener((_) => _saveSoon());
      _hydrate();
    }
  }

  final bool _persist;
  bool _hydrated = false;

  Future<void> _hydrate() async {
    final raw = await OkLocalStore.read(OkLocalStore.workLogsKey);
    if (!mounted) return;
    if (raw is List && raw.isNotEmpty) {
      final restored = <WorkLogMock>[
        for (final row in raw)
          if (OkLocalCodec.workLogFromJson(row) case final WorkLogMock log) log,
      ];
      if (restored.isNotEmpty) state = restored;
    }
    _hydrated = true;
  }

  void _saveSoon() {
    if (!_persist || !_hydrated) return;
    OkLocalStore.write(
      OkLocalStore.workLogsKey,
      [for (final log in state) OkLocalCodec.workLogToJson(log)],
    );
  }

  void add({
    required String siteId,
    required DateTime date,
    required String memo,
  }) {
    final trimmed = memo.trim();
    if (trimmed.isEmpty) return;
    final day = DateTime(date.year, date.month, date.day);
    state = [
      WorkLogMock(
        id: 'log-${DateTime.now().microsecondsSinceEpoch}',
        siteId: siteId,
        date: day,
        memo: trimmed,
      ),
      ...state.where((l) => !(l.siteId == siteId && l.date == day)),
    ];
  }

  List<WorkLogMock> forSite(String siteId) => List<WorkLogMock>.unmodifiable(
    state.where((l) => l.siteId == siteId).toList()
      ..sort((a, b) => b.date.compareTo(a.date)),
  );

  /// 그 현장 그 날의 한 줄 메모 (없으면 null) — 같은 날은 하나만 남습니다.
  /// 기술자 '내 스케줄'의 현장 일지도 이 저장소를 같이 씁니다 (양방향).
  WorkLogMock? on(String siteId, DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    for (final log in state) {
      if (log.siteId == siteId && log.date == day) return log;
    }
    return null;
  }
}

final workLogsProvider =
    StateNotifierProvider<WorkLogsNotifier, List<WorkLogMock>>(
      (ref) => WorkLogsNotifier(),
    );
