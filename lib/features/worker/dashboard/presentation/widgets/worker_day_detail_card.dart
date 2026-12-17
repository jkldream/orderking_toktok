import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:url_launcher/url_launcher.dart';

/// 기술자 '내 스케줄' — 고른 날의 출역 상세.
///
/// 위에서부터 **업체 → 현장·공종 → 품수·그날 노임 → 업체 전화** 순서입니다.
/// 기술자는 현장 이름보다 '어느 업체에서 불렀는지'를 먼저 보기 때문입니다.
///
/// 고치기·이의 신고 자리는 두지 않습니다. 일정이 다르면 업체와 바로 통화하는
/// 것이 이 앱의 방침이라, 업체 전화번호를 눌러 걸 수 있게만 둡니다.
class WorkerDayDetailCard extends StatelessWidget {
  const WorkerDayDetailCard({
    super.key,
    required this.date,
    required this.shifts,
    this.onCall,
    this.onConfirmPaid,
    this.cardColor,
    this.footer,
  });

  final DateTime date;

  /// 그날 출역 (반나절 두 현장이면 두 줄)
  final List<WorkerShiftMock> shifts;

  /// 카드 아래에 붙이는 자리 — 현장 일지 한 줄 (v1)
  final Widget? footer;

  /// 전화 걸기 — 비워 두면 `tel:` 링크를 엽니다. (테스트에서 가로채기용)
  final ValueChanged<String>? onCall;

  /// 그 줄의 그 날 입금 확인 — 업체가 따로 입금하므로 계약(현장)별로 누릅니다.
  /// 비워 두면 버튼을 그리지 않습니다.
  final ValueChanged<WorkerShiftMock>? onConfirmPaid;

  final Color? cardColor;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  String get _dayLabel =>
      '${date.month}월 ${date.day}일 (${_weekdays[date.weekday - 1]})';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: cardColor ?? AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _dayLabel,
                  style: textTheme.titleSmall!.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                shifts.isEmpty ? '출역 없음' : '출역 ${shifts.length}건',
                style: textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (shifts.isEmpty)
            Text(
              '이 날짜에는 출역 기록이 없습니다.\n'
              '일정이 없는 날은 업체 인맥의 가용 달력에 빈 날(가용일)로 보입니다.',
              style: textTheme.bodySmall,
            )
          else ...[
            for (var i = 0; i < shifts.length; i++) ...[
              if (i > 0) const Divider(height: AppSpacing.md),
              _ShiftRow(
                shift: shifts[i],
                textTheme: textTheme,
                onCall: onCall,
                onConfirmPaid: onConfirmPaid,
              ),
            ],
            const Divider(height: AppSpacing.md),
            Text(_summaryLine(), style: textTheme.labelMedium),
          ],
          if (footer != null) ...[
            const Divider(height: AppSpacing.md),
            footer!,
          ],
        ],
      ),
    );
  }

  /// '합계 1품 · 260,000원 · 입금 확인 1건'
  String _summaryLine() {
    final worked = shifts.where((s) => s.poom > 0).toList();
    final poom = shifts.fold<double>(0, (sum, s) => sum + s.poom);
    final amount = shifts.fold<int>(0, (sum, s) => sum + s.amount);
    final paid = worked.where((s) => s.paid).length;
    final pending = worked.length - paid;
    final rest = shifts.length - worked.length;

    final parts = <String>[
      '합계 ${MoneyFormat.poom(poom)}품',
      MoneyFormat.won(amount),
    ];
    if (paid > 0) parts.add('입금 확인 $paid건');
    if (pending > 0) parts.add('체결 예정 $pending건');
    if (rest > 0) parts.add('0품 휴무 $rest건');
    return parts.join(' · ');
  }
}

class _ShiftRow extends StatelessWidget {
  const _ShiftRow({
    required this.shift,
    required this.textTheme,
    this.onCall,
    this.onConfirmPaid,
  });

  final WorkerShiftMock shift;
  final TextTheme textTheme;
  final ValueChanged<String>? onCall;
  final ValueChanged<WorkerShiftMock>? onConfirmPaid;

  Future<void> _dial() async {
    final digits = shift.employerPhone.replaceAll(RegExp('[^0-9+]'), '');
    if (digits.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: digits);
    try {
      await launchUrl(uri);
    } catch (_) {
      // 걸 수 없는 환경(웹 미리보기 등)에서는 번호만 보이게 둡니다.
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPhone = shift.employerPhone.trim().isNotEmpty;
    final overdue = _overdueDays();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                shift.companyName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium!.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _PayBadge(
              paid: shift.paid,
              overdueDays: overdue,
              textTheme: textTheme,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          '${shift.siteName} · ${shift.processName}',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        // 좁은 폰에서 번호가 길면 다음 줄로 내려가게 Wrap을 씁니다.
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xxs,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${MoneyFormat.poom(shift.poom)}품 · ${MoneyFormat.won(shift.amount)}'
              '${shift.changed ? '  *' : ''}',
              style: textTheme.labelMedium!.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            if (hasPhone)
              InkWell(
                onTap: () {
                  if (onCall != null) {
                    onCall!(shift.employerPhone);
                  } else {
                    _dial();
                  }
                },
                borderRadius: AppRadii.borderXs,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xxs,
                    vertical: AppSpacing.hairline,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.call_outlined,
                        size: AppSpacing.iconSm,
                        color: AppColors.gold,
                      ),
                      const SizedBox(width: AppSpacing.xxs),
                      Text(
                        shift.employerPhone,
                        style: textTheme.labelMedium!.copyWith(
                          color: AppColors.gold,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Text('연락처 없음', style: textTheme.bodySmall),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        // 품수를 고친 날 / 0품 휴무 — 왜 그런지 한 줄로 남깁니다 (스펙 1.4)
        if (shift.poom <= 0)
          Text(
            '0품 휴무${shift.changeReason.isEmpty ? '' : ' · ${shift.changeReason}'}'
            ' · 이 날은 정산에서 빠집니다',
            style: textTheme.labelSmall!.copyWith(color: AppColors.info),
          )
        else if (shift.changed)
          Text(
            '품수 변경 * ${shift.changeReason.isEmpty ? '' : '· ${shift.changeReason}'}',
            style: textTheme.labelSmall!.copyWith(color: AppColors.warning),
          ),
        // 입금 — 안 누르면 '미확인 · N일 지남'으로 남고, 누르면 그 날이 완료로 바뀝니다.
        // (자동으로 끝나는 자리도, 이의·신고 자리도 없습니다)
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                _payStatusLine(overdue),
                style: textTheme.bodySmall!.copyWith(
                  color: shift.paid
                      ? AppColors.success
                      : (overdue > 0
                            ? AppColors.warning
                            : AppColors.textSecondary),
                ),
              ),
            ),
            if (!shift.paid && onConfirmPaid != null)
              TextButton(
                onPressed: () => onConfirmPaid!(shift),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.gold,
                  minimumSize: const Size(AppSpacing.zero, AppSpacing.xl),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide(color: AppColors.gold),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadii.borderSm,
                  ),
                ),
                child: const Text(
                  '입금 확인',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// 그 날이 오늘보다 며칠 지났나 (미확인 날의 '경과일')
  int _overdueDays() {
    if (shift.paid) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = today.difference(shift.day).inDays;
    return days > 0 ? days : 0;
  }

  /// '입금 확인 완료 · 12/16 확인' / '미확인 · 2일 지남' / '입금 확인을 기다립니다'
  String _payStatusLine(int overdue) {
    if (shift.paid) {
      final at = shift.paidConfirmedAt;
      return at == null ? '입금 확인 완료' : '입금 확인 완료 · ${at.month}/${at.day} 확인';
    }
    final parts = <String>[overdue > 0 ? '미확인 · $overdue일 지남' : '입금 확인을 기다립니다'];
    if (shift.paymentRequested) parts.add('업체가 확인을 요청했습니다');
    return parts.join(' · ');
  }
}

/// 입금 상태 — 체크(입금 확인 완료) / 점(아직 확인 전: 예정 또는 미확인)
class _PayBadge extends StatelessWidget {
  const _PayBadge({
    required this.paid,
    required this.overdueDays,
    required this.textTheme,
  });

  final bool paid;

  /// 그 날이 오늘보다 며칠 지났나 (지난 날인데 확인이 없으면 '미확인')
  final int overdueDays;
  final TextTheme textTheme;

  String get _label {
    if (paid) return '완료';
    return overdueDays > 0 ? '미확인' : '예정';
  }

  @override
  Widget build(BuildContext context) {
    final color = paid ? AppColors.success : AppColors.warning;
    return Tooltip(
      message: paid
          ? '입금 확인 완료'
          : (overdueDays > 0 ? '미확인 · 아직 입금 확인을 누르지 않았습니다' : '체결 예정'),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            paid ? Icons.check_rounded : Icons.circle,
            size: AppSpacing.xs + AppSpacing.hairline,
            color: color,
          ),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            _label,
            style: textTheme.labelSmall!.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
