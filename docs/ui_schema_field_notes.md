# UI → DB 스키마 후보 필드 (초안)

> 화면·위젯에 실제로 보이는 props를 모아 둔 메모입니다.  
> Supabase 마이그레이션은 **아직 확정하지 않습니다.** UI가 더 쌓이면 여기에 반영한 뒤 스키마를 확정합니다.

출처 코드: `lib/shared/models/ui_models.dart`, 구인공고/등록 화면.

## profiles (닉네임 덩어리)

| 필드 | UI 출처 | 메모 |
|------|---------|------|
| id | `NicknameBundleData.profileId` | |
| nickname | `nickname` | |
| representative_badge | `representativeBadge` | My 전용. 카드 한 줄 미노출 |
| (스냅샷) total_contracts | `totalContracts` | 체결: 성사 공고 건수 |
| (스냅샷) total_hired_count | `totalHiredCount` | 총 구인: 고용 누적 인원 |
| (스냅샷) rating | `rating` | 10점 만점 |

## partnership / 재고용 통계 (팝오버)

| 필드 | UI 출처 |
|------|---------|
| company_name | `PartnershipSnapshot.companyName` |
| contract_count | `contractCount` |
| rating_by_company | `ratingByCompany` |

## job_postings (구인공고)

| 필드 | UI 출처 | 메모 |
|------|---------|------|
| id | `JobPostingMock.id` | |
| site_name | `siteName` | |
| trade_name / trade_code | `tradeName` | |
| region | `region` | 구/동 공개 |
| address_detail | `addressDetail` | 카드 미노출, 체결 후 공개 |
| skill_level | `skillLevel` | 접힌 카드 칩용 대표 등급 |
| headcount | `headcount` | 합계 인원 |
| daily_wage | `dailyWage` | 최고 일당(원), 정렬용 |
| grade_requirements | `gradeRequirements[]` | 초공/준공/기공별 인원·일당 |
| recruit_as_team | `recruitAsTeam` | |
| offer_daily_wage | `offerDailyWage` | |
| work_start_date | `workStartDate` | |
| work_end_date | `workEndDate` | |
| work_start_time | `workStartTime` | TimeOfDay |
| work_end_time | `workEndTime` | |
| description | `description` | PhoneGuard |
| equipment_needed | `equipmentNeeded[]` | |
| payment_methods | `paymentMethods[]` | |
| employer_name | `employerName` | 펼침 안내만 |
| employer_phone | `employerPhone` | 펼침 미노출 |
| employer_profile_id | `employer.profileId` | |
| is_urgent | `isUrgent` | |
| view_count | `viewCount` | |
| support_count | `supportCount` | |

## site_comments (현장 한마디)

| 필드 | UI 출처 | 메모 |
|------|---------|------|
| comment_id | `SiteCommentMock.id` | |
| post_id | `JobPostingMock.id` | |
| author nickname | `SiteCommentMock.authorNickname` | |
| content | `SiteCommentMock.content` | VARCHAR(20) |
| parent_comment_id | `SiteCommentMock.parentId` | |
| is_author_reply | `SiteCommentMock.isAuthorReply` | |

## job_registration (등록 폼 state)

| 필드 | UI 섹션 | 메모 |
|------|---------|------|
| site_name | 01 | |
| region, address_detail | 01 | 목업 우편번호 |
| trade_name | 02 | 17공정 |
| offer_daily_wage, recruit_as_team | 02 | |
| grade_slots (초공/준공/기공) | 02 | headcount, dailyWageManwon |
| work dates, times | 02 | |
| equipment, description | 03 | |
| payment_methods | 04 | |
| employer_name, employer_phone | 05 | prefill |

## order_projects (업체 현장 · 스케줄 1단계)

| 필드 | UI 출처 | 메모 |
|------|---------|------|
| project_id | `EmployerSiteMock.id` | |
| site_name | `siteName` | |
| work_start_date | `startDate` | |
| work_end_date | `endDate` | |
| rainbow_color_index | `rainbowIndex` | 0~6, `AppColors.rainbow` (현장 대가리·월 달력 띠) |
| processes[] | `SiteProcessMock` | `+ 공정 스케줄` 확정 후 인력배치 활성. 기본색=`AppColors.colorForProcess(name)`, `colorOverrideArgb`면 사용자 지정색 |
| address / client_* | 편집 바텀시트 | 현장명 옆 연필 → `SiteEditBottomSheet`. 삭제는 `SiteDeleteConfirmSheet` |
| senior/mid/junior_man_days_* | `*ManDaysActual/Planned` | 총 투입 품수 목업 |
| labor_costs_by_trade | `laborCostsByTrade` | 공정별 노무비 목업 |
| confirmed_process_names | `confirmedProcessNames` | 공정별 인원 투입 확인 체크 |
| progress_percent 등 | 미니 대시보드 목업 | 2단계 실데이터 연동 |

## 필터·정렬 (조회 파라미터, 테이블은 아님)

- trade / region / skillLevel(`초공` \| `준공` \| `기공`, null=전체). 목록 기본 정렬은 근무 시작일 최신순.

## 업체 스케줄 UI 규칙 (1단계)

- 월 달력: 해당 월 **전체** 현장 연속 막대. 막대색 = 카드 대가리색.
- 하단 카드: 기본 **오늘**, 선택일 기준 기간 겹치는 현장만.

## 다음 UI에서 이어서 쌓을 것

- 랭킹: partition_period, schedule marks  
- 업체 일정 2단계: 공정관리, SiteFocusDetail, 인력배치·품수  
- 구인관리: 지원/체결/정산 라이프사이클  
- 기술자 대시보드: 출역, 안심서류  
