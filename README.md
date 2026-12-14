# Order King

인테리어 업체와 기술자를 연결하는 구인구직 매칭 플랫폼. 스케줄, 장부, 평판 시스템을 모바일에서 관리합니다.

## 기술 스택

| 영역 | 기술 |
|------|------|
| 앱 | Flutter 3.x / Dart |
| 백엔드 | Supabase (PostgreSQL + Auth + Storage) |
| 상태관리 | Riverpod |
| 라우팅 | go_router |

## 시작하기

```bash
cd order_king
cp .env.example .env   # Supabase URL/Key 입력
flutter pub get
flutter run
```

## 프로젝트 구조

```
lib/
├── core/           # 테마, 라우터, 환경설정
├── features/       # 기능별 페이지 (common / employer / worker)
└── shared/         # 공통 위젯, 프로바이더
```

## 개발 로드맵

### Phase 1 — 기반 (현재)
- [x] Flutter 프로젝트 생성
- [x] 3모드 네비게이션 셸 (공통/업체/기술자)
- [x] 다크 네이비 + 골드 테마
- [x] Supabase 코어 스키마 (마이그레이션)
- [ ] Supabase 프로젝트 연결 및 Auth

### Phase 2 — MVP 핵심
- [ ] 회원가입 / 본인인증 (전화번호)
- [ ] 구인공고 CRUD
- [ ] 구직 지원 / 체결 제의
- [ ] 업체 캘린더 (현장 등록)

### Phase 3 — 스케줄 & 장부
- [ ] 공정 스케줄 / 인력 배치
- [ ] 0.5품 품수 정산
- [ ] 구인관리 정산 라이프사이클
- [ ] 인맥 평판 매트릭스

### Phase 4 — 고급 기능
- [ ] 팀장/팀원 관리
- [ ] 기술자 랭킹 (배치 스냅샷)
- [ ] 프리미엄/코인
- [ ] 푸시 알림

### Phase 5 — 배포
- [ ] Android (Play Store)
- [ ] iOS (App Store)
- [ ] CI/CD

## 기획 문서

상위 기획서는 `../docs/` 폴더에 있습니다.

- `master_specification.md` — DB 24테이블, 비즈니스 규칙
- `order_king_map.md` — 기능/로직 설계
- `order_king_page_map.md` — 화면/컴포넌트 매핑

## Supabase 설정

1. [supabase.com](https://supabase.com)에서 프로젝트 생성
2. SQL Editor에서 `supabase/migrations/001_core_schema.sql` 실행
3. `.env`에 URL과 anon key 입력

## 데모 데이터 (가상)

- 데모 데이터는 **`lib/core/mocks/demo_data.dart` 한 파일**에 모여 있고, 화면은 `Mocks.xxx`로만 읽습니다.
- 실제 Supabase를 붙일 때는 **`lib/core/mocks/` 폴더만 지우면** 됩니다. `kUseMockData = false`로 두면 기록형 데이터는 빈 목록으로 시작합니다.
- Supabase 연결 코드는 아직 만들지 않았습니다(화면·목업까지).

## 스키마 대조 메모 (`/workspace/orderking/db/001_core_schema_v1.sql` 초안 기준)

지금은 맞추지 않고, DB 붙일 때 결정할 것만 적어 둡니다.

| 화면 필드 | 스키마 | 상태 |
|---|---|---|
| `JobPostingMock.siteName` | `job_posts.title` / `sites.title` | 이름만 다름 |
| `JobPostingMock.region` ('서울 강남') | `si_do` + `si_gun_gu` | 한 문자열 → 두 컬럼으로 쪼개야 함 |
| `gradeRequirements` (등급별 인원·일당) | `job_posts.headcount`, `daily_wage` 단일 값 | 등급별 표 없음 → 필요하면 별도 테이블 |
| `employer` (체결·구인·평점 덩어리) | `contracts`·`directory_*` 집계 | 컬럼 아님(계산값) |
| `isUrgent`, `viewCount`, `supportCount`, `equipmentNeeded`, `paymentMethods`, `recruitAsTeam`, `offerDailyWage` | 없음 | 컬럼 추가 필요 |
| `EmployerSiteMock.siteName` | `sites.title` | 이름만 다름 |
| `EmployerSiteMock.clientName/clientPhone` | 없음 | `sites`에 고객 연락처 컬럼 없음 |
| `EmployerSiteMock.rainbowIndex` (막대 색) | 없음 | `sites.color_index` 같은 컬럼 필요 |
| `SiteProcessMock.colorOverrideArgb` | `site_processes`에 없음 | `color_override integer` 필요 |
| `SiteProcessMock` 등급별 인원(초/준/기공) | 없음 | 인력배치 테이블 필요 |
| 팀 정산 2단계(팀장 확인 → 팀원 확인) | `contracts.paid_sent_at`(업체 확인) / `paid_confirmed_at`(기술자 확인) | 의미가 거의 같음 — 재사용 가능 |
| 팀 정산 상태값 '정산 전/팀원 확인 대기/확인 완료' | `contracts.status`(제안·체결·입금대기·종결·취소) | 상태값 이름 불일치 |
| 팀원 목록·팀 소속 | `users.is_team_leader` 뿐, 팀 테이블 없음 | `teams`/`team_members` 필요 |
| `Mocks.myProfile.region` ('화성 봉담') | `worker_profiles.active_si_do` + `active_si_gun_gu` | 한 문자열 → 두 컬럼 |
| `Mocks.myProfile.trade` ('목공') | `trade_code` | 코드값 매핑 필요 |
