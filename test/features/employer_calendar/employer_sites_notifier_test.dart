import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';

/// 파스텔 최종 15색 팔레트 (스펙 1.15 v1.12.1 확정 — 배경 HEX, 01~15번)
const _previewPaletteHex = [
  '#FFE4E6', // 01 로즈
  '#E0F2FE', // 02 스카이
  '#DCFCE7', // 03 민트그린
  '#EAE6FF', // 04 라벤더
  '#FFEDD5', // 05 코랄
  '#CCFBF1', // 06 틸
  '#FCE7F3', // 07 핑크
  '#ECFCCB', // 08 라임
  '#FFE8DF', // 09 피치
  '#D1FAE5', // 10 에메랄드
  '#FEF9C3', // 11 머스타드
  '#DBEAFE', // 12 블루
  '#F5EFE6', // 13 모래색
  '#CFFAFE', // 14 시안
  '#E2E8F0', // 15 슬레이트
];

/// 같은 계열 진한 글자 HEX (01~15번)
const _previewInkHex = [
  '#881337',
  '#0C4A6E',
  '#14532D',
  '#3B277A',
  '#7C2D12',
  '#134E4A',
  '#831843',
  '#365314',
  '#7F2315',
  '#064E3B',
  '#713F12',
  '#1E3A8A',
  '#4A3728',
  '#164E63',
  '#1E293B',
];

void main() {
  late EmployerSitesNotifier notifier;

  setUp(() {
    notifier = EmployerSitesNotifier();
  });

  tearDown(() {
    notifier.dispose();
  });

  test('SiteColorPalette HEX는 확정 15색 배경·진한 글자와 모두 일치', () {
    expect(SiteColorPalette.paletteLength, 15);
    expect(_previewPaletteHex, hasLength(15));
    for (var i = 0; i < SiteColorPalette.paletteLength; i++) {
      expect(SiteColorPalette.hexAt(i), _previewPaletteHex[i]);
      expect(SiteColorPalette.inkHexAt(i), _previewInkHex[i]);
    }
    // 15색 모두 고유하고 흰 글자(#FFFFFF)가 없다.
    expect(SiteColorPalette.colors.map((c) => c.toARGB32()).toSet(), hasLength(15));
    expect(
      SiteColorPalette.inks.where((c) => c.toARGB32() == 0xFFFFFFFF),
      isEmpty,
    );
    // 순번 0~14 모듈로 — 15 다음은 0으로 돌아온다.
    expect(SiteColorPalette.normalizeIndex(15), 0);
    expect(SiteColorPalette.normalizeIndex(14), 14);
    expect(SiteColorPalette.at(15).toARGB32(), SiteColorPalette.at(0).toARGB32());
  });

  test('초기 선택일은 오늘이고 오늘 현장이 있다', () {
    final today = DateTime.now();
    final sel = notifier.state.selectedDate;
    expect(sel.year, today.year);
    expect(sel.month, today.month);
    expect(sel.day, today.day);
    expect(notifier.state.sitesOnSelectedDay, isNotEmpty);
  });

  test('addSite는 선택일에 등록하고 상세를 연다', () {
    final pick = DateTime(2030, 6, 15);
    notifier.selectDate(pick);
    notifier.addSite('테스트 신축 현장');

    expect(notifier.state.sites.length, greaterThan(0));
    final added = notifier.state.sites.first;
    expect(added.siteName, '테스트 신축 현장');
    expect(added.startDate.year, pick.year);
    expect(added.startDate.month, pick.month);
    expect(added.startDate.day, pick.day);
    expect(added.hasProcesses, isFalse);
    expect(added.rainbowIndex, 0);
    expect(notifier.state.expandedSiteId, added.id);
  });

  test('같은 달 두 번째 현장은 팔레트 2번째 색(index 1)', () {
    final pick = DateTime(2030, 8, 10);
    notifier.selectDate(pick);
    notifier.addSite('첫 현장');
    notifier.addSite('둘째 현장');

    final second = notifier.state.sites.firstWhere((s) => s.siteName == '둘째 현장');
    expect(second.rainbowIndex, 1);
  });

  test('다른 달 첫 현장은 색 인덱스 0으로 리셋', () {
    notifier.selectDate(DateTime(2030, 9, 1));
    notifier.addSite('9월 현장');

    notifier.selectDate(DateTime(2030, 10, 1));
    notifier.addSite('10월 현장');

    final oct = notifier.state.sites.firstWhere((s) => s.siteName == '10월 현장');
    expect(oct.rainbowIndex, 0);
  });

  test('setSiteColor는 현장 색 인덱스를 변경한다', () {
    final id = notifier.state.sites.first.id;
    notifier.setSiteColor(id, 7);
    expect(notifier.state.siteById(id)!.colorIndex, 7);
  });

  test('공정 스케줄 모드에서 칠하고 저장하면 공정이 생긴다', () {
    final site = notifier.state.sites.firstWhere((s) => !s.hasProcesses);
    notifier.enterProcessSchedule(site.id);
    expect(notifier.state.isProcessScheduleMode, isTrue);

    notifier.selectProcessToPaint('철거');
    final day = DateTime.now().add(const Duration(days: 2));
    notifier.paintDay(day);
    notifier.paintDayAdd(day.add(const Duration(days: 1)));
    notifier.saveProcessSchedule();

    expect(notifier.state.isProcessScheduleMode, isFalse);
    final updated = notifier.state.siteById(site.id)!;
    expect(updated.hasProcesses, isTrue);
    expect(updated.processes.any((p) => p.name == '철거'), isTrue);
  });

  test('deleteSite는 목록에서 제거하고 펼침을 닫는다', () {
    final id = notifier.state.sites.first.id;
    notifier.toggleExpanded(id);
    expect(notifier.state.expandedSiteId, id);

    notifier.deleteSite(id);
    expect(notifier.state.sites.any((s) => s.id == id), isFalse);
    expect(notifier.state.expandedSiteId, isNull);
  });

  test('updateSiteDetails는 현장명·주소·고객을 갱신한다', () {
    final id = notifier.state.sites.first.id;
    notifier.updateSiteDetails(
      siteId: id,
      siteName: '수정된 현장',
      address: '서울시 테스트구 1',
      clientName: '담당자',
      clientPhone: '010-0000-0000',
    );
    final updated = notifier.state.siteById(id)!;
    expect(updated.siteName, '수정된 현장');
    expect(updated.address, '서울시 테스트구 1');
    expect(updated.clientName, '담당자');
    expect(updated.clientPhone, '010-0000-0000');
  });

  test('빈 이름은 추가되지 않는다', () {
    final before = notifier.state.sites.length;
    notifier.addSite('  ');
    expect(notifier.state.sites.length, before);
  });
}
