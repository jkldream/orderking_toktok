import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/worker/profile/application/worker_profile_provider.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 지원할 때 필요한 값 — 전화번호 · 공종 · 등급 (스펙 0.3).
///
/// 구경·가입은 자유롭고, **지원 버튼을 누르는 이 순간에만** 이 셋을 채웁니다.
/// 전화번호는 체결 뒤 상대에게 열리는 유일한 연락 수단이라 여기서 꼭 받습니다.
class WorkerApplyInfo {
  const WorkerApplyInfo({
    required this.phone,
    required this.trade,
    required this.techTier,
  });

  final String phone;
  final String trade;
  final String techTier;
}

/// 지원 전 필수 정보 시트 — 이미 다 있으면 [profile]만 넘겨 바로 지원합니다.
/// (화면 쪽에서 `profile.isApplyReady`로 먼저 확인)
Future<WorkerApplyInfo?> showWorkerApplyInfoSheet(
  BuildContext context, {
  required JobPostingMock job,
  required WorkerProfile profile,
}) {
  return showModalBottomSheet<WorkerApplyInfo>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.navySurface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.lg)),
    ),
    builder: (sheetContext) => _WorkerApplyInfoSheet(job: job, profile: profile),
  );
}

/// 지원 전 확인 시트 — **현장·기간·일당·등급·지급 방식을 그대로 보여 주고**
/// `[지원하기]`를 한 번 더 눌러야 실제로 지원됩니다.
/// (2026-12-18 구름이 기술자 2차 검수 1: 지원 확인 단계)
///
/// `true`면 그대로 지원합니다.
Future<bool> showWorkerApplyConfirmSheet(
  BuildContext context, {
  required JobPostingMock job,
  required String techTier,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.navySurface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.lg)),
    ),
    builder: (sheetContext) =>
        _WorkerApplyConfirmSheet(job: job, techTier: techTier),
  );
  return result ?? false;
}

class _WorkerApplyConfirmSheet extends StatelessWidget {
  const _WorkerApplyConfirmSheet({required this.job, required this.techTier});

  final JobPostingMock job;
  final String techTier;

  static String _md(DateTime d) => '${d.month}/${d.day}';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final days = job.workEndDate.difference(job.workStartDate).inDays + 1;
    final payMethod = job.paymentMethods.isEmpty
        ? '당일'
        : job.paymentMethods.first;

    Widget row(String label, String value, {Key? key}) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: AppSpacing.iconHero,
            child: Text(label, style: textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              key: key,
              style: textTheme.bodyMedium!.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '지원 전 확인',
              key: const Key('worker-apply-confirm-title'),
              style: textTheme.titleMedium!.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '아래 조건으로 지원합니다. 지원하면 업체 지원자 목록에 올라가고, '
              '체결은 업체 제안 뒤 내가 [체결하기]를 눌러 확정합니다.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            row('현장', job.siteName, key: const Key('worker-apply-confirm-site')),
            row(
              '공종',
              '${job.tradeName} · $techTier',
              key: const Key('worker-apply-confirm-trade'),
            ),
            row('지역', job.region),
            row(
              '근무',
              '${_md(job.workStartDate)}~${_md(job.workEndDate)} · $days일 '
              '${job.workStartTime}~${job.workEndTime}',
              key: const Key('worker-apply-confirm-period'),
            ),
            row(
              '일당',
              '${MoneyFormat.won(job.dailyWage)} · $payMethod 지급',
              key: const Key('worker-apply-confirm-wage'),
            ),
            row('모집', '${job.headcount}명'),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: AppSpacing.xxl,
              child: ElevatedButton(
                key: const Key('worker-apply-confirm-submit'),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text(
                  '이 조건으로 지원하기',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkerApplyInfoSheet extends StatefulWidget {
  const _WorkerApplyInfoSheet({required this.job, required this.profile});

  final JobPostingMock job;
  final WorkerProfile profile;

  @override
  State<_WorkerApplyInfoSheet> createState() => _WorkerApplyInfoSheetState();
}

class _WorkerApplyInfoSheetState extends State<_WorkerApplyInfoSheet> {
  late final TextEditingController _phone =
      TextEditingController(text: widget.profile.phone);
  late String _trade = widget.profile.trade.trim().isNotEmpty
      ? widget.profile.trade.trim()
      : widget.job.tradeName;
  late String _tier = widget.job.skillLevel.label;
  String? _phoneError;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _submit() {
    final phone = _phone.text.trim();
    final digits = phone.replaceAll(RegExp('[^0-9]'), '');
    if (digits.length < 9) {
      setState(() => _phoneError = '전화번호를 정확히 적어 주세요 (예: 010-1234-5678)');
      return;
    }
    Navigator.of(context).pop(
      WorkerApplyInfo(phone: phone, trade: _trade, techTier: _tier),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final trades = <String>{
      widget.job.tradeName,
      ...Mocks.registerTradeOptions,
    }.toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          MediaQuery.of(context).viewInsets.bottom + AppSpacing.md,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('지원 전 확인', style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '${widget.job.siteName} · ${widget.job.tradeName}\n'
                '지원에는 전화번호·공종·등급만 있으면 됩니다. '
                '나머지 프로필은 나중에 채워도 됩니다.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              Text('전화번호', style: textTheme.labelMedium),
              const SizedBox(height: AppSpacing.xxs),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  hintText: '010-0000-0000',
                  errorText: _phoneError,
                  helperText: '체결이 확정되면 이 번호가 상대에게 열립니다',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text('공종', style: textTheme.labelMedium),
              const SizedBox(height: AppSpacing.xxs),
              DropdownButtonFormField<String>(
                initialValue: _trade,
                isExpanded: true,
                items: [
                  for (final trade in trades)
                    DropdownMenuItem(value: trade, child: Text(trade)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _trade = value);
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              Text('등급', style: textTheme.labelMedium),
              const SizedBox(height: AppSpacing.xxs),
              Wrap(
                spacing: AppSpacing.xs,
                children: [
                  for (final tier in Mocks.registerSkillLevels)
                    ChoiceChip(
                      label: Text(tier),
                      selected: _tier == tier,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _tier = tier),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              ElevatedButton(
                onPressed: _submit,
                child: const Text('지원하기'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
