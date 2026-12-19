import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// **공고 조건 스냅샷** 보기 — 지원·체결한 그때의 조건 (스펙 3.1).
///
/// 공고가 마감되거나 운영자가 내려도 이 시트는 그대로 열립니다. 조건은 지원·체결
/// 순간에 복사해 둔 값이라, 공고를 더는 찾을 수 없어도 무엇을 약속했는지 남습니다.
Future<void> showJobSnapshotSheet(
  BuildContext context, {
  required JobConditionSnapshot snapshot,
  required String title,
  String statusLabel = '',
  bool showAddressDetail = false,
  String myGrade = '',
  int myDailyWage = 0,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.navySurface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.lg)),
    ),
    builder: (sheetContext) => _JobSnapshotSheet(
      snapshot: snapshot,
      title: title,
      statusLabel: statusLabel,
      showAddressDetail: showAddressDetail,
      myGrade: myGrade,
      myDailyWage: myDailyWage,
    ),
  );
}

class _JobSnapshotSheet extends StatelessWidget {
  const _JobSnapshotSheet({
    required this.snapshot,
    required this.title,
    required this.statusLabel,
    required this.showAddressDetail,
    this.myGrade = '',
    this.myDailyWage = 0,
  });

  final JobConditionSnapshot snapshot;
  final String title;
  final String statusLabel;
  final bool showAddressDetail;

  /// 내가 골라 지원한 등급과 그 등급의 일당 — 지원·제안 시트에서만 보여 줍니다.
  final String myGrade;
  final int myDailyWage;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  String _date(DateTime d) => '${d.month}/${d.day}(${_weekdays[d.weekday - 1]})';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final grades = snapshot.grades.where((g) => g.headcount > 0).toList();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(title, style: textTheme.titleMedium),
                  ),
                  if (statusLabel.isNotEmpty)
                    Text(
                      statusLabel,
                      style: textTheme.labelMedium!.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '지원·체결한 그때의 조건입니다 · '
                '${snapshot.takenAt.month}/${snapshot.takenAt.day} 저장',
                style: textTheme.labelSmall!.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              _row(textTheme, '현장', snapshot.siteName),
              _row(textTheme, '구인자', snapshot.employerName),
              _row(textTheme, '공종', snapshot.trade),
              _row(
                textTheme,
                '지역',
                showAddressDetail && snapshot.addressDetail.isNotEmpty
                    ? '${snapshot.region} ${snapshot.addressDetail}'
                    : '${snapshot.region} · 상세 주소는 체결 후 공개',
              ),
              _row(
                textTheme,
                '근무 기간',
                '${_date(snapshot.workStartDate)} ~ ${_date(snapshot.workEndDate)}'
                ' · ${snapshot.workStartTime}~${snapshot.workEndTime}',
              ),
              _row(
                textTheme,
                '모집',
                snapshot.isOpenGradePool
                    ? [
                        '${snapshot.openGradeLabel} · ${snapshot.headcount}명',
                        for (final g in snapshot.grades)
                          '${g.skillLevel.label} '
                              '${MoneyFormat.won(g.dailyWageWon)}',
                      ].join(' · ')
                    : grades.isEmpty
                    ? '${snapshot.headcount}명'
                    : grades
                          .map(
                            (g) =>
                                '${g.skillLevel.label} ${g.headcount}명 '
                                '(${MoneyFormat.won(g.dailyWageWon)})',
                          )
                          .join(' · '),
              ),
              if (myGrade.trim().isNotEmpty)
                _row(
                  textTheme,
                  '지원 등급',
                  myDailyWage > 0
                      ? '${myGrade.trim()} · 일당 '
                            '${MoneyFormat.won(myDailyWage)}'
                      : myGrade.trim(),
                ),
              _row(textTheme, '지급 방식', snapshot.payMethod),
              if (snapshot.equipmentNeeded.isNotEmpty)
                _row(textTheme, '준비물', snapshot.equipmentNeeded.join(' · ')),
              if (snapshot.parkingAvailable != null)
                _row(
                  textTheme,
                  '주차',
                  snapshot.parkingAvailable! ? '가능' : '불가',
                ),
              if (snapshot.mealProvided != null)
                _row(textTheme, '식사', snapshot.mealProvided! ? '제공' : '미제공'),
              if (snapshot.isTeam) _row(textTheme, '구인 형태', '팀'),
              _row(textTheme, '구인 차수', '${snapshot.round}차'),
              if (snapshot.description.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text('현장 설명', style: textTheme.labelMedium),
                const SizedBox(height: AppSpacing.xxs),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.navyElevated,
                    borderRadius: AppRadii.borderSm,
                  ),
                  child: Text(snapshot.description, style: textTheme.bodySmall),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('닫기'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(TextTheme textTheme, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: textTheme.bodySmall!.copyWith(color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
