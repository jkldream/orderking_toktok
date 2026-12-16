import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
import 'package:order_king/shared/widgets/ok_chip.dart';

/// 지원 상태 색 — 지원 현황과 지원자 관리가 같은 색을 씁니다.
Color applicationStatusColor(ApplicationStatus status) => switch (status) {
  ApplicationStatus.hired => AppColors.success,
  ApplicationStatus.offered => AppColors.info,
  ApplicationStatus.applied => AppColors.gold,
  ApplicationStatus.rejected => AppColors.error,
  ApplicationStatus.expired => AppColors.textSecondary,
};

/// 상태 배지 (지원 / 제안 받음 · 제안 보냄 / 확정 / 거절 / 만료)
///
/// 같은 값이 기술자 화면에서는 '제안 받음', 업체 화면에서는 '제안 보냄'입니다.
class ApplicationStatusChip extends StatelessWidget {
  const ApplicationStatusChip({
    super.key,
    required this.status,
    this.employerSide = false,
    this.labelOverride,
  });

  final ApplicationStatus status;

  /// 업체 쪽 목록이면 true — '제안 받음' 대신 '제안 보냄'으로 찍습니다.
  final bool employerSide;

  /// 상태 글자를 바꿔 보일 때 (예: 인맥 제안은 아직 기술자 답이 없으면 '수락 대기 중').
  final String? labelOverride;

  @override
  Widget build(BuildContext context) {
    return OkChip(
      label: labelOverride ?? status.labelFor(employerSide: employerSide),
      color: applicationStatusColor(status),
    );
  }
}
