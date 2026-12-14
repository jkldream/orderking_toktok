// 구인공고 등록 폼용 더미 옵션 (.cursorrules 규칙 7).

/// page map 3-6 ② — 17개 공정 (등록 순서 = 드롭다운「전체」)
const mockRegisterTradeOptions = [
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
const mockResidentialProcessOrder = [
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
const mockCommercialProcessOrder = [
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
const mockProcessSpaceFilterLabels = ['전체', '주거공간', '상업공간'];

List<String> processNamesForSpaceFilter(String label) {
  switch (label) {
    case '주거공간':
      return mockResidentialProcessOrder;
    case '상업공간':
      return mockCommercialProcessOrder;
    default:
      return mockRegisterTradeOptions;
  }
}

/// 기술 등급 — 초공 / 준공 / 기공 (문서 통일)
const mockRegisterSkillLevels = ['초공', '준공', '기공'];

const mockRegisterEquipmentOptions = [
  '우마(발판)',
  '타카 세트',
  '레벨기',
  '장비일체(장비비 별도지급)',
];

const mockRegisterPaymentOptions = [
  '당일지급',
  '완료일 지급',
  '1주내',
  '월 지급',
];

class MockAddressOption {
  const MockAddressOption({
    required this.region,
    required this.fullAddress,
  });

  final String region;
  final String fullAddress;
}

const mockAddressOptions = [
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

const mockRegisterEmployerPrefill = (
  name: '홍길동',
  phone: '010-1234-5678',
);

const mockRegisterPrecautions = [
  '상세 설명란에 연락처를 기재할 수 없습니다.',
  '허위 공고 등록 시 이용이 제한될 수 있습니다.',
  '지급 지연 시 플랫폼 정책에 따라 제재될 수 있습니다.',
];

const mockRegisterProTip =
    '현장 사진을 첨부하면 지원률이 30% 이상 높아집니다. (2단계 예정)';

/// 등급별 기본 일당(만원) — order_king_map 5-2-A
const defaultDailyWageManwonByLevel = {
  '초공': 15,
  '준공': 20,
  '기공': 25,
};
