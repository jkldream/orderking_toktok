// ─────────────────────────────────────────────────────────────────────
// 오더킹 데모(가상) 데이터 — 이 파일 하나에 모두 모아 두었습니다.
//
//  ★ 실제 Supabase에 연결할 때는 **lib/core/mocks/ 폴더만 지우면** 됩니다.
//     (화면 코드는 Mocks.xxx 로만 읽습니다)
//
//  · 아래 kUseMockData 를 false 로 바꾸면 기록형 데모 데이터는
//    빈 목록으로 시작합니다. (UI 옵션 목록은 그대로 남습니다)
//  · 필드 이름은 스키마 초안(/workspace/orderking/db/001_core_schema_v1.sql)을
//    보고 지었고, 어긋난 항목은 README 의 '스키마 대조 메모'에 적어 두었습니다.
// ─────────────────────────────────────────────────────────────────────
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/features/common/job_board/application/job_report_models.dart';
import 'package:order_king/features/common/notifications/application/notification_models.dart';
import 'package:order_king/features/worker/dashboard/application/worker_shift_builder.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 데모 모드 스위치. DB를 붙이면 false 로.
const bool kUseMockData = true;

/// 화면이 데모 데이터를 읽는 단 하나의 창구.
abstract final class Mocks {
  Mocks._();

  // ── 업체 스케줄(달력·현장 카드) ───────────────────────────────────
  /// 달력 막대·현장 카드가 함께 쓰는 현장 목록 (오늘 기준 상대 일자)
  static List<EmployerSiteMock> get sites =>
      kUseMockData ? _sites() : const <EmployerSiteMock>[];

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  static DateTime _add(DateTime d, int days) => d.add(Duration(days: days));

  /// 이번 달 n일 (출역 목업과 계약이 같은 날짜를 쓰도록 한 곳에서 만듭니다).
  /// 달 말에 앱을 열어도 이번 달 안에 머물도록 '오늘 기준 상대 일자'가 아니라
  /// **이번 달 고정 날짜**를 씁니다.
  static DateTime _monthDay(int n) {
    final t = _today();
    return DateTime(t.year, t.month, n);
  }

  /// 지난달 n일 — 달을 넘겨 이어지는 현장(전월 막대)을 만들 때 씁니다.
  /// (DateTime이 0월을 지난해 12월로 바꿔 줍니다)
  static DateTime _prevMonthDay(int n) {
    final t = _today();
    return DateTime(t.year, t.month - 1, n);
  }

  /// 업체 스케줄 목업 현장 (.cursorrules 규칙 7) — 오늘 기준 상대 일자
  static List<EmployerSiteMock> _sites() {
    final t = _today();
    return [
      EmployerSiteMock(
        id: 'site-1',
        siteName: '강남 자이 아파트 인테리어',
        address: '서울시 강남구 역삼동 123-45',
        latitude: 37.5006,
        longitude: 127.0366,
        clientName: '홍길동',
        clientPhone: '010-568-5862',
        startDate: _add(t, -2),
        endDate: _add(t, 13),
        rainbowIndex: 0,
        processes: [
          // 현실적으로 공종 기간이 거의 겹치지 않게 순차 배치
          SiteProcessMock(
            id: 'proc-1a',
            name: '목공',
            startDate: _add(t, -2),
            endDate: _add(t, 2),
            seniorHeadcount: 2,
            midHeadcount: 1,
          ),
          SiteProcessMock(
            id: 'proc-1b',
            name: '전기',
            startDate: _add(t, 3),
            endDate: _add(t, 6),
            seniorHeadcount: 1,
            midHeadcount: 1,
          ),
          SiteProcessMock(
            id: 'proc-1c',
            name: '타일',
            startDate: _add(t, 7),
            endDate: _add(t, 11),
            midHeadcount: 1,
            juniorHeadcount: 1,
          ),
          SiteProcessMock(
            id: 'proc-1d',
            name: '도장',
            startDate: _add(t, 12),
            endDate: _add(t, 13),
          ),
        ],
        progressPercent: 50,
        elapsedDays: 3,
        remainingDays: 13,
        activeTrade: '목공',
        headcountToday: 3,
        seniorActual: 2,
        seniorPlanned: 2,
        midActual: 1,
        midPlanned: 2,
        juniorActual: 0,
        juniorPlanned: 1,
        seniorManDaysActual: 3,
        seniorManDaysPlanned: 10,
        midManDaysActual: 2,
        midManDaysPlanned: 5,
        juniorManDaysActual: 2,
        juniorManDaysPlanned: 5,
        budgetWon: 50000000,
        spentWon: 25000000,
        laborCostsByTrade: const [
          (trade: '목공', won: 2000000),
          (trade: '전기', won: 1250000),
          (trade: '타일', won: 1000000),
        ],
        topTradeShares: const [
          (trade: '목공', percent: 45),
          (trade: '전기', percent: 30),
          (trade: '타일', percent: 15),
        ],
        confirmedProcessNames: const ['목공', '전기'],
        waitingApplicants: 3,
        acceptedContacts: 1,
        lifecycleBadge: '🚧 공종진행',
      ),
      EmployerSiteMock(
        id: 'site-2',
        siteName: '분당 정자 오피스',
        address: '경기도 성남시 분당구 정자동 88',
        latitude: 37.3670,
        longitude: 127.1080,
        clientName: '김사장',
        clientPhone: '010-2222-3333',
        startDate: _add(t, -7),
        endDate: _add(t, 0),
        rainbowIndex: 1,
        processes: [
          SiteProcessMock(
            id: 'proc-2a',
            name: '타일',
            startDate: _add(t, -7),
            endDate: _add(t, 0),
            seniorHeadcount: 1,
            midHeadcount: 1,
          ),
        ],
        progressPercent: 70,
        elapsedDays: 8,
        remainingDays: 0,
        activeTrade: '타일',
        headcountToday: 3,
        seniorActual: 1,
        seniorPlanned: 1,
        midActual: 1,
        midPlanned: 2,
        juniorActual: 0,
        juniorPlanned: 1,
        budgetWon: 8000000,
        spentWon: 5600000,
        laborCostsByTrade: const [
          (trade: '타일', won: 4000000),
          (trade: '전기', won: 1600000),
        ],
        topTradeShares: const [
          (trade: '타일', percent: 50),
          (trade: '전기', percent: 30),
        ],
        confirmedProcessNames: const ['타일'],
        waitingApplicants: 0,
        acceptedContacts: 2,
        lifecycleBadge: '💸 입금대기',
        awaitingPayment: true,
      ),
      EmployerSiteMock(
        id: 'site-3',
        siteName: '마포 망원 상가',
        address: '서울시 마포구 망원동 45-1',
        latitude: 37.5560,
        longitude: 126.9010,
        clientName: '이대표',
        clientPhone: '010-4444-5555',
        startDate: _add(t, 2),
        endDate: _add(t, 10),
        rainbowIndex: 2,
        processes: const [],
        progressPercent: 10,
        elapsedDays: 0,
        remainingDays: 9,
        activeTrade: '철거',
        headcountToday: 0,
        seniorActual: 0,
        seniorPlanned: 1,
        midActual: 0,
        midPlanned: 2,
        juniorActual: 0,
        juniorPlanned: 2,
        budgetWon: 5000000,
        spentWon: 0,
        laborCostsByTrade: const [],
        topTradeShares: const [
          (trade: '철거', percent: 60),
          (trade: '폐기물', percent: 20),
        ],
        confirmedProcessNames: const [],
        waitingApplicants: 5,
        acceptedContacts: 0,
        lifecycleBadge: '🚧 공종진행',
      ),
      EmployerSiteMock(
        id: 'site-4',
        siteName: '송파 잠실 주상복합',
        address: '서울시 송파구 잠실동 10',
        latitude: 37.5133,
        longitude: 127.1000,
        clientName: '박팀장',
        clientPhone: '010-7777-8888',
        startDate: _add(t, -16),
        endDate: _add(t, -5),
        rainbowIndex: 3,
        processes: [
          SiteProcessMock(
            id: 'proc-4a',
            name: '도장',
            startDate: _add(t, -16),
            endDate: _add(t, -5),
            seniorHeadcount: 2,
            midHeadcount: 2,
            juniorHeadcount: 1,
          ),
        ],
        progressPercent: 100,
        elapsedDays: 12,
        remainingDays: 0,
        activeTrade: '도장',
        headcountToday: 0,
        seniorActual: 2,
        seniorPlanned: 2,
        midActual: 2,
        midPlanned: 2,
        juniorActual: 1,
        juniorPlanned: 1,
        budgetWon: 15000000,
        spentWon: 14800000,
        laborCostsByTrade: const [
          (trade: '도장', won: 5250000),
          (trade: '도배', won: 4500000),
          (trade: '바닥재', won: 3000000),
        ],
        topTradeShares: const [
          (trade: '도장', percent: 35),
          (trade: '도배', percent: 30),
          (trade: '바닥재', percent: 20),
        ],
        confirmedProcessNames: const ['도장'],
        waitingApplicants: 0,
        acceptedContacts: 4,
        lifecycleBadge: '🏅 평가완료',
      ),
      // ── 달을 넘겨 이어지는 현장 2곳 ────────────────────────────────
      // 달력에서 ‹ 로 지난달을 열었을 때도 **막대가 보이도록** 지난달에 걸친
      // 공사를 둡니다. (구름이 2차 검수 1.5: 전월 막대 미표시)
      //  · site-m1: 지난달 24일 ~ 이번 달 6일 — 11월 끝과 12월 초에 막대가 이어집니다
      //  · site-m2: 지난달 3일 ~ 22일 — 지난달 안에서 끝난 공사
      EmployerSiteMock(
        id: 'site-m1',
        siteName: '평택 고덕 신축 목공',
        address: '평택시 고덕면 해창리 21',
        latitude: 36.9921,
        longitude: 127.1129,
        clientName: '한소장',
        clientPhone: '010-4455-6677',
        startDate: _prevMonthDay(24),
        endDate: _monthDay(6),
        rainbowIndex: 7,
        processes: [
          SiteProcessMock(
            id: 'proc-m1a',
            name: '목공',
            startDate: _prevMonthDay(24),
            endDate: _monthDay(6),
            seniorHeadcount: 2,
          ),
        ],
        progressPercent: 45,
        elapsedDays: 9,
        remainingDays: 5,
        activeTrade: '목공',
        seniorActual: 2,
        seniorPlanned: 2,
        seniorManDaysActual: 9,
        seniorManDaysPlanned: 14,
        budgetWon: 18000000,
        spentWon: 7200000,
        laborCostsByTrade: const [(trade: '목공', won: 4680000)],
        topTradeShares: const [(trade: '목공', percent: 100)],
        confirmedProcessNames: const ['목공'],
        acceptedContacts: 2,
        lifecycleBadge: '🚧 공종진행',
      ),
      EmployerSiteMock(
        id: 'site-m2',
        siteName: '용인 기흥 물류창고 목공',
        address: '용인시 기흥구 영덕동 77',
        latitude: 37.2750,
        longitude: 127.1150,
        clientName: '서소장',
        clientPhone: '010-9911-2233',
        startDate: _prevMonthDay(3),
        endDate: _prevMonthDay(22),
        rainbowIndex: 8,
        processes: [
          SiteProcessMock(
            id: 'proc-m2a',
            name: '목공',
            startDate: _prevMonthDay(3),
            endDate: _prevMonthDay(22),
            seniorHeadcount: 1,
            midHeadcount: 1,
          ),
        ],
        progressPercent: 100,
        elapsedDays: 20,
        remainingDays: 0,
        activeTrade: '목공',
        seniorActual: 1,
        seniorPlanned: 1,
        midActual: 1,
        midPlanned: 1,
        seniorManDaysActual: 20,
        seniorManDaysPlanned: 20,
        midManDaysActual: 20,
        midManDaysPlanned: 20,
        budgetWon: 22000000,
        spentWon: 21000000,
        laborCostsByTrade: const [(trade: '목공', won: 7800000)],
        topTradeShares: const [(trade: '목공', percent: 100)],
        confirmedProcessNames: const ['목공'],
        acceptedContacts: 1,
        lifecycleBadge: '🏅 평가완료',
      ),
      // ── 팀 계약 현장 — 기술자 '봉담 목수팀'이 체결한 팀 현장 ──
      // 팀 달력(`initialTeamCalendar`)의 `team-contract-1`과 **같은 현장( siteId )**입니다.
      // 그래야 업체 인력배치·현장 카드·기술자 팀 화면이 같은 팀장·같은 등급별 인원
      // (기공 2 · 준공 1 · 초공 1)을 보여 줍니다 (스펙 3.3).
      EmployerSiteMock(
        id: 'site-t1',
        siteName: '봉담 다가구주택 목공',
        address: '화성시 봉담읍 수영리 21-3',
        latitude: 37.2189,
        longitude: 126.9469,
        clientName: '윤소장',
        clientPhone: '010-6622-4411',
        startDate: _add(t, -3),
        endDate: _add(t, 2),
        rainbowIndex: 9,
        processes: [
          SiteProcessMock(
            id: 'proc-t1a',
            name: '목공',
            startDate: _add(t, -3),
            endDate: _add(t, 2),
            seniorHeadcount: 2,
            midHeadcount: 1,
            juniorHeadcount: 1,
            seniorWageWon: 260000,
            midWageWon: 240000,
            juniorWageWon: 200000,
          ),
        ],
        progressPercent: 50,
        elapsedDays: 4,
        remainingDays: 2,
        activeTrade: '목공',
        headcountToday: 4,
        seniorActual: 2,
        seniorPlanned: 2,
        midActual: 1,
        midPlanned: 1,
        juniorActual: 1,
        juniorPlanned: 1,
        budgetWon: 18600000,
        spentWon: 7440000,
        laborCostsByTrade: const [(trade: '목공', won: 7440000)],
        topTradeShares: const [(trade: '목공', percent: 100)],
        confirmedProcessNames: const ['목공'],
        acceptedContacts: 1,
        lifecycleBadge: '🚧 공종진행',
      ),
      // ── 기술자 '봉담 목수'가 실제로 일한 현장 3곳 ─────────────────
      // 데모 계약([contracts])이 이 현장들을 가리킵니다. 그래서 업체 스케줄의
      // 현장 카드와 기술자 달력이 **같은 현장 이름**을 씁니다.
      EmployerSiteMock(
        id: 'site-w1',
        siteName: '동탄 신축 빌라 목공',
        address: '화성시 동탄대로 12',
        latitude: 37.2005,
        longitude: 127.0729,
        clientName: '정소장',
        clientPhone: '010-3300-1122',
        startDate: _monthDay(1),
        endDate: _monthDay(4),
        rainbowIndex: 4,
        processes: [
          SiteProcessMock(
            id: 'proc-w1a',
            name: '목공',
            startDate: _monthDay(1),
            endDate: _monthDay(4),
            seniorHeadcount: 1,
          ),
        ],
        progressPercent: 100,
        elapsedDays: 4,
        remainingDays: 0,
        activeTrade: '목공',
        headcountToday: 0,
        seniorActual: 1,
        seniorPlanned: 1,
        seniorManDaysActual: 4,
        seniorManDaysPlanned: 4,
        budgetWon: 12000000,
        spentWon: 6000000,
        laborCostsByTrade: const [(trade: '목공', won: 1040000)],
        topTradeShares: const [(trade: '목공', percent: 100)],
        confirmedProcessNames: const ['목공'],
        waitingApplicants: 0,
        acceptedContacts: 1,
        lifecycleBadge: '🚧 공종진행',
      ),
      EmployerSiteMock(
        id: 'site-w2',
        siteName: '봉담 단독주택 목공',
        address: '화성시 봉담읍 와우리 88',
        latitude: 37.2189,
        longitude: 126.9469,
        clientName: '이사장',
        clientPhone: '010-5533-7788',
        startDate: _monthDay(7),
        endDate: _monthDay(18),
        rainbowIndex: 5,
        processes: [
          SiteProcessMock(
            id: 'proc-w2a',
            name: '목공',
            startDate: _monthDay(7),
            endDate: _monthDay(18),
            seniorHeadcount: 1,
          ),
        ],
        progressPercent: 70,
        elapsedDays: 6,
        remainingDays: 2,
        activeTrade: '목공',
        headcountToday: 1,
        seniorActual: 1,
        seniorPlanned: 1,
        seniorManDaysActual: 5,
        seniorManDaysPlanned: 6,
        budgetWon: 15000000,
        spentWon: 7800000,
        laborCostsByTrade: const [(trade: '목공', won: 1300000)],
        topTradeShares: const [(trade: '목공', percent: 100)],
        confirmedProcessNames: const ['목공'],
        waitingApplicants: 0,
        acceptedContacts: 1,
        lifecycleBadge: '💸 입금대기',
        awaitingPayment: true,
      ),
      EmployerSiteMock(
        id: 'site-w3',
        siteName: '수원 영통 상가 인테리어',
        address: '수원시 영통구 영통로 33',
        latitude: 37.2510,
        longitude: 127.0460,
        clientName: '최대표',
        clientPhone: '010-2211-9900',
        startDate: _monthDay(8),
        endDate: _monthDay(15),
        rainbowIndex: 6,
        processes: [
          SiteProcessMock(
            id: 'proc-w3a',
            name: '문틀·중문',
            startDate: _monthDay(8),
            endDate: _monthDay(15),
            midHeadcount: 1,
          ),
        ],
        progressPercent: 90,
        elapsedDays: 4,
        remainingDays: 0,
        activeTrade: '문틀·중문',
        headcountToday: 0,
        midActual: 1,
        midPlanned: 1,
        midManDaysActual: 3,
        midManDaysPlanned: 3,
        budgetWon: 9000000,
        spentWon: 5200000,
        laborCostsByTrade: const [(trade: '문틀·중문', won: 780000)],
        topTradeShares: const [(trade: '문틀·중문', percent: 100)],
        confirmedProcessNames: const ['문틀·중문'],
        waitingApplicants: 0,
        acceptedContacts: 1,
        lifecycleBadge: '🚧 공종진행',
      ),
      // ── 공고와 연결된 저장 현장 (2026-12-19 재검수 — 01 현장 선택 매칭·주소/좌표) ──
      //   내 구인공고 job-1~job-5의 현장이 스케줄 장부에도 있습니다(공고 등록 때
      //   `ensureSiteFromJob`이 만드는 것과 같은 모양). id는 공고의 siteId(projectId)와
      //   1:1이고, 기본 주소·좌표는 공고 주소·좌표와 같습니다. 그래야 `기존 현장 불러오기`
      //   드롭다운에서 골랐을 때 주소·좌표가 채워지고, 공고 복제·최근 공고 불러오기에서
      //   저장 현장으로 자동 연결됩니다.
      EmployerSiteMock(
        id: 'site-job-1',
        siteName: '망원동 오피스텔 인테리어',
        address: '서울특별시 마포구 망원동 67-8',
        latitude: 37.5560,
        longitude: 126.9010,
        startDate: _add(t, 2),
        endDate: _add(t, 10),
        rainbowIndex: 10,
        processes: [
          SiteProcessMock(
            id: 'proc-job-1',
            name: '목공',
            startDate: _add(t, 2),
            endDate: _add(t, 10),
            seniorHeadcount: 2,
            seniorWageWon: 280000,
            plannedDays: 9,
          ),
        ],
        activeTrade: '목공',
        remainingDays: 9,
        seniorPlanned: 2,
        seniorManDaysPlanned: 18,
        budgetWon: 5040000,
        laborCostsByTrade: const [(trade: '목공', won: 5040000)],
        topTradeShares: const [(trade: '목공', percent: 100)],
        confirmedProcessNames: const ['목공'],
        jobId: 'job-1',
        lifecycleBadge: '🚧 공종진행',
      ),
      EmployerSiteMock(
        id: 'site-job-2',
        siteName: '잠실 상가 리모델링',
        address: '서울특별시 송파구 잠실동 101-2',
        latitude: 37.5133,
        longitude: 127.1000,
        startDate: _add(t, 5),
        endDate: _add(t, 12),
        rainbowIndex: 11,
        processes: [
          SiteProcessMock(
            id: 'proc-job-2',
            name: '타일',
            startDate: _add(t, 5),
            endDate: _add(t, 12),
            midHeadcount: 3,
            midWageWon: 250000,
            plannedDays: 8,
          ),
        ],
        activeTrade: '타일',
        remainingDays: 8,
        midPlanned: 3,
        midManDaysPlanned: 24,
        budgetWon: 6000000,
        laborCostsByTrade: const [(trade: '타일', won: 6000000)],
        topTradeShares: const [(trade: '타일', percent: 100)],
        confirmedProcessNames: const ['타일'],
        jobId: 'job-2',
        lifecycleBadge: '🚧 공종진행',
      ),
      EmployerSiteMock(
        id: 'site-job-3',
        siteName: '분당 아파트 도배',
        address: '경기도 성남시 분당구 정자동 55-1',
        latitude: 37.3670,
        longitude: 127.1080,
        startDate: _add(t, 1),
        endDate: _add(t, 3),
        rainbowIndex: 12,
        processes: [
          SiteProcessMock(
            id: 'proc-job-3',
            name: '도배',
            startDate: _add(t, 1),
            endDate: _add(t, 3),
            juniorHeadcount: 1,
            juniorWageWon: 180000,
            plannedDays: 3,
          ),
        ],
        activeTrade: '도배',
        remainingDays: 3,
        juniorPlanned: 1,
        juniorManDaysPlanned: 3,
        budgetWon: 540000,
        laborCostsByTrade: const [(trade: '도배', won: 540000)],
        topTradeShares: const [(trade: '도배', percent: 100)],
        confirmedProcessNames: const ['도배'],
        jobId: 'job-3',
        lifecycleBadge: '🚧 공종진행',
      ),
      EmployerSiteMock(
        id: 'site-job-4',
        siteName: '청담 빌라 전기',
        address: '서울특별시 강남구 역삼동 123-45',
        latitude: 37.5006,
        longitude: 127.0366,
        startDate: _add(t, 7),
        endDate: _add(t, 9),
        rainbowIndex: 13,
        processes: [
          SiteProcessMock(
            id: 'proc-job-4',
            name: '전기',
            startDate: _add(t, 7),
            endDate: _add(t, 9),
            seniorHeadcount: 1,
            seniorWageWon: 320000,
            plannedDays: 3,
          ),
        ],
        activeTrade: '전기',
        remainingDays: 3,
        seniorPlanned: 1,
        seniorManDaysPlanned: 3,
        budgetWon: 960000,
        laborCostsByTrade: const [(trade: '전기', won: 960000)],
        topTradeShares: const [(trade: '전기', percent: 100)],
        confirmedProcessNames: const ['전기'],
        jobId: 'job-4',
        lifecycleBadge: '🚧 공종진행',
      ),
      EmployerSiteMock(
        id: 'site-job-5',
        siteName: '송도 카페 샷시',
        address: '인천광역시 연수구 송도동 88-9',
        latitude: 37.3820,
        longitude: 126.6570,
        startDate: _add(t, 4),
        endDate: _add(t, 6),
        rainbowIndex: 14,
        processes: [
          SiteProcessMock(
            id: 'proc-job-5',
            name: '샷시',
            startDate: _add(t, 4),
            endDate: _add(t, 6),
            midHeadcount: 2,
            midWageWon: 240000,
            plannedDays: 3,
          ),
        ],
        activeTrade: '샷시',
        remainingDays: 3,
        midPlanned: 2,
        midManDaysPlanned: 6,
        budgetWon: 1440000,
        laborCostsByTrade: const [(trade: '샷시', won: 1440000)],
        topTradeShares: const [(trade: '샷시', percent: 100)],
        confirmedProcessNames: const ['샷시'],
        jobId: 'job-5',
        lifecycleBadge: '🚧 공종진행',
      ),
    ];
  }

  /// 구인공고 보드용 더미 데이터 (.cursorrules 규칙 7).
  /// UI·providers에 직접 선언하지 않고 이 파일만 수정합니다.

  /// 공종 18종 (스펙 0.5 확정) — 구인 필터·팔레트·등록 폼이 모두 이 목록을 씁니다.
  static const tradeOptions = [
    '철거',
    '샷시',
    '설비',
    '금속',
    '유리',
    '목공',
    '전기',
    '에어컨',
    '소방',
    '타일',
    '필름',
    '도장',
    '도배',
    '바닥재',
    '싱크대',
    '간판',
    '준공청소',
    '기타',
  ];

  static const regionOptions = [
    '서울 마포',
    '서울 강남',
    '서울 송파',
    '경기 성남',
    '인천 연수',
    '수원 영통',
  ];

  /// 업체 닉네임 덩어리 — 스펙 1.9 사실 숫자만 (별점·평점 없음)
  static final employers = [
    const NicknameBundleData(
      profileId: 'emp-1',
      nickname: '한빛소장',
      role: BundleRole.employer,
      paidCompletedCount: 128,
      unpaidCount: 1,
      totalRecruitCount: 134,
      statsMonth: '2026-12',
    ),
    const NicknameBundleData(
      profileId: 'emp-2',
      nickname: '공간팀장',
      role: BundleRole.employer,
      paidCompletedCount: 67,
      unpaidCount: 0,
      totalRecruitCount: 71,
      statsMonth: '2026-12',
    ),
    const NicknameBundleData(
      profileId: 'emp-3',
      nickname: '라인파트너스',
      role: BundleRole.employer,
      paidCompletedCount: 203,
      unpaidCount: 2,
      totalRecruitCount: 212,
      statsMonth: '2026-12',
    ),
    // 내 업체(emp-me · 봉담 인테리어)도 목업 업체 목록의 하나입니다 —
    // 공고의 employer가 이 목록과 이어져야 하고, 내가 올린 공고는 이 닉네임을 씁니다.
    myEmployerBundle,
  ];

  /// 내(업체 모드) 평판 — My 화면의 사실 숫자 카드
  static const myEmployerBundle = NicknameBundleData(
    profileId: 'emp-me',
    nickname: '봉담 인테리어',
    role: BundleRole.employer,
    paidCompletedCount: 86,
    unpaidCount: 0,
    totalRecruitCount: 92,
    statsMonth: '2026-12',
  );

  /// 내(기술자 모드) 평판 — My 화면의 사실 숫자 카드
  static const myWorkerBundle = NicknameBundleData(
    profileId: 'worker-me',
    nickname: '봉담 목수',
    role: BundleRole.worker,
    contractCount: 12,
    cancelCount: 0,
    rehireCount: 4,
    statsMonth: '2026-12',
  );

  /// 내 이력 타임스탬프 — 닉네임 덩어리 상세에 보여 줄 활동 시각 (스펙 3.5).
  /// My에서 공개/비공개를 고를 수 있고, 비공개면 상세에 넣지 않습니다.
  static List<BundleHistoryStamp> get myWorkerHistoryStamps {
    final t = DateTime.now();
    return [
      BundleHistoryStamp(
        at: DateTime(t.year, t.month, t.day).subtract(const Duration(days: 2)),
        label: '체결 · 봉담 단독주택 목공',
      ),
      BundleHistoryStamp(
        at: DateTime(t.year, t.month, t.day).subtract(const Duration(days: 9)),
        label: '입금 확인 완료 · 동탄 빌라 목공',
      ),
    ];
  }

  /// 기술자가 직접 받은 외부 일감 — 세무 장부에 함께 산입합니다 (스펙 3.2).
  static List<ExternalJobMock> get workerExternalJobs {
    final t = DateTime.now();
    final month = DateTime(t.year, t.month);
    return [
      ExternalJobMock(
        id: 'ext-1',
        siteName: '수원 영통 빌라 목공 (외부)',
        trade: '목공',
        date: month,
        poom: 1.0,
        dailyWage: 250000,
        memo: '직접 받은 외부 일감',
      ),
      ExternalJobMock(
        id: 'ext-2',
        siteName: '오산 상가 문틀 (외부)',
        trade: '목공',
        date: month.add(const Duration(days: 5)),
        poom: 1.0,
        dailyWage: 260000,
        memo: '직접 받은 외부 일감',
      ),
    ];
  }

  /// 업체 기본 지급 방식 — 인맥 바로 제안 시트에 미리 채워 둡니다 (스펙 1.8)
  static const employerDefaultPayMethod = '당일';

  /// 지급 방식 5종 (스펙 1.1.1)
  static const payMethods = ['당일', '익일', '마감 후', '주급', '월말'];

  /// 공고의 지급 방식이 비어 있을 때 안전하게 쓰는 기본값 — 스펙 1.1.1 `마감 후`
  /// (마감일 + 3일, 마감 현장이 없는 공고는 작업 종료일 + 3일 = 작업 종료 후 3일 이내).
  /// 2026-12-19 조민2 검수 1 — 시드 공고를 수정·복사할 때 지급 방식이 비어 저장이 막혔습니다.
  static const defaultJobPayMethod = '마감 후';

  /// 공고의 상세 주소가 비어 있을 때 쓰는 지역 기본 주소 — 주소 목업(`addressOptions`)에서
  /// 같은 지역의 전체 주소를 찾고, 없으면 `{지역} 현장`으로 둡니다(빈칸 방지).
  static MockAddressOption? addressOptionForRegion(String region) {
    final target = region.trim();
    for (final option in addressOptions) {
      if (option.region == target) return option;
    }
    return null;
  }

  static String defaultAddressDetailForRegion(String region) {
    final target = region.trim();
    final option = addressOptionForRegion(target);
    if (option != null) return option.fullAddress;
    return target.isEmpty ? '현장 상세 주소 확인 필요' : '$target 현장';
  }

  /// 현장에 저장된 주소(예: `서울시 강남구 역삼동 123-45`)에 맞는 주소 목업을 찾습니다.
  /// `addressOptions.region`의 뒷부분(강남·마포·송파·성남·연수)이 주소에 들어 있으면
  /// 그 목업으로 보고 지역·좌표를 그대로 씁니다 (2026-12-19 `01 현장 선택` 개편).
  static MockAddressOption? addressOptionForAddress(String address) {
    final compact = address.replaceAll(' ', '');
    if (compact.isEmpty) return null;
    for (final option in addressOptions) {
      final key = option.region.split(' ').last.trim();
      if (key.isNotEmpty && compact.contains(key)) return option;
    }
    return null;
  }

  /// 현장 주소 → 구인공고의 지역 표기(`서울 강남` 등). 목업에 없으면 앞 두 마디.
  static String regionForSiteAddress(String address) {
    final trimmed = address.trim();
    if (trimmed.isEmpty) return '';
    final option = addressOptionForAddress(trimmed);
    if (option != null) return option.region;
    final parts = trimmed.split(' ');
    return parts.length >= 2 ? '${parts[0]} ${parts[1]}' : trimmed;
  }

  /// 구인공고 목록
  static List<JobPostingMock> get jobPostings =>
      kUseMockData ? _jobPostings() : const <JobPostingMock>[];

  static List<JobPostingMock> _jobPostings() {
    final now = DateTime.now();
    return [
      JobPostingMock(
        id: 'job-1',
        siteName: '망원동 오피스텔 인테리어',
        siteId: 'site-job-1',
        tradeName: '목공',
        region: '서울 마포',
        addressDetail: '서울특별시 마포구 망원동 67-8',
        latitude: 37.5560,
        longitude: 126.9010,
        skillLevel: SkillLevel.senior,
        headcount: 2,
        dailyWage: 280000,
        workStartDate: now.add(const Duration(days: 2)),
        workEndDate: now.add(const Duration(days: 10)),
        description: '내부 붙박이장·몰딩 시공. 우마 준비 부탁드립니다. 점심 제공.',
        equipmentNeeded: const ['우마', '전동드릴'],
        paymentMethods: const ['마감 후'],
        employer: myEmployerBundle,
        // 정원 충족(확정 2명/정원 2명) 자동 마감 — 시드부터 `filled`로 두고,
        // 남은 미확정 지원(app-10)도 `만료 · 모집 마감`으로 정리합니다
        // (2026-12-19 팀장 확정: 정원 충족 자동 마감 통일 + 시드 정리).
        status: JobPostStatus.filled,
        // 급구 공고 기능은 삭제됐습니다(2026-12-18 팀장 검수 24) — 목업도 일반 공고입니다.
        isUrgent: false,
        viewCount: 186,
        // 아래 Mocks.applications 의 이 공고 지원 건수와 같은 값으로 맞춥니다.
        supportCount: 4,
        comments: const [
          SiteCommentMock(id: 'c1', authorNickname: '목수민수', content: '주차 되나요?'),
          SiteCommentMock(
            id: 'c1-r',
            authorNickname: '한빛소장',
            content: '건물 옆 가능',
            parentId: 'c1',
            isAuthorReply: true,
          ),
          SiteCommentMock(id: 'c2', authorNickname: '기공철이', content: '우마 몇 대?'),
        ],
      ),
      JobPostingMock(
        id: 'job-2',
        siteName: '잠실 상가 리모델링',
        siteId: 'site-job-2',
        tradeName: '타일',
        region: '서울 송파',
        addressDetail: '서울특별시 송파구 잠실동 101-2',
        latitude: 37.5133,
        longitude: 127.1000,
        skillLevel: SkillLevel.mid,
        headcount: 3,
        dailyWage: 250000,
        workStartDate: now.add(const Duration(days: 5)),
        workEndDate: now.add(const Duration(days: 12)),
        description: '화장실·주방 타일 교체. 자재는 현장 반입 완료.',
        equipmentNeeded: const ['컷터', '수평기'],
        paymentMethods: const ['마감 후'],
        employer: myEmployerBundle,
        viewCount: 94,
        supportCount: 1,
        comments: const [
          SiteCommentMock(
            id: 'c3',
            authorNickname: '타일준',
            content: '자재 현장 있나요?',
          ),
          SiteCommentMock(
            id: 'c3-r',
            authorNickname: '공간팀장',
            content: '네 반입 완료',
            parentId: 'c3',
            isAuthorReply: true,
          ),
        ],
      ),
      JobPostingMock(
        id: 'job-3',
        siteName: '분당 아파트 도배',
        siteId: 'site-job-3',
        tradeName: '도배',
        region: '경기 성남',
        addressDetail: '경기도 성남시 분당구 정자동 55-1',
        latitude: 37.3670,
        longitude: 127.1080,
        skillLevel: SkillLevel.junior,
        headcount: 1,
        dailyWage: 180000,
        workStartDate: now.add(const Duration(days: 1)),
        workEndDate: now.add(const Duration(days: 3)),
        description: '실크벽지 교체. 초공 가능, 팀장 동행.',
        equipmentNeeded: const ['도배칼', '솔'],
        paymentMethods: const ['당일'],
        employer: myEmployerBundle,
        viewCount: 41,
        supportCount: 2,
      ),
      JobPostingMock(
        id: 'job-4',
        siteName: '청담 빌라 전기',
        siteId: 'site-job-4',
        tradeName: '전기',
        region: '서울 강남',
        addressDetail: '서울특별시 강남구 역삼동 123-45',
        latitude: 37.5006,
        longitude: 127.0366,
        skillLevel: SkillLevel.senior,
        headcount: 1,
        dailyWage: 320000,
        workStartDate: now.add(const Duration(days: 7)),
        workEndDate: now.add(const Duration(days: 9)),
        description: '조명·콘센트 추가 배선. 자격증 사본 지참.',
        equipmentNeeded: const ['테스터', '절단기'],
        paymentMethods: const ['익일'],
        employer: myEmployerBundle,
        viewCount: 210,
        supportCount: 3,
        comments: const [
          SiteCommentMock(id: 'c4', authorNickname: '전기호', content: '자격증 필수?'),
          SiteCommentMock(
            id: 'c4-r',
            authorNickname: '한빛소장',
            content: '사본만 지참',
            parentId: 'c4',
            isAuthorReply: true,
          ),
        ],
      ),
      JobPostingMock(
        id: 'job-5',
        siteName: '송도 카페 샷시',
        siteId: 'site-job-5',
        tradeName: '샷시',
        region: '인천 연수',
        addressDetail: '인천광역시 연수구 송도동 88-9',
        latitude: 37.3820,
        longitude: 126.6570,
        skillLevel: SkillLevel.mid,
        headcount: 2,
        dailyWage: 240000,
        workStartDate: now.add(const Duration(days: 4)),
        workEndDate: now.add(const Duration(days: 6)),
        description: '전면 창호 교체. 주차 가능.',
        equipmentNeeded: const ['실리콘건'],
        paymentMethods: const ['마감 후'],
        employer: myEmployerBundle,
        viewCount: 67,
        supportCount: 0,
      ),
      JobPostingMock(
        id: 'job-6',
        siteName: '마포 주택 도장',
        tradeName: '도장',
        region: '서울 마포',
        addressDetail: '서울특별시 마포구 망원동 67-8',
        latitude: 37.5560,
        longitude: 126.9010,
        skillLevel: SkillLevel.mid,
        headcount: 2,
        dailyWage: 220000,
        workStartDate: now.add(const Duration(days: 8)),
        workEndDate: now.add(const Duration(days: 11)),
        description: '외벽·내부 수성페인트. 비계 설치됨.',
        equipmentNeeded: const ['롤러', '보호구'],
        paymentMethods: const ['주급'],
        employer: employers[1],
        isUrgent: false,
        viewCount: 112,
        supportCount: 0,
        comments: const [
          SiteCommentMock(id: 'c5', authorNickname: '도장곰', content: '비계 설치됨?'),
        ],
      ),
      // 팀으로 구하는 공고 — 팀장 단독 지원, 체결 뒤 달력 배치 (스펙 3.3).
      // 업체 지원자 관리에서 팀 카드(팀장·인원수 → 배치 후 이름·등급·날짜만)를 봅니다.
      JobPostingMock(
        id: 'team-job-2',
        siteName: '영통 상가 목공',
        tradeName: '목공',
        region: '수원 영통',
        addressDetail: '경기도 수원시 영통구 영통동 100-1',
        latitude: 37.2510,
        longitude: 127.0460,
        skillLevel: SkillLevel.senior,
        headcount: 3,
        dailyWage: 280000,
        workStartDate: now.subtract(const Duration(days: 2)),
        workEndDate: now.add(const Duration(days: 4)),
        description: '상가 목공 팀 단위 모집. 팀장이 팀원 일정을 잡아 옵니다.',
        equipmentNeeded: const ['우마'],
        paymentMethods: const ['마감 후'],
        employer: employers[2],
        recruitAsTeam: true,
        employerName: '영통종합인테리어',
        employerPhone: '010-2345-6789',
        viewCount: 41,
        supportCount: 0,
      ),
    ];
  }

  // 구인공고 등록 폼용 더미 옵션 (.cursorrules 규칙 7).

  /// page map 3-6 ② — 17개 공종 (등록 순서 = 드롭다운「전체」)
  static const registerTradeOptions = [
    '철거',
    '샷시',
    '설비',
    '금속',
    '유리',
    '목공',
    '전기',
    '에어컨',
    '소방',
    '타일',
    '필름',
    '도장',
    '도배',
    '바닥재',
    '싱크대',
    '간판',
    '준공청소',
    '기타',
  ];

  /// 주거 공간 공종 순서 (공사 흐름)
  static const residentialProcessOrder = [
    '철거',
    '샷시',
    '설비',
    '목공',
    '전기',
    '타일',
    '필름',
    '도배',
    '바닥재',
    '싱크대',
    '준공청소',
  ];

  /// 상업 공간 공종 순서 (공사 흐름)
  static const commercialProcessOrder = [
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
  ];

  /// 공종 스케줄 공간 필터 라벨
  static const processSpaceFilterLabels = ['전체', '주거공간', '상업공간'];

  static List<String> processNamesForSpaceFilter(String label) {
    switch (label) {
      case '주거공간':
        return residentialProcessOrder;
      case '상업공간':
        return commercialProcessOrder;
      default:
        return registerTradeOptions;
    }
  }

  /// 기술 등급 — 초공 / 준공 / 기공 (문서 통일)
  static const registerSkillLevels = ['초공', '준공', '기공'];

  /// 전 공종 공통 준비물 — 공종별 3개 줄과 별도로 단독 1줄에 고정 배치합니다.
  static const commonEquipmentChip = '장비일체(장비대 별도)';

  /// 18개 공종별 1줄 컷 추천 준비물 3개 (2026-12-19 팀장 확정).
  /// 360px 모바일 폭에서도 절대 2줄로 넘지 않도록 공종마다 3개만 둡니다.
  static const registerEquipmentByTrade = <String, List<String>>{
    '철거': ['오함마·빠루', '방진마스크', '보안경'],
    '샷시': ['실리콘건', '레벨기', '임팩트드릴'],
    '설비': ['파이프커터', '파이프렌치', '레벨기'],
    '금속': ['그라인더', '용접장갑', '차광마스크'],
    '유리': ['실리콘건', '유리흡착기', '레벨기'],
    '목공': ['우마(발판)', '타카 세트', '레벨기'],
    '전기': ['테스터기', '절연드라이버', '전동드릴'],
    '에어컨': ['플레어툴', '동관커터', '해머드릴'],
    '소방': ['줄자', '파이프커터', '전동드릴'],
    '타일': ['타일절단기', '레벨기', '톱니헤라'],
    '필름': ['시공칼', '헤라', '히팅건'],
    '도장': ['롤러', '평붓', '퍼티·헤라'],
    '도배': ['도배칼', '정배솔', '우마(발판)'],
    '바닥재': ['톱니헤라', '고무망치', '레벨기'],
    '싱크대': ['임팩트드릴', '홀커터', '실리콘건'],
    '간판': ['해머드릴', '실리콘건', '레벨기'],
    '준공청소': ['유리스크래퍼', '고무장갑', '사다리'],
    '기타': ['우마(발판)', '타카 세트', '레벨기'],
  };

  /// 고른 공종의 추천 준비물 3개 — 공종을 아직 고르지 않았으면 빈 목록.
  static List<String> registerEquipmentForTrade(String? trade) =>
      trade == null ? const [] : (registerEquipmentByTrade[trade] ?? const []);

  /// 공종별 추천 + 공통 칩을 모두 더한 목록 — `기존 준비물` 분류에 씁니다.
  static Set<String> get allRegisterEquipment => {
    commonEquipmentChip,
    for (final chips in registerEquipmentByTrade.values) ...chips,
  };

  /// 지급 방식 5종 — 단일 선택 (스펙 1.1.1)
  static const registerPaymentOptions = ['당일', '익일', '마감 후', '주급', '월말'];

  /// 주소 목업 — 주소를 고르면 좌표(위경도)도 함께 저장됩니다 (스펙 2.1.4)
  static const addressOptions = [
    MockAddressOption(
      region: '서울 강남',
      fullAddress: '서울특별시 강남구 역삼동 123-45',
      latitude: 37.5006,
      longitude: 127.0366,
    ),
    MockAddressOption(
      region: '서울 마포',
      fullAddress: '서울특별시 마포구 망원동 67-8',
      latitude: 37.5560,
      longitude: 126.9010,
    ),
    MockAddressOption(
      region: '서울 송파',
      fullAddress: '서울특별시 송파구 잠실동 101-2',
      latitude: 37.5133,
      longitude: 127.1000,
    ),
    MockAddressOption(
      region: '경기 성남',
      fullAddress: '경기도 성남시 분당구 정자동 55-1',
      latitude: 37.3670,
      longitude: 127.1080,
    ),
    MockAddressOption(
      region: '인천 연수',
      fullAddress: '인천광역시 연수구 송도동 88-9',
      latitude: 37.3820,
      longitude: 126.6570,
    ),
  ];

  static const registerEmployerPrefill = (name: '홍길동', phone: '010-1234-5678');

  static const registerPrecautions = [
    '상세 설명란에 연락처를 기재할 수 없습니다.',
    '허위 공고 등록 시 이용이 제한될 수 있습니다.',
    '지급 지연 시 플랫폼 정책에 따라 제재될 수 있습니다.',
  ];

  static const registerProTip = '현장 사진을 첨부하면 지원률이 30% 이상 높아집니다. (2단계 예정)';

  /// 등급별 기본 일당(만원) — order_king_map 5-2-A
  static const defaultDailyWageManwonByLevel = {'초공': 15, '준공': 20, '기공': 25};

  // ── 인맥(장부) ───────────────────────────────────────────────────
  /// 업체가 저장한 기술자 장부. 등급 A/B/C 가 곧 평가가 됩니다.
  static List<DirectoryContactMock> get directory =>
      kUseMockData ? _directory() : const <DirectoryContactMock>[];

  static List<DirectoryContactMock> _directory() {
    final t = DateTime.now();
    DateTime ago(int days) =>
        DateTime(t.year, t.month, t.day).subtract(Duration(days: days));
    return [
      DirectoryContactMock(
        workerId: 'w-1',
        nickname: '성실한목수',
        tradeCode: '목공',
        techTier: '기공',
        phone: '010-4412-7788',
        grade: DirectoryGrade.ace,
        memo: '손 빠르고 마감 깔끔. 중문 달기 좋아함',
        lastWorked: ago(2),
        contractCount: 14,
        cancelCount: 0,
        rehireCount: 13,
      ),
      DirectoryContactMock(
        workerId: 'w-2',
        nickname: '문틀장인',
        tradeCode: '문틀·중문',
        techTier: '기공',
        phone: '010-2288-3311',
        grade: DirectoryGrade.ace,
        memo: '수평 잘 잡음. 자재 미리 챙겨 옴',
        lastWorked: ago(9),
        contractCount: 11,
        cancelCount: 1,
        rehireCount: 9,
      ),
      DirectoryContactMock(
        workerId: 'w-3',
        nickname: '타일대장',
        tradeCode: '타일',
        techTier: '준공',
        phone: '010-5590-1144',
        grade: DirectoryGrade.reserve,
        memo: '욕실 위주. 이틀 전엔 연락해야 함',
        lastWorked: ago(23),
        contractCount: 6,
        cancelCount: 1,
        rehireCount: 4,
      ),
      DirectoryContactMock(
        workerId: 'w-4',
        nickname: '전기아저씨',
        tradeCode: '전기',
        techTier: '준공',
        phone: '010-3311-6622',
        grade: DirectoryGrade.reserve,
        memo: '증빙 서류 잘 챙김',
        lastWorked: ago(41),
        contractCount: 4,
        cancelCount: 0,
        rehireCount: 2,
      ),
      DirectoryContactMock(
        workerId: 'w-5',
        nickname: '도배초보',
        tradeCode: '도배',
        techTier: '초공',
        phone: '010-7788-9900',
        grade: DirectoryGrade.normal,
        memo: '작은 방 단독은 아직 무리',
        lastWorked: ago(76),
        contractCount: 1,
        cancelCount: 1,
        rehireCount: 0,
      ),
      // 팀 인맥 (스펙 1.8·2.3, v1.9.0 팀/개인 분리) — 팀장을 worker_id로 두고
      // 등급별 인원 구성(team_snapshot)을 함께 둡니다. 팀 단위 일정·정산을 씁니다.
      DirectoryContactMock(
        workerId: 'team-w-1',
        nickname: '김성호',
        tradeCode: '목공',
        techTier: '기공',
        phone: '010-4412-7788',
        grade: DirectoryGrade.ace,
        memo: '내 팀 단골 팀장. 목공 4인 팀',
        lastWorked: ago(1),
        contractCount: 9,
        rehireCount: 7,
        kind: DirectoryKind.team,
        teamMix: const {'기공': 2, '준공': 1, '초공': 1},
      ),
      DirectoryContactMock(
        workerId: 'team-w-2',
        nickname: '박정수',
        tradeCode: '목공',
        techTier: '기공',
        phone: '010-2288-3311',
        grade: DirectoryGrade.reserve,
        memo: '문틀·중문 3인 팀. 주말 작업 가능',
        lastWorked: ago(5),
        contractCount: 4,
        rehireCount: 2,
        kind: DirectoryKind.team,
        teamMix: const {'기공': 1, '준공': 2},
      ),
    ];
  }

  // ── 기술자 인맥(장부) ────────────────────────────────────────────
  /// 기술자가 팀장으로서 부르거나 함께 일한 기술자·팀원 장부.
  /// 업체는 넣지 않습니다 — 업체와의 이력은 계약·스케줄 기록에만 납습니다.
  /// (7월 코드의 '단골 소장님'처럼 기술자가 업체에 전화하는 통로가 아닙니다)
  static List<DirectoryContactMock> get workerContacts =>
      kUseMockData ? _workerContacts() : const <DirectoryContactMock>[];

  static List<DirectoryContactMock> _workerContacts() {
    final t = DateTime.now();
    DateTime ago(int days) =>
        DateTime(t.year, t.month, t.day).subtract(Duration(days: days));
    return [
      DirectoryContactMock(
        workerId: 'w-11',
        nickname: '김성호',
        tradeCode: '목공',
        techTier: '기공',
        phone: '010-4412-7788',
        grade: DirectoryGrade.ace,
        memo: '내 팀 단골. 손 빠르고 마감 깔끔',
        lastWorked: ago(1),
        contractCount: 9,
      ),
      DirectoryContactMock(
        workerId: 'w-12',
        nickname: '박정수',
        tradeCode: '문틀·중문',
        techTier: '기공',
        phone: '010-2288-3311',
        grade: DirectoryGrade.ace,
        memo: '중문 달기 좋아함. 자재 미리 챙겨 옴',
        lastWorked: ago(3),
        contractCount: 7,
      ),
      DirectoryContactMock(
        workerId: 'w-13',
        nickname: '이현우',
        tradeCode: '목공',
        techTier: '준공',
        phone: '010-5590-1144',
        grade: DirectoryGrade.reserve,
        memo: '반나절 품으로 부르기 좋음',
        lastWorked: ago(8),
        contractCount: 5,
      ),
      DirectoryContactMock(
        workerId: 'w-14',
        nickname: '최민재',
        tradeCode: '집기',
        techTier: '준공',
        phone: '010-3311-6622',
        grade: DirectoryGrade.reserve,
        memo: '붙박이장 단독 가능',
        lastWorked: ago(14),
        contractCount: 3,
      ),
      DirectoryContactMock(
        workerId: 'w-15',
        nickname: '한지훈',
        tradeCode: '전기',
        techTier: '준공',
        phone: '010-7788-9900',
        grade: DirectoryGrade.normal,
        memo: '증빙 서류는 확실',
        lastWorked: ago(30),
        contractCount: 2,
      ),
      DirectoryContactMock(
        workerId: 'w-16',
        nickname: '오세영',
        tradeCode: '도배',
        techTier: '초공',
        phone: '010-6420-3377',
        grade: DirectoryGrade.normal,
        memo: '작은 방 단독은 아직 무리',
        // 2026-12-19 재검수 — 같은 분류(제외)의 한지훈(준공·30일 전)보다 **더 최근**(12일 전)에
        // 함께 일한 샘플. 화면에서는 그래도 `준공 → 초공` 2차 정렬이 먼저 보입니다.
        lastWorked: ago(12),
        contractCount: 1,
      ),
    ];
  }

  // ── 팀 정산 ──────────────────────────────────────────────────────
  /// 팀원별 일한 날짜 × 품수 × 노임. (팀장 정산 확인 → 팀원 확인 2단계)
  ///
  /// 팀 소속 상태도 여기에 같이 있습니다.
  /// - 팀원: 초대를 받아 수락한 사람 — 정산 합계에 들어감
  /// - 초대 대기: 팀장이 초대장을 보냈지만 아직 오케이하지 않음 — 정산 제외
  /// - 나감: 팀원이 스스로 나간 사람 — 정산 제외
  /// - 내보냄: 팀장이 내보낸 사람 — 정산 제외
  static List<TeamMember> get teamMembers => kUseMockData
      ? const <TeamMember>[
          _team1,
          _team2,
          _team3,
          _team4,
          _teamInvited,
          _teamLeft,
        ]
      : const <TeamMember>[];

  static const _team1 = TeamMember(
    id: 'm1',
    name: '김성호',
    trade: '목공',
    techTier: '기공',
    memberColorIndex: 0,
    days: 12,
    poom: 1.0,
    dailyWage: 260000,
  );
  static const _team2 = TeamMember(
    id: 'm2',
    name: '박정수',
    trade: '문틀·중문',
    techTier: '기공',
    memberColorIndex: 1,
    days: 9,
    poom: 1.0,
    dailyWage: 250000,
  );
  static const _team3 = TeamMember(
    id: 'm3',
    name: '이현우',
    trade: '목공',
    techTier: '준공',
    memberColorIndex: 2,
    days: 7,
    poom: 0.5,
    dailyWage: 260000,
  );
  static const _team4 = TeamMember(
    id: 'm4',
    name: '최민재',
    trade: '집기',
    techTier: '초공',
    memberColorIndex: 3,
    days: 5,
    poom: 1.0,
    dailyWage: 240000,
  );

  /// 팀장이 초대장을 보낸 회원 — 아직 오케이하지 않아 팀원이 아니고, 정산에도 안 들어감
  static const _teamInvited = TeamMember(
    id: 'm5',
    name: '한지훈',
    trade: '전기',
    techTier: '준공',
    memberColorIndex: 4,
    days: 0,
    poom: 1.0,
    dailyWage: 270000,
    membership: TeamMembership.invited,
  );

  /// 일하다가 팀을 나간 회원 — 팀 정산 합계에서 빠진다
  static const _teamLeft = TeamMember(
    id: 'm6',
    name: '오세영',
    trade: '도배',
    techTier: '초공',
    memberColorIndex: 5,
    days: 4,
    poom: 1.0,
    dailyWage: 240000,
    membership: TeamMembership.left,
  );

  /// **내가 받은** 팀 초대 — 기술자 모드 '팀' 탭의 [받은 초대].
  ///
  /// 팀장 화면의 '초대 대기'([teamMembers])는 내가 보낸 초대라면, 이 목록은
  /// 다른 팀장이 **나에게** 보낸 초대입니다. 수락하면 그 팀의 팀원이 되고,
  /// [팀 나가기]로 나갈 수 있습니다. (스키마: team_invitations)
  static List<TeamInvite> get receivedTeamInvites => kUseMockData
      ? <TeamInvite>[_invite1, _invite2, _invite3]
      : const <TeamInvite>[];

  /// 한빛건설 · 답을 기다리는 초대
  static final _invite1 = TeamInvite(
    id: 'invite-1',
    leaderName: '한빛소장',
    teamName: '한빛건설',
    trade: '목공',
    techTier: '기공',
    dailyWage: 270000,
    sentAt: DateTime.now().subtract(const Duration(hours: 5)),
  );

  /// 대성인테리어 · 답을 기다리는 초대 (하루 전에 옴)
  static final _invite2 = TeamInvite(
    id: 'invite-2',
    leaderName: '박팀장',
    teamName: '대성인테리어',
    trade: '문틀·중문',
    techTier: '준공',
    dailyWage: 260000,
    sentAt: DateTime.now().subtract(const Duration(days: 1)),
  );

  /// 영통종합인테리어 · 이미 수락해 팀원으로 들어가 있는 팀 (팀 나가기 자리)
  static final _invite3 = TeamInvite(
    id: 'invite-3',
    leaderName: '이소장',
    teamName: '영통종합인테리어',
    trade: '목공',
    techTier: '기공',
    dailyWage: 250000,
    sentAt: DateTime.now().subtract(const Duration(days: 3)),
    status: TeamInviteStatus.member,
    answeredAt: DateTime.now().subtract(const Duration(days: 2)),
  );

  /// 팀장이 '팀원 초대'에서 고를 수 있는 사람 — 아직 이 팀에 없는 기술자.
  static List<TeamInviteCandidate> get teamInviteCandidates =>
      kUseMockData ? _teamInviteCandidates : const <TeamInviteCandidate>[];

  static const List<TeamInviteCandidate> _teamInviteCandidates = [
    TeamInviteCandidate(
      id: 'cand-1',
      name: '정민규',
      trade: '목공',
      techTier: '기공',
      dailyWage: 270000,
      phone: '010-5100-2231',
    ),
    TeamInviteCandidate(
      id: 'cand-2',
      name: '배수현',
      trade: '문틀·중문',
      techTier: '준공',
      dailyWage: 250000,
      phone: '010-2847-6610',
    ),
    TeamInviteCandidate(
      id: 'cand-3',
      name: '서지오',
      trade: '타일',
      techTier: '준공',
      dailyWage: 240000,
      phone: '010-9012-4478',
    ),
  ];

  // ── 지원 · 채용 (지원 현황 / 지원자 관리 / 목업 계약) ─────────────
  /// 공고에 남은 지원 — 기술자 '내 지원 현황'과 업체 '지원자 관리'가
  /// **같은 목록**을 봅니다. 그리고 제안에는 유효 시간이 없습니다.
  ///
  /// 상태를 골고루 둡니다: 확정 2 · 제안 보냄(답 기다리는 중) 1 · 지원 3 ·
  /// 거절 1 · 만료 3(이미 체결된 건 1, 모집 마감 2).
  ///
  /// 마감·정원 충족(`filled`)·근무일이 지난 공고에는 미확정 지원(`지원`·`제안 보냄`)을
  /// 두지 않습니다 — 모두 `만료 · 모집 마감`으로 맞춥니다
  /// (2026-12-19 팀장 확정: 정원 충족 자동 마감 통일 + 시드 정리).
  /// app-2 는 이틀 전에 보낸 제안인데도 아직 살아 있습니다 — 자리가 남아 있는 한
  /// 제안은 그대로 유효하기 때문입니다(먼저 수락한 사람이 확정).
  /// 공고는 [jobPostings], 지원자 이름·등급은 [workerContacts]·
  /// [teamInviteCandidates]·[directory] 에서 그대로 가져다 썼습니다.
  /// (공고 카드의 `supportCount` 도 이 건수와 맞춰 두었습니다)
  static List<JobApplication> get applications =>
      kUseMockData ? _applications() : const <JobApplication>[];

  static List<JobApplication> _applications() {
    final now = DateTime.now();
    DateTime ago({int days = 0, int hours = 0}) =>
        now.subtract(Duration(days: days, hours: hours));

    return [
      // 공고 1 (목공 2명) — 두 명 채용으로 정원이 다 찼습니다.
      JobApplication(
        id: 'app-1',
        jobId: 'job-1',
        workerName: '김성호',
        trade: '목공',
        techTier: '기공',
        phone: '010-4412-7788',
        intro: '붙박이장·몰딩 주력입니다. 중문도 같이 봅니다.',
        appliedAt: ago(days: 8, hours: 3),
        status: ApplicationStatus.hired,
      ),
      JobApplication(
        id: 'app-8',
        jobId: 'job-1',
        workerName: '박정수',
        trade: '목공',
        techTier: '기공',
        phone: '010-2288-3311',
        intro: '문틀·중문 위주로 합니다. 자재는 제가 챙겨 갑니다.',
        appliedAt: ago(days: 5, hours: 2),
        status: ApplicationStatus.hired,
      ),
      // 제안을 받았지만 그사이 자리가 먼저 차서 '이미 체결된 건'으로 내려간 지원
      JobApplication(
        id: 'app-9',
        jobId: 'job-1',
        workerName: '최민재',
        trade: '목공',
        techTier: '준공',
        phone: '010-3311-6622',
        intro: '붙박이장 단독 가능합니다.',
        appliedAt: ago(days: 4),
        status: ApplicationStatus.expired,
        offerSentAt: ago(days: 3, hours: 4),
        expireReason: ApplicationExpireReason.alreadyFilled,
      ),
      // 정원이 찬 공고(job-1 · filled)에 남은 대기 지원 — 정원 충족 자동 마감으로
      // `만료 · 모집 마감`이 되어 있습니다 (2026-12-19 팀장 확정 — 자동 마감 통일 + 시드 정리).
      JobApplication(
        id: 'app-10',
        jobId: 'job-1',
        workerName: '남기훈',
        trade: '목공',
        techTier: '준공',
        phone: '010-9090-1122',
        intro: '몰딩·걸레받이 위주로 합니다. 이번 주 바로 가능합니다.',
        appliedAt: ago(hours: 9),
        status: ApplicationStatus.expired,
        expireReason: ApplicationExpireReason.headcountFilled,
      ),
      // 공고 3 (도배 1명) — 한 명에게 체결 제안을 보냈고 답을 기다리는 중
      JobApplication(
        id: 'app-2',
        jobId: 'job-3',
        workerName: '오세영',
        trade: '도배',
        techTier: '초공',
        phone: '010-6420-3377',
        intro: '실크벽지 초공입니다. 팀장님과 함께 움직입니다.',
        appliedAt: ago(days: 2, hours: 5),
        status: ApplicationStatus.offered,
        offerSentAt: ago(days: 2, hours: 1),
      ),
      JobApplication(
        id: 'app-3',
        jobId: 'job-3',
        workerName: '이현우',
        trade: '도배',
        techTier: '준공',
        phone: '010-5590-1144',
        intro: '도배 준공입니다. 자재는 제가 챙겨 갑니다.',
        appliedAt: ago(hours: 20),
        status: ApplicationStatus.applied,
      ),
      // 공고 4 (전기 1명) — 거절 1 · 지원 2 (여러 명 선택 화면용)
      JobApplication(
        id: 'app-4',
        jobId: 'job-4',
        workerName: '한지훈',
        trade: '전기',
        techTier: '준공',
        phone: '010-7788-9900',
        intro: '조명·콘센트 배선 작업을 많이 했습니다.',
        appliedAt: ago(days: 5, hours: 7),
        status: ApplicationStatus.rejected,
      ),
      JobApplication(
        id: 'app-6',
        jobId: 'job-4',
        workerName: '정대현',
        trade: '전기',
        techTier: '기공',
        phone: '010-3344-5566',
        intro: '자격증 사본 있고, 분전반 교체까지 봅니다.',
        appliedAt: ago(days: 1, hours: 2),
        status: ApplicationStatus.applied,
      ),
      JobApplication(
        id: 'app-7',
        jobId: 'job-4',
        workerName: '문태수',
        trade: '전기',
        techTier: '준공',
        phone: '010-8899-2233',
        intro: '조명 배선 주력입니다. 이번 주 가능합니다.',
        appliedAt: ago(hours: 6),
        status: ApplicationStatus.applied,
      ),
      // 공고 2 (타일 3명) — 자리가 나지 않아 만료된 지원 (내 장부에 없는 사람)
      JobApplication(
        id: 'app-5',
        jobId: 'job-2',
        workerName: '서지오',
        trade: '타일',
        techTier: '준공',
        phone: '010-2311-7788',
        intro: '욕실·주방 타일 위주로 합니다.',
        appliedAt: ago(days: 9, hours: 2),
        status: ApplicationStatus.expired,
        expireReason: ApplicationExpireReason.headcountFilled,
      ),
    ];
  }

  /// 데모 계약 — 기술자 출역([workerShifts])과 업체 스케줄의 배치 명단이
  /// **모두 이 목록에서** 나옵니다. 채용하면 한 건씩 더 쌓입니다.
  ///
  /// 현장 3곳의 날짜·품수·입금 확인을 그대로 심어 두었으므로, 앱을 처음 열어도
  /// 이번 달 출역 12일(14줄)·312만원이 비지 않고 보입니다.
  static List<ContractMock> get contracts =>
      kUseMockData ? _contracts() : const <ContractMock>[];

  static List<ContractMock> _contracts() {
    // 입금 확인을 누른 날 — 그날 저녁에 확인한 것으로 둡니다.
    Map<DateTime, DateTime> paid(Iterable<int> days) => {
      for (final d in days)
        _monthDay(d): _monthDay(d).add(const Duration(hours: 19)),
    };

    /// 데모 계약의 **체결 당시 조건 스냅샷** — 공고가 없어도 내 일감 현황의
    /// 「조건 보기」가 비지 않게, 그때 약속한 조건을 담아 둡니다 (스펙 3.1).
    JobConditionSnapshot snap({
      required String siteName,
      required String employer,
      required String trade,
      required DateTime start,
      required DateTime end,
      required String payMethod,
      required int dailyWage,
    }) => JobConditionSnapshot(
      siteName: siteName,
      trade: trade,
      region: '화성 봉담',
      addressDetail: '',
      grades: [
        GradeRequirement(
          skillLevel: SkillLevel.senior,
          headcount: 1,
          dailyWageWon: dailyWage,
        ),
      ],
      headcount: 1,
      dailyWage: dailyWage,
      workStartDate: start,
      workEndDate: end,
      workStartTime: '08:00',
      workEndTime: '17:00',
      payMethod: payMethod,
      description: '체결 당시 공고 조건을 그대로 담아 두었습니다.',
      equipmentNeeded: const ['우마', '전동드릴'],
      employerName: employer,
      round: 1,
      takenAt: start,
    );

    return [
      // 대성인테리어 · 동탄 — 1~4일 하루 1품, 나흘 모두 입금 확인 완료
      ContractMock(
        id: 'contract-w1',
        jobId: '',
        siteId: 'site-w1',
        workerName: myProfile.nickname,
        workerPhone: myProfile.phone,
        trade: '목공',
        startDate: _monthDay(1),
        endDate: _monthDay(4),
        dailyWage: 260000,
        employerName: '대성인테리어',
        employerPhone: '010-2345-6789',
        payMethod: '당일',
        snapshot: snap(
          siteName: '동탄 신축 빌라 목공',
          employer: '대성인테리어',
          trade: '목공',
          start: _monthDay(1),
          end: _monthDay(4),
          payMethod: '당일',
          dailyWage: 260000,
        ),
        workDays: {for (var d = 1; d <= 4; d++) _monthDay(d): 1.0},
        paidConfirmedAt: paid([1, 2, 3, 4]),
      ),
      // 한빛건설 · 봉담 — 7·8·11일은 입금 확인 완료, 14·16·18일은 아직(체결 예정).
      // 8일·11일은 반나절(0.5품)씩 다른 현장과 나눠 일했습니다.
      ContractMock(
        id: 'contract-w2',
        jobId: '',
        siteId: 'site-w2',
        workerName: myProfile.nickname,
        workerPhone: myProfile.phone,
        trade: '목공',
        startDate: _monthDay(7),
        endDate: _monthDay(18),
        dailyWage: 260000,
        employerName: '한빛건설',
        employerPhone: '010-8877-1200',
        payMethod: '익일',
        snapshot: snap(
          siteName: '봉담 단독주택 목공',
          employer: '한빛건설',
          trade: '목공',
          start: _monthDay(7),
          end: _monthDay(18),
          payMethod: '익일',
          dailyWage: 260000,
        ),
        workDays: {
          _monthDay(7): 1.0,
          _monthDay(8): 0.5,
          _monthDay(11): 0.5,
          _monthDay(14): 1.0,
          _monthDay(16): 1.0,
          _monthDay(18): 1.0,
        },
        paidConfirmedAt: paid([7, 8, 11]),
      ),
      // 영통종합인테리어 · 수원 영통 — 8·10·11일 완료, 15일은 아직.
      // 15일은 지급 기한(당일)이 지나 미입금 이의 제기(3일 유예)를 라이브에서 볼 수 있는 자리입니다.
      ContractMock(
        id: 'contract-w3',
        jobId: '',
        siteId: 'site-w3',
        workerName: myProfile.nickname,
        workerPhone: myProfile.phone,
        trade: '문틀·중문',
        startDate: _monthDay(8),
        endDate: _monthDay(15),
        dailyWage: 260000,
        employerName: '영통종합인테리어',
        employerPhone: '010-4521-7788',
        payMethod: '당일',
        snapshot: snap(
          siteName: '수원 영통 상가 인테리어',
          employer: '영통종합인테리어',
          trade: '문틀·중문',
          start: _monthDay(8),
          end: _monthDay(15),
          payMethod: '당일',
          dailyWage: 260000,
        ),
        workDays: {
          _monthDay(8): 0.5,
          _monthDay(10): 1.0,
          _monthDay(11): 0.5,
          _monthDay(15): 1.0,
        },
        paidConfirmedAt: paid([8, 10, 11]),
      ),
    ];
  }

  /// 업체 현장에 이미 배치돼 있는 인력 목업 — 업체 스케줄의 '오늘 투입'과
  /// 인력배치 화면의 '배치된 인력'이 **같은 계약**을 보도록 심어 둡니다.
  /// (기술자 '내 스케줄'은 자기 계약만 보므로 [isMockPlacement]로 거릅니다.)
  static List<ContractMock> get employerPlacements =>
      kUseMockData ? _employerPlacements() : const <ContractMock>[];

  static List<ContractMock> _employerPlacements() {
    final t = _today();
    final processStart = _add(t, -2);
    final processEnd = _add(t, 2);
    final tileStart = _add(t, -7);
    return [
      // site-1 (강남 자이 · 목공) — 오늘 투입: 기공 2 · 준공 1
      ContractMock(
        id: 'contract-place-1a',
        jobId: '',
        siteId: 'site-1',
        workerName: '김성호',
        workerPhone: '010-4412-7788',
        trade: '목공',
        techTier: '기공',
        startDate: processStart,
        endDate: processEnd,
        dailyWage: 250000,
        employerName: '강남 라인파트너스',
        employerPhone: '010-568-5862',
        isMockPlacement: true,
      ),
      ContractMock(
        id: 'contract-place-1b',
        jobId: '',
        siteId: 'site-1',
        workerName: '성실한목수',
        workerPhone: '010-2222-1010',
        trade: '목공',
        techTier: '기공',
        startDate: processStart,
        endDate: processEnd,
        dailyWage: 250000,
        employerName: '강남 라인파트너스',
        employerPhone: '010-568-5862',
        isMockPlacement: true,
      ),
      ContractMock(
        id: 'contract-place-1c',
        jobId: '',
        siteId: 'site-1',
        workerName: '이현우',
        workerPhone: '010-5590-1144',
        trade: '목공',
        techTier: '준공',
        startDate: processStart,
        endDate: processEnd,
        dailyWage: 200000,
        employerName: '강남 라인파트너스',
        employerPhone: '010-568-5862',
        isMockPlacement: true,
      ),
      // site-2 (분당 정자 · 타일) — 오늘 투입: 기공 1 · 준공 1
      ContractMock(
        id: 'contract-place-2a',
        jobId: '',
        siteId: 'site-2',
        workerName: '욕실왕',
        workerPhone: '010-3131-2020',
        trade: '타일',
        techTier: '기공',
        startDate: tileStart,
        endDate: t,
        dailyWage: 250000,
        // 2026-12-19 검수 2 — 당사자 업체명 자리에 현장명이 들어가 있던 목업 오류.
        // site-2는 내 회사(봉담 인테리어) 현장이므로 회사명·대표 전화를 씁니다.
        employerName: myProfile.companyName,
        employerPhone: myProfile.phone,
        isMockPlacement: true,
      ),
      ContractMock(
        id: 'contract-place-2b',
        jobId: '',
        siteId: 'site-2',
        workerName: '타일대장',
        workerPhone: '010-4141-3030',
        trade: '타일',
        techTier: '준공',
        startDate: tileStart,
        endDate: t,
        dailyWage: 200000,
        employerName: myProfile.companyName,
        employerPhone: myProfile.phone,
        isMockPlacement: true,
      ),
    ];
  }

  /// 이름으로 내 장부 한 줄 찾기 — 업체 장부([directory]) → 기술자 장부([workerContacts]).
  /// 지원자 카드에 A/B/C 등급과 '함께 일한 횟수'를 붙일 때만 씁니다.
  static DirectoryContactMock? contactByName(String name) {
    for (final contact in directory) {
      if (contact.nickname == name) return contact;
    }
    for (final contact in workerContacts) {
      if (contact.nickname == name) return contact;
    }
    return null;
  }

  // ── 알림 ────────────────────────────────────────────────────────
  /// 지난 알림 — 종을 눌렀을 때 목록이 비어 보이지 않게 넣어 둡니다.
  ///
  /// 종류 네 가지(팀 초대·채용 제안·입금 확인·정산 확인)에 공지를 더해 6건이고,
  /// 그중 2건이 안 읽음이라 종 배지에 2가 뜨는 상태로 시작합니다.
  /// **여기 있는 것은 이미 성립한 과거 알림입니다.** 아직 상대가 수락하지 않은
  /// 초대는 넣지 않습니다 — 그건 실제로 초대를 보낼 때 emit으로 생깁니다.
  static List<AppNotification> get notifications =>
      kUseMockData ? _notifications() : const <AppNotification>[];

  /// 신고 접수함 — 공고 `⋯ > 신고`로 들어온 신고 (스펙 1.1·2.4.2)
  ///
  /// 관리자 신고 목록 탭이 비어 보이지 않게 접수 2건 + 처리 완료 1건을 심어 둡니다.
  static List<JobReport> get jobReports =>
      kUseMockData ? _jobReports() : const <JobReport>[];

  static List<JobReport> _jobReports() {
    final now = DateTime.now();
    return [
      JobReport(
        id: 'report-seed-1',
        jobId: 'job-3',
        jobTitle: '분당 아파트 도배',
        reason: '스팸',
        reportedAt: now.subtract(const Duration(hours: 2)),
      ),
      JobReport(
        id: 'report-seed-2',
        jobId: 'job-5',
        jobTitle: '송도 카페 샷시',
        reason: '허위',
        reportedAt: now.subtract(const Duration(hours: 5)),
      ),
      JobReport(
        id: 'report-seed-3',
        jobId: 'job-2',
        jobTitle: '잠실 상가 리모델링',
        reason: '금전요구',
        reportedAt: now.subtract(const Duration(days: 1)),
        status: JobReportStatus.noIssue,
        handledAt: now.subtract(const Duration(hours: 20)),
      ),
    ];
  }

  static List<AppNotification> _notifications() {
    final now = DateTime.now();
    DateTime ago({int minutes = 0, int hours = 0, int days = 0}) =>
        now.subtract(Duration(minutes: minutes, hours: hours, days: days));

    return [
      // 지원·채용 — 이미 성립한 과거 알림 2건. (읽음 상태로 두어 배지 수는 그대로)
      AppNotification(
        id: 'seed-application-received',
        kind: AlertKind.applicationReceived,
        title: '지원자가 도착했습니다',
        body: '분당 아파트 도배 · 2명 · 지원자 관리에서 확인하세요',
        createdAt: ago(hours: 5),
        read: true,
        targetRoute: 'jobs',
        actionLabel: '구인 보기',
        audience: AlertAudience.order,
      ),
      AppNotification(
        id: 'seed-application-rejected',
        kind: AlertKind.applicationRejected,
        title: '청담 빌라 전기 지원이 거절되었습니다',
        body: '한빛소장 · 다른 일감을 확인해 보세요',
        createdAt: ago(days: 2),
        read: true,
        targetRoute: 'jobs',
        actionLabel: '일감 보기',
        audience: AlertAudience.worker,
      ),
      AppNotification(
        id: 'seed-team-accepted',
        kind: AlertKind.teamInvite,
        title: '최민재 님이 팀 초대를 수락했습니다',
        body: '팀원이 되었습니다 · 이번 달 정산에 들어갑니다',
        createdAt: ago(minutes: 3),
        targetRoute: 'team',
        actionLabel: '팀 보기',
        audience: AlertAudience.worker,
      ),
      AppNotification(
        id: 'seed-settlement-request',
        kind: AlertKind.settlementConfirm,
        title: '김성호 정산 확인 요청',
        body: '3,120,000원 · 팀원 확인을 기다립니다',
        createdAt: ago(minutes: 12),
        targetRoute: 'team',
        actionLabel: '확인하러 가기',
        audience: AlertAudience.worker,
      ),
      AppNotification(
        id: 'seed-payment-request',
        kind: AlertKind.paymentConfirm,
        title: '분당 정자 오피스 입금 확인 요청',
        body: '1,300,000원 입금 처리했습니다 · 확인해 주세요',
        createdAt: ago(minutes: 40),
        read: true,
        targetRoute: 'schedule',
        actionLabel: '스케줄 보기',
        audience: AlertAudience.worker,
      ),
      AppNotification(
        id: 'seed-hire-offer',
        kind: AlertKind.hireOffer,
        title: '채용 제안서가 왔습니다',
        body: '강남 라인파트너스 · 목공 기공 · 일당 300,000원',
        createdAt: ago(days: 1),
        read: true,
        targetRoute: 'jobs',
        actionLabel: '일감 보기',
        audience: AlertAudience.worker,
      ),
      // 체결 요청 — 이틀 전에 보낸 제안이 아직 살아 있습니다(유효 시간 없음).
      // 읽음 상태로 두어 종 배지 수(2)는 그대로입니다.
      AppNotification(
        id: 'seed-offer-received',
        kind: AlertKind.offerReceived,
        title: '체결 요청 · 분당 아파트 도배',
        body: '먼저 수락한 사람이 확정됩니다 · 일당 180,000원',
        createdAt: ago(days: 2, hours: 1),
        read: true,
        targetRoute: 'jobs',
        targetPath: '/jobs/my-applications?jobId=job-3',
        actionLabel: '체결하기',
        audience: AlertAudience.worker,
      ),
      AppNotification(
        id: 'seed-payment-done',
        kind: AlertKind.paymentConfirm,
        title: '입금 확인이 끝났습니다',
        body: '송파 잠실 주상복합 · 1,560,000원',
        createdAt: ago(days: 1, hours: 3),
        read: true,
        targetRoute: 'schedule',
        audience: AlertAudience.order,
      ),
      AppNotification(
        id: 'seed-system-maintenance',
        kind: AlertKind.system,
        title: '오더킹 점검 안내',
        body: '12월 17일 새벽 2시~3시 서버 점검이 있습니다.',
        createdAt: ago(days: 3),
        read: true,
      ),
    ];
  }

  // ── 기술자 내 스케줄(출역 달력·이번 달 수입) ────────────────────
  /// 기술자가 실제로 일한 날 — **계약([contracts])에서 만든** 목록입니다.
  ///
  /// 출역의 재료는 계약 하나뿐이라, 채용하면 바로 이 달력에 막대가 생기고
  /// 입금 확인을 누르면 그 계약의 그 날이 바뀝니다. 화면은 읽기만 합니다.
  /// Supabase 연결 시 계약·계약일 조회로 바꿉니다.
  static List<WorkerShiftMock> get workerShifts => kUseMockData
      ? buildWorkerShifts(contracts: contracts, sites: sites, jobs: jobPostings)
      : const <WorkerShiftMock>[];

  /// 기술자 본인의 이번 달 일한 날짜 × 품수 × 노임.
  /// (팀 정산은 팀장이 보는 팀원 데이터, 여기는 내 수입만 봅니다)
  ///
  /// 달력과 **같은 목록**([workerShifts])에서 뽑으므로 두 숫자가 어긋날 수 없습니다.
  static WorkerIncomeMock get workerIncome =>
      WorkerIncomeMock.fromShifts(workerShifts);

  // ── My ──────────────────────────────────────────────────────────
  /// 내 프로필 (데모). 실제 연결 시 profiles / companies 테이블이 됩니다.
  ///
  /// [phone]·[managerName] 은 My 상단 카드와 회사 정보 화면의 기본값입니다.
  /// (모두 가상의 값 — 실제 사용자 번호가 아닙니다)
  static const myProfile = (
    nickname: '봉담 목수',
    companyName: '봉담 인테리어',
    managerName: '홍길동',
    trade: '목공',
    careerYears: 23,
    region: '화성 봉담',
    phone: '010-1234-5678',
  );

  // ── 관리자 화면 ─────────────────────────────────────────────────
  /// 관리자 지도에 핀을 찍는 지역 좌표.
  ///
  /// 실제 주소→좌표 변환(지오코딩)은 카카오·네이버 API 키가 있어야 하므로,
  /// 지금은 시군구 대표 좌표를 코드 상수로 둡니다. (DB 연결 시 region 테이블로)
  static const adminRegions = <AdminRegionMock>[
    AdminRegionMock(
      code: 'hwaseong-bongdam',
      name: '화성 봉담',
      shortName: '봉담',
      latitude: 37.2189,
      longitude: 126.9469,
    ),
    AdminRegionMock(
      code: 'hwaseong-dongtan',
      name: '화성 동탄',
      shortName: '동탄',
      latitude: 37.2005,
      longitude: 127.0729,
    ),
    AdminRegionMock(
      code: 'suwon',
      name: '수원',
      shortName: '수원',
      latitude: 37.2636,
      longitude: 127.0286,
    ),
    AdminRegionMock(
      code: 'osan',
      name: '오산',
      shortName: '오산',
      latitude: 37.1498,
      longitude: 127.0696,
    ),
    AdminRegionMock(
      code: 'pyeongtaek',
      name: '평택',
      shortName: '평택',
      latitude: 36.9921,
      longitude: 127.1129,
    ),
    AdminRegionMock(
      code: 'gangnam',
      name: '서울 강남',
      shortName: '강남',
      latitude: 37.4979,
      longitude: 127.0276,
    ),
  ];

  static AdminRegionMock? adminRegionByCode(String code) {
    for (final region in adminRegions) {
      if (region.code == code) return region;
    }
    return null;
  }

  /// 관리자 화면이 보는 업체 목록 — 업체마다 현장·공고·인맥을 함께 들고 있습니다.
  ///
  /// 업체 화면을 읽기 전용으로 그대로 띄우기 위해, 화면이 쓰는 모델
  /// ([EmployerSiteMock]·[JobPostingMock]·[DirectoryContactMock])을 그대로 넣습니다.
  static List<AdminEmployerMock> get adminEmployers =>
      kUseMockData ? _adminEmployers() : const <AdminEmployerMock>[];

  static AdminEmployerMock? adminEmployerById(String id) {
    for (final employer in adminEmployers) {
      if (employer.id == id) return employer;
    }
    return null;
  }

  static List<AdminEmployerMock> _adminEmployers() {
    final t = _today();
    DateTime d(int days) => _add(t, days);

    SiteProcessMock proc(
      String id,
      String name,
      int start,
      int end, {
      int senior = 0,
      int mid = 0,
      int junior = 0,
    }) => SiteProcessMock(
      id: id,
      name: name,
      startDate: d(start),
      endDate: d(end),
      seniorHeadcount: senior,
      midHeadcount: mid,
      juniorHeadcount: junior,
    );

    JobPostingMock job({
      required String id,
      required String siteName,
      required String trade,
      required String region,
      required SkillLevel level,
      required int headcount,
      required int dailyWage,
      required int startInDays,
      required int endInDays,
      required NicknameBundleData employer,
      String description = '',
      bool urgent = false,
      int viewCount = 0,
      int supportCount = 0,
    }) => JobPostingMock(
      id: id,
      siteName: siteName,
      tradeName: trade,
      region: region,
      skillLevel: level,
      headcount: headcount,
      dailyWage: dailyWage,
      workStartDate: d(startInDays),
      workEndDate: d(endInDays),
      description: description,
      addressDetail: defaultAddressDetailForRegion(region),
      equipmentNeeded: const ['우마', '전동드릴'],
      paymentMethods: const [defaultJobPayMethod],
      employer: employer,
      isUrgent: urgent,
      viewCount: viewCount,
      supportCount: supportCount,
      employerName: employer.nickname,
    );

    const bongdamBundle = NicknameBundleData(
      profileId: 'admin-emp-1',
      nickname: '봉담 인테리어',
      paidCompletedCount: 86,
      unpaidCount: 0,
      totalRecruitCount: 92,
    );
    const dongtanBundle = NicknameBundleData(
      profileId: 'admin-emp-2',
      nickname: '동탄 한빛인테리어',
      paidCompletedCount: 41,
      unpaidCount: 1,
      totalRecruitCount: 43,
    );
    const suwonBundle = NicknameBundleData(
      profileId: 'admin-emp-3',
      nickname: '수원 공간디자인',
      paidCompletedCount: 63,
      unpaidCount: 0,
      totalRecruitCount: 66,
    );
    const osanBundle = NicknameBundleData(
      profileId: 'admin-emp-4',
      nickname: '오산 대성목공',
      paidCompletedCount: 28,
      unpaidCount: 0,
      totalRecruitCount: 30,
    );
    const pyeongtaekBundle = NicknameBundleData(
      profileId: 'admin-emp-5',
      nickname: '평택 우성건설',
      paidCompletedCount: 52,
      unpaidCount: 2,
      totalRecruitCount: 56,
    );
    const gangnamBundle = NicknameBundleData(
      profileId: 'admin-emp-6',
      nickname: '강남 라인파트너스',
      paidCompletedCount: 203,
      unpaidCount: 0,
      totalRecruitCount: 207,
    );

    return [
      AdminEmployerMock(
        id: 'admin-emp-1',
        name: '봉담 인테리어',
        regionCode: 'hwaseong-bongdam',
        ceoName: '김용식',
        phone: '031-297-4412',
        recentPostDate: d(-1),
        monthPoom: 14.5,
        sites: [
          EmployerSiteMock(
            id: 'admin-site-1a',
            siteName: '봉담 중문 교체',
            address: '화성시 봉담읍 와우리 123-4',
            clientName: '박소장',
            clientPhone: '010-2211-4455',
            startDate: d(-6),
            endDate: d(2),
            rainbowIndex: 0,
            processes: [proc('admin-proc-1a', '목공', -6, 2, senior: 1, mid: 1)],
            progressPercent: 60,
            elapsedDays: 7,
            remainingDays: 3,
            activeTrade: '목공',
            headcountToday: 2,
            seniorActual: 1,
            seniorPlanned: 1,
            midActual: 1,
            midPlanned: 1,
            seniorManDaysActual: 5,
            seniorManDaysPlanned: 9,
            midManDaysActual: 4,
            midManDaysPlanned: 9,
            budgetWon: 12000000,
            spentWon: 7200000,
            laborCostsByTrade: const [(trade: '목공', won: 3600000)],
            topTradeShares: const [(trade: '목공', percent: 70)],
            confirmedProcessNames: const ['목공'],
            waitingApplicants: 3,
            acceptedContacts: 1,
            lifecycleBadge: '🚧 공종진행',
          ),
          EmployerSiteMock(
            id: 'admin-site-1b',
            siteName: '봉담 아파트 붙박이장',
            address: '화성시 봉담읍 동화리 88',
            clientName: '이대표',
            clientPhone: '010-3344-7788',
            startDate: d(3),
            endDate: d(14),
            rainbowIndex: 1,
            processes: [proc('admin-proc-1b', '목공', 3, 14, senior: 1, mid: 2)],
            progressPercent: 0,
            elapsedDays: 0,
            remainingDays: 12,
            activeTrade: '목공',
            seniorPlanned: 1,
            midPlanned: 2,
            seniorManDaysPlanned: 10,
            midManDaysPlanned: 20,
            budgetWon: 18000000,
            topTradeShares: const [(trade: '목공', percent: 80)],
            waitingApplicants: 4,
            lifecycleBadge: '🚧 공종진행',
          ),
        ],
        jobs: [
          job(
            id: 'admin-job-1a',
            siteName: '봉담 아파트 붙박이장',
            trade: '목공',
            region: '화성 봉담',
            level: SkillLevel.senior,
            headcount: 2,
            dailyWage: 270000,
            startInDays: 3,
            endInDays: 14,
            employer: bongdamBundle,
            description: '붙박이장·몰딩. 우마 준비 부탁드립니다.',
            urgent: true,
            viewCount: 128,
            supportCount: 4,
          ),
          job(
            id: 'admin-job-1b',
            siteName: '봉담 중문 교체',
            trade: '목공',
            region: '화성 봉담',
            level: SkillLevel.mid,
            headcount: 1,
            dailyWage: 240000,
            startInDays: 1,
            endInDays: 2,
            employer: bongdamBundle,
            description: '중문 한 짝 교체. 문틀 수평은 잡혀 있습니다.',
            viewCount: 64,
            supportCount: 2,
          ),
        ],
        contacts: [
          DirectoryContactMock(
            workerId: 'admin-w-1',
            nickname: '성실한목수',
            tradeCode: '목공',
            techTier: '기공',
            phone: '010-4412-7788',
            grade: DirectoryGrade.ace,
            memo: '중문 달기 좋아함',
            lastWorked: d(-2),
            contractCount: 14,
          ),
          DirectoryContactMock(
            workerId: 'admin-w-2',
            nickname: '문틀장인',
            tradeCode: '문틀·중문',
            techTier: '기공',
            phone: '010-2288-3311',
            grade: DirectoryGrade.ace,
            memo: '수평 잘 잡음',
            lastWorked: d(-9),
            contractCount: 11,
          ),
          DirectoryContactMock(
            workerId: 'admin-w-3',
            nickname: '타일대장',
            tradeCode: '타일',
            techTier: '준공',
            phone: '010-5590-1144',
            grade: DirectoryGrade.reserve,
            memo: '욕실 위주',
            lastWorked: d(-23),
            contractCount: 6,
          ),
        ],
      ),
      AdminEmployerMock(
        id: 'admin-emp-2',
        name: '동탄 한빛인테리어',
        regionCode: 'hwaseong-dongtan',
        ceoName: '오한빛',
        phone: '031-8003-2211',
        recentPostDate: d(-3),
        monthPoom: 9,
        sites: [
          EmployerSiteMock(
            id: 'admin-site-2a',
            siteName: '동탄 오피스텔 타일',
            address: '화성시 동탄대로 5길 21',
            clientName: '정사장',
            clientPhone: '010-5522-1100',
            startDate: d(-4),
            endDate: d(6),
            rainbowIndex: 2,
            processes: [proc('admin-proc-2a', '타일', -4, 6, senior: 1, mid: 1)],
            progressPercent: 40,
            elapsedDays: 5,
            remainingDays: 7,
            activeTrade: '타일',
            headcountToday: 2,
            seniorActual: 1,
            seniorPlanned: 1,
            midActual: 1,
            midPlanned: 1,
            seniorManDaysActual: 4,
            seniorManDaysPlanned: 10,
            midManDaysActual: 3,
            midManDaysPlanned: 10,
            budgetWon: 9000000,
            spentWon: 3500000,
            laborCostsByTrade: const [(trade: '타일', won: 2100000)],
            topTradeShares: const [(trade: '타일', percent: 60)],
            confirmedProcessNames: const ['타일'],
            waitingApplicants: 2,
            lifecycleBadge: '🚧 공종진행',
          ),
        ],
        jobs: [
          job(
            id: 'admin-job-2a',
            siteName: '동탄 오피스텔 타일',
            trade: '타일',
            region: '화성 동탄',
            level: SkillLevel.mid,
            headcount: 2,
            dailyWage: 250000,
            startInDays: 2,
            endInDays: 6,
            employer: dongtanBundle,
            description: '욕실·주방 타일. 자재 반입 완료.',
            viewCount: 71,
            supportCount: 1,
          ),
        ],
        contacts: [
          DirectoryContactMock(
            workerId: 'admin-w-4',
            nickname: '타일준',
            tradeCode: '타일',
            techTier: '준공',
            phone: '010-7788-1122',
            grade: DirectoryGrade.ace,
            memo: '줄눈 깔끔',
            lastWorked: d(-5),
            contractCount: 8,
          ),
          DirectoryContactMock(
            workerId: 'admin-w-5',
            nickname: '욕실왕',
            tradeCode: '타일',
            techTier: '기공',
            phone: '010-3344-9900',
            grade: DirectoryGrade.reserve,
            memo: '방수까지 가능',
            lastWorked: d(-19),
            contractCount: 3,
          ),
        ],
      ),
      AdminEmployerMock(
        id: 'admin-emp-3',
        name: '수원 공간디자인',
        regionCode: 'suwon',
        ceoName: '한지우',
        phone: '031-245-7788',
        recentPostDate: d(-5),
        monthPoom: 12,
        sites: [
          EmployerSiteMock(
            id: 'admin-site-3a',
            siteName: '수원 영통 상가 리모델링',
            address: '수원시 영통구 매영로 45',
            clientName: '최실장',
            clientPhone: '010-9988-4433',
            startDate: d(-10),
            endDate: d(-1),
            rainbowIndex: 3,
            processes: [
              proc('admin-proc-3a', '철거', -10, -7),
              proc('admin-proc-3b', '목공', -6, -1, senior: 1, mid: 1),
            ],
            progressPercent: 80,
            elapsedDays: 10,
            remainingDays: 0,
            activeTrade: '목공',
            headcountToday: 2,
            seniorActual: 1,
            seniorPlanned: 1,
            midActual: 1,
            midPlanned: 1,
            seniorManDaysActual: 6,
            seniorManDaysPlanned: 8,
            midManDaysActual: 5,
            midManDaysPlanned: 6,
            budgetWon: 22000000,
            spentWon: 16800000,
            laborCostsByTrade: const [
              (trade: '철거', won: 2200000),
              (trade: '목공', won: 5400000),
            ],
            topTradeShares: const [
              (trade: '철거', percent: 20),
              (trade: '목공', percent: 55),
            ],
            confirmedProcessNames: const ['철거', '목공'],
            acceptedContacts: 2,
            lifecycleBadge: '💸 입금대기',
          ),
          EmployerSiteMock(
            id: 'admin-site-3b',
            siteName: '수원 인계동 아파트 도배',
            address: '수원시 팔달구 인계로 12',
            clientName: '김여사',
            clientPhone: '010-2211-9988',
            startDate: d(5),
            endDate: d(9),
            rainbowIndex: 4,
            processes: [proc('admin-proc-3c', '도배', 5, 9, mid: 2)],
            progressPercent: 0,
            remainingDays: 5,
            activeTrade: '도배',
            midPlanned: 2,
            midManDaysPlanned: 10,
            budgetWon: 4500000,
            topTradeShares: const [(trade: '도배', percent: 75)],
            waitingApplicants: 3,
            lifecycleBadge: '🚧 공종진행',
          ),
        ],
        jobs: [
          job(
            id: 'admin-job-3a',
            siteName: '수원 인계동 아파트 도배',
            trade: '도배',
            region: '수원',
            level: SkillLevel.mid,
            headcount: 2,
            dailyWage: 230000,
            startInDays: 5,
            endInDays: 9,
            employer: suwonBundle,
            description: '실크벽지. 짐 정리는 끝났습니다.',
            viewCount: 53,
            supportCount: 2,
          ),
        ],
        contacts: [
          DirectoryContactMock(
            workerId: 'admin-w-6',
            nickname: '도배박사',
            tradeCode: '도배',
            techTier: '기공',
            phone: '010-4411-2233',
            grade: DirectoryGrade.ace,
            memo: '무늬 맞춤 좋음',
            lastWorked: d(-11),
            contractCount: 17,
          ),
          DirectoryContactMock(
            workerId: 'admin-w-7',
            nickname: '철거반장',
            tradeCode: '철거',
            techTier: '준공',
            phone: '010-7766-5544',
            grade: DirectoryGrade.normal,
            memo: '폐기물 처리 확실',
            lastWorked: d(-12),
            contractCount: 2,
          ),
        ],
      ),
      AdminEmployerMock(
        id: 'admin-emp-4',
        name: '오산 대성목공',
        regionCode: 'osan',
        ceoName: '서대성',
        phone: '031-372-6644',
        recentPostDate: t,
        monthPoom: 7.5,
        sites: [
          EmployerSiteMock(
            id: 'admin-site-4a',
            siteName: '오산 세교 목공 현장',
            address: '오산시 세교동 771',
            clientName: '문소장',
            clientPhone: '010-6633-2211',
            startDate: d(0),
            endDate: d(8),
            rainbowIndex: 5,
            processes: [proc('admin-proc-4a', '목공', 0, 8, senior: 1, mid: 1)],
            progressPercent: 10,
            elapsedDays: 1,
            remainingDays: 8,
            activeTrade: '목공',
            headcountToday: 2,
            seniorActual: 1,
            seniorPlanned: 1,
            midActual: 1,
            midPlanned: 1,
            seniorManDaysActual: 1,
            seniorManDaysPlanned: 9,
            midManDaysActual: 1,
            midManDaysPlanned: 9,
            budgetWon: 14000000,
            spentWon: 1200000,
            laborCostsByTrade: const [(trade: '목공', won: 1200000)],
            topTradeShares: const [(trade: '목공', percent: 65)],
            confirmedProcessNames: const ['목공'],
            waitingApplicants: 6,
            lifecycleBadge: '🚧 공종진행',
          ),
        ],
        jobs: [
          job(
            id: 'admin-job-4a',
            siteName: '오산 세교 목공 현장',
            trade: '목공',
            region: '오산',
            level: SkillLevel.senior,
            headcount: 1,
            dailyWage: 280000,
            startInDays: 0,
            endInDays: 8,
            employer: osanBundle,
            description: '문선·걸레받이. 오늘부터 바로 투입.',
            urgent: true,
            viewCount: 92,
            supportCount: 5,
          ),
          job(
            id: 'admin-job-4b',
            siteName: '오산 원동 상가 집기',
            trade: '목공',
            region: '오산',
            level: SkillLevel.mid,
            headcount: 1,
            dailyWage: 240000,
            startInDays: 6,
            endInDays: 12,
            employer: osanBundle,
            description: '카운터·선반 제작 설치.',
            viewCount: 37,
            supportCount: 0,
          ),
        ],
        contacts: [
          DirectoryContactMock(
            workerId: 'admin-w-8',
            nickname: '집기장인',
            tradeCode: '집기',
            techTier: '기공',
            phone: '010-5566-7788',
            grade: DirectoryGrade.ace,
            memo: '카운터 단독 가능',
            lastWorked: d(-7),
            contractCount: 9,
          ),
          DirectoryContactMock(
            workerId: 'admin-w-9',
            nickname: '목수민수',
            tradeCode: '목공',
            techTier: '준공',
            phone: '010-1122-3344',
            grade: DirectoryGrade.normal,
            memo: '작은 현장 선호',
            lastWorked: d(-31),
            contractCount: 1,
          ),
        ],
      ),
      AdminEmployerMock(
        id: 'admin-emp-5',
        name: '평택 우성건설',
        regionCode: 'pyeongtaek',
        ceoName: '임우성',
        phone: '031-655-3322',
        recentPostDate: d(-8),
        monthPoom: 11,
        sites: [
          EmployerSiteMock(
            id: 'admin-site-5a',
            siteName: '평택 고덕 신축',
            address: '평택시 고덕면 여염리 55-2',
            clientName: '윤감독',
            clientPhone: '010-8899-1234',
            startDate: d(-20),
            endDate: d(15),
            rainbowIndex: 6,
            processes: [
              proc('admin-proc-5a', '설비', -20, -10, mid: 1),
              proc('admin-proc-5b', '목공', -9, 15, senior: 1, mid: 2),
            ],
            progressPercent: 45,
            elapsedDays: 21,
            remainingDays: 16,
            activeTrade: '목공',
            headcountToday: 3,
            seniorActual: 1,
            seniorPlanned: 1,
            midActual: 2,
            midPlanned: 2,
            seniorManDaysActual: 12,
            seniorManDaysPlanned: 25,
            midManDaysActual: 18,
            midManDaysPlanned: 50,
            budgetWon: 38000000,
            spentWon: 17100000,
            laborCostsByTrade: const [
              (trade: '설비', won: 3100000),
              (trade: '목공', won: 8900000),
            ],
            topTradeShares: const [
              (trade: '설비', percent: 25),
              (trade: '목공', percent: 60),
            ],
            confirmedProcessNames: const ['설비', '목공'],
            waitingApplicants: 2,
            acceptedContacts: 3,
            lifecycleBadge: '🚧 공종진행',
          ),
          EmployerSiteMock(
            id: 'admin-site-5b',
            siteName: '평택 비전동 상가 도장',
            address: '평택시 비전동 1024',
            clientName: '강대표',
            clientPhone: '010-4477-8899',
            startDate: d(-14),
            endDate: d(-8),
            rainbowIndex: 7,
            processes: [proc('admin-proc-5c', '도장', -14, -8, senior: 1)],
            progressPercent: 100,
            elapsedDays: 7,
            remainingDays: 0,
            activeTrade: '도장',
            seniorActual: 1,
            seniorPlanned: 1,
            seniorManDaysActual: 5,
            seniorManDaysPlanned: 5,
            budgetWon: 6000000,
            spentWon: 5900000,
            laborCostsByTrade: const [(trade: '도장', won: 2600000)],
            topTradeShares: const [(trade: '도장', percent: 60)],
            confirmedProcessNames: const ['도장'],
            acceptedContacts: 1,
            lifecycleBadge: '🏅 평가완료',
          ),
        ],
        jobs: [
          job(
            id: 'admin-job-5a',
            siteName: '평택 고덕 신축 목공',
            trade: '목공',
            region: '평택',
            level: SkillLevel.senior,
            headcount: 2,
            dailyWage: 265000,
            startInDays: 1,
            endInDays: 15,
            employer: pyeongtaekBundle,
            description: '신축 목공. 팀 단위 지원 환영.',
            viewCount: 143,
            supportCount: 6,
          ),
        ],
        contacts: [
          DirectoryContactMock(
            workerId: 'admin-w-10',
            nickname: '신축목수',
            tradeCode: '목공',
            techTier: '기공',
            phone: '010-2233-4455',
            grade: DirectoryGrade.ace,
            memo: '신축 골조 경험 많음',
            lastWorked: d(-4),
            contractCount: 21,
          ),
          DirectoryContactMock(
            workerId: 'admin-w-11',
            nickname: '설비철이',
            tradeCode: '설비',
            techTier: '준공',
            phone: '010-6677-8899',
            grade: DirectoryGrade.reserve,
            memo: '급배수 가능',
            lastWorked: d(-15),
            contractCount: 4,
          ),
        ],
      ),
      AdminEmployerMock(
        id: 'admin-emp-6',
        name: '강남 라인파트너스',
        regionCode: 'gangnam',
        ceoName: '백라인',
        phone: '02-555-7788',
        recentPostDate: d(-2),
        monthPoom: 16,
        sites: [
          EmployerSiteMock(
            id: 'admin-site-6a',
            siteName: '강남 역삼 오피스 인테리어',
            address: '서울시 강남구 역삼동 123-45',
            clientName: '홍길동',
            clientPhone: '010-568-5862',
            startDate: d(-2),
            endDate: d(13),
            rainbowIndex: 8,
            processes: [
              proc('admin-proc-6a', '목공', -2, 2, senior: 2, mid: 1),
              proc('admin-proc-6b', '전기', 3, 6, senior: 1, mid: 1),
              proc('admin-proc-6c', '타일', 7, 11, mid: 1, junior: 1),
              proc('admin-proc-6d', '도장', 12, 13),
            ],
            progressPercent: 50,
            elapsedDays: 3,
            remainingDays: 13,
            activeTrade: '목공',
            headcountToday: 3,
            seniorActual: 2,
            seniorPlanned: 2,
            midActual: 1,
            midPlanned: 2,
            juniorPlanned: 1,
            seniorManDaysActual: 3,
            seniorManDaysPlanned: 10,
            midManDaysActual: 2,
            midManDaysPlanned: 5,
            juniorManDaysActual: 2,
            juniorManDaysPlanned: 5,
            budgetWon: 50000000,
            spentWon: 25000000,
            laborCostsByTrade: const [
              (trade: '목공', won: 2000000),
              (trade: '전기', won: 1250000),
              (trade: '타일', won: 1000000),
            ],
            topTradeShares: const [
              (trade: '목공', percent: 45),
              (trade: '전기', percent: 30),
              (trade: '타일', percent: 15),
            ],
            confirmedProcessNames: const ['목공', '전기'],
            waitingApplicants: 3,
            acceptedContacts: 1,
            lifecycleBadge: '🚧 공종진행',
          ),
        ],
        jobs: [
          job(
            id: 'admin-job-6a',
            siteName: '강남 역삼 오피스 목공',
            trade: '목공',
            region: '서울 강남',
            level: SkillLevel.senior,
            headcount: 2,
            dailyWage: 300000,
            startInDays: 0,
            endInDays: 2,
            employer: gangnamBundle,
            description: '오피스 파티션·몰딩. 야간 작업 없음.',
            urgent: true,
            viewCount: 224,
            supportCount: 9,
          ),
          job(
            id: 'admin-job-6b',
            siteName: '강남 역삼 오피스 전기',
            trade: '전기',
            region: '서울 강남',
            level: SkillLevel.senior,
            headcount: 1,
            dailyWage: 320000,
            startInDays: 3,
            endInDays: 6,
            employer: gangnamBundle,
            description: '조명·콘센트 추가 배선.',
            viewCount: 180,
            supportCount: 7,
          ),
        ],
        contacts: [
          DirectoryContactMock(
            workerId: 'admin-w-12',
            nickname: '전기아저씨',
            tradeCode: '전기',
            techTier: '준공',
            phone: '010-3311-6622',
            grade: DirectoryGrade.reserve,
            memo: '증빙 서류 확실',
            lastWorked: d(-6),
            contractCount: 12,
          ),
          DirectoryContactMock(
            workerId: 'admin-w-13',
            nickname: '도장곰',
            tradeCode: '도장',
            techTier: '기공',
            phone: '010-8844-2211',
            grade: DirectoryGrade.ace,
            memo: '수성·유성 모두',
            lastWorked: d(-18),
            contractCount: 9,
          ),
          DirectoryContactMock(
            workerId: 'admin-w-14',
            nickname: '타일대장',
            tradeCode: '타일',
            techTier: '준공',
            phone: '010-5590-1144',
            grade: DirectoryGrade.normal,
            memo: '욕실 위주',
            lastWorked: d(-40),
            contractCount: 5,
          ),
        ],
      ),
    ];
  }
}

/// 관리자 지도에 찍는 지역 한 곳 (시군구 대표 좌표).
class AdminRegionMock {
  const AdminRegionMock({
    required this.code,
    required this.name,
    required this.shortName,
    required this.latitude,
    required this.longitude,
  });

  final String code;
  final String name;

  /// 지도 핀 아래에 붙이는 짧은 이름 (예: 봉담)
  final String shortName;
  final double latitude;
  final double longitude;
}

/// 관리자 화면이 보는 업체 한 곳 — 업체의 현장·공고·인맥을 함께 들고 있습니다.
class AdminEmployerMock {
  const AdminEmployerMock({
    required this.id,
    required this.name,
    required this.regionCode,
    required this.ceoName,
    required this.phone,
    required this.recentPostDate,
    required this.monthPoom,
    required this.sites,
    required this.jobs,
    required this.contacts,
  });

  final String id;
  final String name;

  /// [Mocks.adminRegions]의 code
  final String regionCode;
  final String ceoName;
  final String phone;

  /// 가장 최근에 구인공고를 올린 날
  final DateTime recentPostDate;

  /// 이번 달 품수 합계
  final double monthPoom;

  final List<EmployerSiteMock> sites;
  final List<JobPostingMock> jobs;
  final List<DirectoryContactMock> contacts;

  int get siteCount => sites.length;
  int get jobCount => jobs.length;
}

/// 기술자 본인의 이번 달 수입 (데모).
///
/// 일한 날짜(days) × 하루 품수(poom) × 하루 노임(dailyWage)에서 합계를 뽑고,
/// 그중 입금 확인이 끝난 날짜(paidDays)만 따로 나눠 보여 줍니다.
/// 값은 언제나 [Mocks.workerShifts]에서 계산합니다 — 달력 막대와 같은 출처.
class WorkerIncomeMock {
  const WorkerIncomeMock({
    required this.days,
    required this.poom,
    required this.dailyWage,
    required this.paidDays,
    required this.totalAmount,
    required this.paidAmount,
    this.hasHalfDays = false,
    this.uniformPoomRate = true,
  });

  /// 출역 목록에서 합계를 뽑습니다. (날짜는 하루로 셈 — 반나절 두 곳도 1일)
  factory WorkerIncomeMock.fromShifts(List<WorkerShiftMock> shifts) {
    if (shifts.isEmpty) return empty;

    final days = <int>{};
    final paidDays = <int>{};
    final unpaidDays = <int>{};
    final rates = <int>{};
    var poom = 0.0;
    var total = 0;
    var paid = 0;
    var halfDays = false;

    for (final shift in shifts) {
      if (shift.poom != 1.0) halfDays = true;
      if (shift.poom > 0) {
        rates.add((shift.amount / shift.poom).round());
      }
      final key =
          shift.date.year * 10000 + shift.date.month * 100 + shift.date.day;
      // 0품(우천·현장 사정)은 정산에서 빠지므로 출역 일수로도 세지 않습니다.
      if (shift.poom > 0) days.add(key);
      poom += shift.poom;
      total += shift.amount;
      if (shift.paid && shift.poom > 0) {
        paid += shift.amount;
      }
      // 확인 일수는 **그 날 전부 확인됐을 때만** 1일 — 한 곳만 확인한 날은
      // '체결 예정'으로 남겨 일수와 금액이 어긋나지 않게 합니다 (검수 2).
      if (shift.poom > 0) {
        if (shift.paid) {
          if (!unpaidDays.contains(key)) paidDays.add(key);
        } else {
          unpaidDays.add(key);
          paidDays.remove(key);
        }
      }
    }

    final dayCount = days.length;
    if (dayCount == 0) return empty;
    return WorkerIncomeMock(
      days: dayCount,
      poom: poom / dayCount,
      dailyWage: poom == 0 ? 0 : (total / poom).round(),
      paidDays: paidDays.length,
      totalAmount: total,
      paidAmount: paid,
      hasHalfDays: halfDays,
      // 품당 단가가 한 값인가 — 다르면 '평균'이라고 말해야 합니다.
      uniformPoomRate: rates.length <= 1,
    );
  }

  /// 기록이 없을 때 (kUseMockData = false)
  static const empty = WorkerIncomeMock(
    days: 0,
    poom: 1.0,
    dailyWage: 0,
    paidDays: 0,
    totalAmount: 0,
    paidAmount: 0,
  );

  /// 이번 달 일한 날짜 수
  final int days;

  /// 하루 품수 (1품 = 그날 하루치)
  final double poom;

  /// 하루 노임(원)
  final int dailyWage;

  /// 그중 입금 확인이 끝난 날짜 수
  final int paidDays;

  /// 이번 달 노임 합계
  final int totalAmount;

  /// 그중 입금 확인 완료 금액
  final int paidAmount;

  /// 반나절(0.5품) 출역이 섞였나 — 섞이면 '일당'이 날마다 달라집니다.
  final bool hasHalfDays;

  /// 품당 단가가 모든 출역에서 같은가 (false면 '평균' 표기)
  final bool uniformPoomRate;

  int get amountPerDay => (poom * dailyWage).round();

  /// 품당 단가 — 품수로 나눈 값이라 반나절이 섞여도 흔들리지 않습니다.
  int get ratePerPoom => totalPoom <= 0 ? 0 : (totalAmount / totalPoom).round();

  /// 일한 날 × 품당 단가가 합계와 **정확히** 맞는가 (맞을 때만 곱셈 줄을 씁니다)
  bool get daysTimesRateMatches =>
      days > 0 && ratePerPoom > 0 && days * ratePerPoom == totalAmount;

  /// 곱셈 한 줄로 깔끔하게 말할 수 있는가 — 반나절이 없고 단가가 하나일 때만.
  bool get isSimpleMultiplication =>
      !hasHalfDays && uniformPoomRate && daysTimesRateMatches;

  int get upcomingDays => days > paidDays ? days - paidDays : 0;

  int get upcomingAmount =>
      totalAmount > paidAmount ? totalAmount - paidAmount : 0;

  /// 이번 달 품수 합계
  double get totalPoom => poom * days;
}

/// 구인공고 등록 폼의 주소 선택지 (데모).
class MockAddressOption {
  const MockAddressOption({
    required this.region,
    required this.fullAddress,
    this.latitude,
    this.longitude,
  });

  final String region;
  final String fullAddress;

  /// 주소 입력 시 함께 저장하는 좌표 (스펙 2.1.4 — 지금은 목업)
  final double? latitude;
  final double? longitude;
}
