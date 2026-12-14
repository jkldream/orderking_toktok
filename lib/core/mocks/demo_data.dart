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

  /// 업체 스케줄 목업 현장 (.cursorrules 규칙 7) — 오늘 기준 상대 일자
  static List<EmployerSiteMock> _sites() {
    final t = _today();
    return [
      EmployerSiteMock(
        id: 'site-1',
        siteName: '강남 자이 아파트 인테리어',
        address: '서울시 강남구 역삼동 123-45',
        clientName: '홍길동',
        clientPhone: '010-568-5862',
        startDate: _add(t, -2),
        endDate: _add(t, 13),
        rainbowIndex: 0,
        processes: [
          // 현실적으로 공정 기간이 거의 겹치지 않게 순차 배치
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
        lifecycleBadge: '🚧 공정진행',
      ),
      EmployerSiteMock(
        id: 'site-2',
        siteName: '분당 정자 오피스',
        address: '경기도 성남시 분당구 정자동 88',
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
      ),
      EmployerSiteMock(
        id: 'site-3',
        siteName: '마포 망원 상가',
        address: '서울시 마포구 망원동 45-1',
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
        lifecycleBadge: '🚧 공정진행',
      ),
      EmployerSiteMock(
        id: 'site-4',
        siteName: '송파 잠실 주상복합',
        address: '서울시 송파구 잠실동 10',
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
    ];
  }


  /// 구인공고 보드용 더미 데이터 (.cursorrules 규칙 7).
  /// UI·providers에 직접 선언하지 않고 이 파일만 수정합니다.

  static const tradeOptions = ['목공', '타일', '도배', '전기', '설비', '도장', '샷시'];

  static const regionOptions = ['서울 마포', '서울 강남', '서울 송파', '경기 성남', '인천 연수'];

  static final employers = [
    const NicknameBundleData(
      profileId: 'emp-1',
      nickname: '한빛소장',
      totalContracts: 128,
      totalHiredCount: 340,
      rating: 9.4,
      topPartnerships: [
        PartnershipSnapshot(
          companyName: '대성인테리어',
          contractCount: 22,
          ratingByCompany: 9.6,
        ),
        PartnershipSnapshot(
          companyName: '블루하우스',
          contractCount: 15,
          ratingByCompany: 9.2,
        ),
      ],
    ),
    const NicknameBundleData(
      profileId: 'emp-2',
      nickname: '공간팀장',
      totalContracts: 67,
      totalHiredCount: 154,
      rating: 8.9,
      topPartnerships: [
        PartnershipSnapshot(
          companyName: '오픈스튜디오',
          contractCount: 11,
          ratingByCompany: 9.0,
        ),
      ],
    ),
    const NicknameBundleData(
      profileId: 'emp-3',
      nickname: '라인파트너스',
      totalContracts: 203,
      totalHiredCount: 512,
      rating: 9.7,
      topPartnerships: [
        PartnershipSnapshot(
          companyName: '노을공사',
          contractCount: 40,
          ratingByCompany: 9.8,
        ),
        PartnershipSnapshot(
          companyName: '시공킹',
          contractCount: 28,
          ratingByCompany: 9.5,
        ),
        PartnershipSnapshot(
          companyName: '빌드온',
          contractCount: 19,
          ratingByCompany: 9.4,
        ),
      ],
    ),
  ];

  /// 구인공고 목록
  static List<JobPostingMock> get jobPostings =>
      kUseMockData ? _jobPostings() : const <JobPostingMock>[];

  static List<JobPostingMock> _jobPostings() {
    final now = DateTime.now();
    return [
      JobPostingMock(
        id: 'job-1',
        siteName: '망원동 오피스텔 인테리어',
        tradeName: '목공',
        region: '서울 마포',
        skillLevel: SkillLevel.senior,
        headcount: 2,
        dailyWage: 280000,
        workStartDate: now.add(const Duration(days: 2)),
        workEndDate: now.add(const Duration(days: 10)),
        description: '내부 붙박이장·몰딩 시공. 우마 준비 부탁드립니다. 점심 제공.',
        equipmentNeeded: const ['우마', '전동드릴'],
        employer: employers[0],
        isUrgent: true,
        viewCount: 186,
        supportCount: 5,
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
        tradeName: '타일',
        region: '서울 송파',
        skillLevel: SkillLevel.mid,
        headcount: 3,
        dailyWage: 250000,
        workStartDate: now.add(const Duration(days: 5)),
        workEndDate: now.add(const Duration(days: 12)),
        description: '화장실·주방 타일 교체. 자재는 현장 반입 완료.',
        equipmentNeeded: const ['컷터', '수평기'],
        employer: employers[1],
        viewCount: 94,
        supportCount: 2,
        comments: const [
          SiteCommentMock(id: 'c3', authorNickname: '타일준', content: '자재 현장 있나요?'),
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
        tradeName: '도배',
        region: '경기 성남',
        skillLevel: SkillLevel.junior,
        headcount: 1,
        dailyWage: 180000,
        workStartDate: now.add(const Duration(days: 1)),
        workEndDate: now.add(const Duration(days: 3)),
        description: '실크벽지 교체. 초공 가능, 팀장 동행.',
        equipmentNeeded: const ['도배칼', '솔'],
        employer: employers[2],
        viewCount: 41,
        supportCount: 1,
      ),
      JobPostingMock(
        id: 'job-4',
        siteName: '청담 빌라 전기',
        tradeName: '전기',
        region: '서울 강남',
        skillLevel: SkillLevel.senior,
        headcount: 1,
        dailyWage: 320000,
        workStartDate: now.add(const Duration(days: 7)),
        workEndDate: now.add(const Duration(days: 9)),
        description: '조명·콘센트 추가 배선. 자격증 사본 지참.',
        equipmentNeeded: const ['테스터', '절단기'],
        employer: employers[0],
        viewCount: 210,
        supportCount: 8,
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
        tradeName: '샷시',
        region: '인천 연수',
        skillLevel: SkillLevel.mid,
        headcount: 2,
        dailyWage: 240000,
        workStartDate: now.add(const Duration(days: 4)),
        workEndDate: now.add(const Duration(days: 6)),
        description: '전면 창호 교체. 주차 가능.',
        equipmentNeeded: const ['실리콘건'],
        employer: employers[2],
        viewCount: 67,
        supportCount: 0,
      ),
      JobPostingMock(
        id: 'job-6',
        siteName: '마포 주택 도장',
        tradeName: '도장',
        region: '서울 마포',
        skillLevel: SkillLevel.mid,
        headcount: 2,
        dailyWage: 220000,
        workStartDate: now.add(const Duration(days: 8)),
        workEndDate: now.add(const Duration(days: 11)),
        description: '외벽·내부 수성페인트. 비계 설치됨.',
        equipmentNeeded: const ['롤러', '보호구'],
        employer: employers[1],
        isUrgent: false,
        viewCount: 112,
        supportCount: 3,
        comments: const [
          SiteCommentMock(id: 'c5', authorNickname: '도장곰', content: '비계 설치됨?'),
        ],
      ),
    ];
  }

  // 구인공고 등록 폼용 더미 옵션 (.cursorrules 규칙 7).

  /// page map 3-6 ② — 17개 공정 (등록 순서 = 드롭다운「전체」)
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
  ];

  /// 주거 공간 공정 순서 (공사 흐름)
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

  /// 상업 공간 공정 순서 (공사 흐름)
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

  /// 공정 스케줄 공간 필터 라벨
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

  static const registerEquipmentOptions = [
    '우마(발판)',
    '타카 세트',
    '레벨기',
    '장비일체(장비비 별도지급)',
  ];

  static const registerPaymentOptions = [
    '당일지급',
    '완료일 지급',
    '1주내',
    '월 지급',
  ];

  static const addressOptions = [
    MockAddressOption(
      region: '서울 강남',
      fullAddress: '서울특별시 강남구 역삼동 123-45',
    ),
    MockAddressOption(
      region: '서울 마포',
      fullAddress: '서울특별시 마포구 망원동 67-8',
    ),
    MockAddressOption(
      region: '서울 송파',
      fullAddress: '서울특별시 송파구 잠실동 101-2',
    ),
    MockAddressOption(
      region: '경기 성남',
      fullAddress: '경기도 성남시 분당구 정자동 55-1',
    ),
    MockAddressOption(
      region: '인천 연수',
      fullAddress: '인천광역시 연수구 송도동 88-9',
    ),
  ];

  static const registerEmployerPrefill = (
    name: '홍길동',
    phone: '010-1234-5678',
  );

  static const registerPrecautions = [
    '상세 설명란에 연락처를 기재할 수 없습니다.',
    '허위 공고 등록 시 이용이 제한될 수 있습니다.',
    '지급 지연 시 플랫폼 정책에 따라 제재될 수 있습니다.',
  ];

  static const registerProTip =
      '현장 사진을 첨부하면 지원률이 30% 이상 높아집니다. (2단계 예정)';

  /// 등급별 기본 일당(만원) — order_king_map 5-2-A
  static const defaultDailyWageManwonByLevel = {
    '초공': 15,
    '준공': 20,
    '기공': 25,
  };


  // ── 인맥(장부) ───────────────────────────────────────────────────
  /// 업체가 저장한 기술자 장부. 등급 A/B/C 가 곧 평가가 됩니다.
  static List<DirectoryContactMock> get directory =>
      kUseMockData ? _directory() : const <DirectoryContactMock>[];

  static List<DirectoryContactMock> _directory() {
    final t = DateTime.now();
    DateTime ago(int days) => DateTime(t.year, t.month, t.day)
        .subtract(Duration(days: days));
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
        lastWorked: ago(52),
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
    days: 12,
    poom: 1.0,
    dailyWage: 260000,
  );
  static const _team2 = TeamMember(
    id: 'm2',
    name: '박정수',
    trade: '문틀·중문',
    days: 9,
    poom: 1.0,
    dailyWage: 250000,
  );
  static const _team3 = TeamMember(
    id: 'm3',
    name: '이현우',
    trade: '목공',
    days: 7,
    poom: 0.5,
    dailyWage: 260000,
  );
  static const _team4 = TeamMember(
    id: 'm4',
    name: '최민재',
    trade: '집기',
    days: 5,
    poom: 1.0,
    dailyWage: 240000,
  );

  /// 팀장이 초대장을 보낸 회원 — 아직 오케이하지 않아 팀원이 아니고, 정산에도 안 들어감
  static const _teamInvited = TeamMember(
    id: 'm5',
    name: '한지훈',
    trade: '전기',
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
    days: 4,
    poom: 1.0,
    dailyWage: 240000,
    membership: TeamMembership.left,
  );

  // ── 기술자 내 스케줄(이번 달 수입) ──────────────────────────────
  /// 기술자 본인의 이번 달 일한 날짜 × 품수 × 노임.
  /// (팀 정산은 팀장이 보는 팀원 데이터, 여기는 내 수입만 봅니다)
  static WorkerIncomeMock get workerIncome =>
      kUseMockData ? _workerIncome : WorkerIncomeMock.empty;

  /// 12일 × 1품 × 26만원 = 3,120,000원 — 그중 8일치가 입금 확인 완료,
  /// 4일치가 체결 예정으로 남아 있는 상태.
  static const _workerIncome = WorkerIncomeMock(
    days: 12,
    poom: 1.0,
    dailyWage: 260000,
    paidDays: 8,
  );

  // ── My ──────────────────────────────────────────────────────────
  /// 내 프로필 (데모). 실제 연결 시 profiles / companies 테이블이 됩니다.
  static const myProfile = (
    nickname: '봉담 목수',
    companyName: '봉담 인테리어',
    trade: '목공',
    careerYears: 23,
    region: '화성 봉담',
  );
}

/// 기술자 본인의 이번 달 수입 (데모).
///
/// 일한 날짜(days) × 하루 품수(poom) × 하루 노임(dailyWage)에서 합계를 뽑고,
/// 그중 입금 확인이 끝난 날짜(paidDays)만 따로 나눠 보여 줍니다.
class WorkerIncomeMock {
  const WorkerIncomeMock({
    required this.days,
    required this.poom,
    required this.dailyWage,
    required this.paidDays,
  });

  /// 기록이 없을 때 (kUseMockData = false)
  static const empty = WorkerIncomeMock(
    days: 0,
    poom: 1.0,
    dailyWage: 0,
    paidDays: 0,
  );

  /// 이번 달 일한 날짜 수
  final int days;

  /// 하루 품수 (1품 = 그날 하루치)
  final double poom;

  /// 하루 노임(원)
  final int dailyWage;

  /// 그중 입금 확인이 끝난 날짜 수
  final int paidDays;

  int get amountPerDay => (poom * dailyWage).round();

  int get paidAmount => paidDays * amountPerDay;

  int get upcomingDays => days > paidDays ? days - paidDays : 0;

  int get upcomingAmount => upcomingDays * amountPerDay;

  int get totalAmount => days * amountPerDay;
}

/// 구인공고 등록 폼의 주소 선택지 (데모).
class MockAddressOption {
  const MockAddressOption({
    required this.region,
    required this.fullAddress,
  });

  final String region;
  final String fullAddress;
}
