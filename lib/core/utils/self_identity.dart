/// **나 자신인가** — 인맥·팀·후보 목록에서 내 계정을 빼는 기준 한 곳.
///
/// 2026-12-18 구름이 기술자 모드 2차 검수 3: 인맥 후보·장부에 로그인한 본인이
/// 끼어드는 문제. 지금은 데모 계정([Mocks.myProfile])과 같은 닉네임·전화번호·
/// 프로필 id면 '나'로 봅니다. Supabase 로그인이 붙으면
/// `auth.uid()`(로그인한 사용자 id) 비교로 이 함수 하나만 바꾸면 됩니다.
library;

import 'package:order_king/core/mocks/demo_data.dart';

/// 내 프로필 id (업체·기술자 모드 공통 데모 id)
const String kMyWorkerProfileId = 'worker-me';
const String kMyEmployerProfileId = 'emp-me';

/// 내가 쓰는 이름인가 (닉네임·회사명)
bool isMySelfName(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return false;
  return trimmed == Mocks.myProfile.nickname.trim() ||
      trimmed == Mocks.myProfile.companyName.trim();
}

/// 내 전화번호인가
bool isMySelfPhone(String phone) {
  final digits = phone.replaceAll(RegExp('[^0-9]'), '');
  if (digits.isEmpty) return false;
  return digits == Mocks.myProfile.phone.replaceAll(RegExp('[^0-9]'), '');
}

/// 내 프로필 id인가
bool isMySelfProfileId(String id) =>
    id == kMyWorkerProfileId || id == kMyEmployerProfileId;
