import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/constants/app_font_sizes.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';

/// 인맥 장부 — 업체 모드와 기술자 모드가 같은 화면을 씁니다.
///
/// 개념은 양쪽이 같습니다: **내가 부르거나 함께 일한 '사람'만** 저장하고,
/// A/B/C 등급과 메모로 남깁니다. 데이터 출처만 모드마다 다릅니다.
/// - 업체 모드: 내가 부른 기술자 ([Mocks.directory])
/// - 기술자 모드: 내가 팀장으로서 부르거나 함께 일한 기술자·팀원 ([Mocks.workerDirectory])
///
/// 업체는 인맥에 넣지 않습니다. 업체와의 이력은 계약·스케줄 기록에만 남깁니다.
class ContactsLedgerPage extends StatefulWidget {
  const ContactsLedgerPage({
    super.key,
    required this.contacts,
    this.title = '인맥',
    this.emptyMessage = '저장된 인맥이 없습니다.',
    this.emptyHint = '인맥은 함께 일한 사람이 쌓입니다.\n함께 일한 사람을 등급·메모와 함께 저장해 두세요.',
    this.note,
    this.readOnly = false,
  });

  /// 장부에 저장된 사람들 (모드마다 출처가 다름)
  final List<DirectoryContactMock> contacts;

  final String title;
  final String emptyMessage;

  /// 목록이 비었을 때 그 자리에 무엇이 쌓이는지 (한두 줄)
  final String emptyHint;

  /// 제목 아래 한 줄 안내 (없으면 그리지 않음)
  final String? note;

  /// 관리자 열람용 — 전화 버튼을 숨깁니다.
  final bool readOnly;

  @override
  State<ContactsLedgerPage> createState() => _ContactsLedgerPageState();
}

class _ContactsLedgerPageState extends State<ContactsLedgerPage> {
  DirectoryGrade? _filter;

  int _daysAgo(DateTime? day) {
    if (day == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today.difference(day).inDays;
  }

  /// 전화 걸기 — 번호를 화면에 찍지 않고 `tel:` 스킴으로 폰의 다이얼을 엽니다.
  ///
  /// (전에는 이름·번호를 스낵바로만 띄워서 실제로 걸 수 없었습니다)
  Future<void> _dial(DirectoryContactMock contact) async {
    final digits = contact.phone.replaceAll(RegExp('[^0-9+]'), '');
    if (digits.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: digits);
    try {
      await launchUrl(uri);
    } catch (_) {
      // 걸 수 없는 환경(웹 미리보기 등)에서는 아무 일도 하지 않습니다.
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final all = widget.contacts;
    final list = _filter == null
        ? all
        : all.where((c) => c.grade == _filter).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                widget.title,
                style: textTheme.headlineSmall!.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text('${all.length}명 저장', style: textTheme.bodySmall),
            ],
          ),
        ),
        if (widget.note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Text(widget.note!, style: textTheme.bodySmall),
          ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            children: [
              _gradeChip(null, '전체 ${all.length}'),
              for (final grade in DirectoryGrade.values)
                _gradeChip(
                  grade,
                  '${grade.label} ${all.where((c) => c.grade == grade).length}',
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Expanded(
          child: list.isEmpty
              ? OkEmptyState(
                  message: _filter == null
                      ? widget.emptyMessage
                      : '${_filter!.label} 등급 인맥이 없습니다.',
                  hint: _filter == null
                      ? widget.emptyHint
                      : '다른 등급을 골라 보세요.',
                  icon: Icons.people_outline_rounded,
                  actionLabel: _filter == null ? null : '전체 보기',
                  onAction: _filter == null
                      ? null
                      : () => setState(() => _filter = null),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xxl,
                  ),
                  itemCount: list.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (context, index) =>
                      _contactCard(context, list[index]),
                ),
        ),
      ],
    );
  }

  Widget _gradeChip(DirectoryGrade? grade, String label) {
    final on = _filter == grade;
    final color = grade == null ? AppColors.gold : _gradeColor(grade);
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xxs),
      child: GestureDetector(
        onTap: () => setState(() => _filter = grade),
        behavior: HitTestBehavior.opaque,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.n14),
          margin: const EdgeInsets.symmetric(vertical: AppSpacing.n6),
          decoration: BoxDecoration(
            color: on ? color.withValues(alpha: 0.18) : AppColors.chipBackground,
            borderRadius: AppRadii.borderPill,
            border: Border.all(
              color: on ? color : Colors.transparent,
            ),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium!.copyWith(
                  fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                  color: on ? color : AppColors.textSecondary,
                ),
          ),
        ),
      ),
    );
  }

  Color _gradeColor(DirectoryGrade grade) => switch (grade) {
        DirectoryGrade.ace => AppColors.success,
        DirectoryGrade.reserve => AppColors.info,
        DirectoryGrade.normal => AppColors.textSecondary,
      };

  Widget _contactCard(BuildContext context, DirectoryContactMock c) {
    final textTheme = Theme.of(context).textTheme;
    final color = _gradeColor(c.grade);
    final days = _daysAgo(c.lastWorked);

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Text(
              c.nickname.substring(0, 1),
              style: textTheme.titleSmall!.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        c.nickname,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall!.copyWith(fontSize: AppFontSizes.body),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.n7,
                        vertical: AppSpacing.hairline,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.16),
                        borderRadius: AppRadii.borderPill,
                      ),
                      child: Text(
                        '${c.grade.label} ${c.grade.code}',
                        style: textTheme.labelSmall!.copyWith(
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.n3),
                Text(
                  '${c.tradeCode} · ${c.techTier} · 함께 ${c.contractCount}건',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.hairline),
                Text(
                  c.lastWorked == null
                      ? c.memo
                      : '$days일 전 함께 일함${c.memo.isEmpty ? '' : ' · ${c.memo}'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall!.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          if (!widget.readOnly)
            IconButton(
              tooltip: '${c.nickname}에게 전화',
              onPressed: () => _dial(c),
              iconSize: 21,
              color: AppColors.textPrimary,
              style: IconButton.styleFrom(
                minimumSize: const Size(46, 46),
                backgroundColor: AppColors.navyElevated,
                shape: const CircleBorder(),
              ),
              icon: const Icon(Icons.call_outlined),
            ),
        ],
      ),
    );
  }
}
