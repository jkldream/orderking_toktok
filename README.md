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

## 화면 구조 (2026-12 개편)

- 다섯 메뉴: **스케줄 · 구인 · 인맥 · 팀 · My** — 좌우 스와이프와 아래 탭이 같은 PageView를 움직입니다.
- 달력 월 이동은 달력 위 **‹ › 버튼**만 사용합니다. (달력 안 가로 드래그는 메뉴 전환)
- **My > 설정**에서 화면 색(밝게 / 어둡게 / 시스템 따름)을 바꿉니다. 선택은 `shared_preferences`에 남습니다.
- **팀** 메뉴: 팀장 '정산 확인' → 팀원 확인 대기 → 팀원 확인 → 확인 완료 (2단계).

## 웹 배포

```bash
flutter build web --release --base-href /orderking_toktok/ --pwa-strategy=none
# build/web 결과를 gh-pages 브랜치 루트에 올린다. july/ 폴더는 옛 버전이라 지우지 않는다.
```

`.env`는 `.gitignore`에 있어 저장소에 없습니다. 처음 받으면 `cp .env.example .env`로 빈 파일을 만들어야 빌드됩니다.
