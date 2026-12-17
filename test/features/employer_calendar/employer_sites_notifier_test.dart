import 'package:flutter_test/flutter_test.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';

/// color_palette_20_preview.html 과 동일한 확정 HEX (1~20번)
const _previewPaletteHex = [
  '#A5B4FC',
  '#B39DDB',
  '#CE93D8',
  '#F48FB1',
  '#FFAB91',
  '#FFCC80',
  '#FFE082',
  '#FFF59D',
  '#E6EE9C',
  '#C5E1A5',
  '#A5D6A7',
  '#80CBC4',
  '#80DEEA',
  '#90CAF9',
  '#9FA8DA',
  '#B0BEC5',
  '#BCAAA4',
  '#E9C46A',
  '#C8B6E2',
  '#D4A373',
];

void main() {
  late EmployerSitesNotifier notifier;

  setUp(() {
    notifier = EmployerSitesNotifier();
  });

  tearDown(() {
    notifier.dispose();
  });

  test('SiteColorPalette HEX는 미리보기 HTML과 20색 모두 일치', () {
    expect(SiteColorPalette.paletteLength, _previewPaletteHex.length);
    for (var i = 0; i < SiteColorPalette.paletteLength; i++) {
      expect(SiteColorPalette.hexAt(i), _previewPaletteHex[i]);
    }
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
