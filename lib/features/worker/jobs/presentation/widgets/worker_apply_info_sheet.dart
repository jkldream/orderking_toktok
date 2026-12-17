import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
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
