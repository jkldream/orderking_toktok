import 'package:order_king/shared/models/ui_models.dart';

/// 구인공고 보드용 더미 데이터 (.cursorrules 규칙 7).
/// UI·providers에 직접 선언하지 않고 이 파일만 수정합니다.

const mockTradeOptions = ['목공', '타일', '도배', '전기', '설비', '도장', '샷시'];

const mockRegionOptions = ['서울 마포', '서울 강남', '서울 송파', '경기 성남', '인천 연수'];

final mockEmployers = [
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

List<JobPostingMock> get mockJobs {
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
      employer: mockEmployers[0],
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
      employer: mockEmployers[1],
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
      employer: mockEmployers[2],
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
      employer: mockEmployers[0],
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
      employer: mockEmployers[2],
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
      employer: mockEmployers[1],
      isUrgent: false,
      viewCount: 112,
      supportCount: 3,
      comments: const [
        SiteCommentMock(id: 'c5', authorNickname: '도장곰', content: '비계 설치됨?'),
      ],
    ),
  ];
}
