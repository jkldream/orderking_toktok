import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/employer/job_register/presentation/widgets/register_select_chip.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 30초 급구 공고 — 현장 등록·팔레트·시뮬레이션 없이 구인 탭에서 단독 게시.
/// (스펙 1.1: 급한 구인은 현장 세팅을 강제하지 않는다. `project_id` 없음 허용)
class UrgentJobSheet extends StatefulWidget {
  const UrgentJobSheet({super.key});

  static Future<JobPostingMock?> show(BuildContext context) {
    return showModalBottomSheet<JobPostingMock>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => const UrgentJobSheet(),
    );
  }

  @override
  State<UrgentJobSheet> createState() => _UrgentJobSheetState();
}

class _UrgentJobSheetState extends State<UrgentJobSheet> {
  final _siteController = TextEditingController();
  String _trade = '목공';
  String _region = Mocks.regionOptions.first;
  String _payment = Mocks.registerPaymentOptions.first;
  int _headcount = 1;
  int _wageManwon = 25;
  DateTime _workDate = DateTime.now();
  bool _team = false;

  @override
  void dispose() {
    _siteController.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      _siteController.text.trim().isNotEmpty && _headcount > 0;

  void _submit() {
    if (!_canSubmit) return;
    final now = DateTime.now();
    final job = JobPostingMock(
      id: 'job-urgent-${now.millisecondsSinceEpoch}',
      siteName: _siteController.text.trim(),
      tradeName: _trade,
      region: _region,
      skillLevel: SkillLevel.senior,
      headcount: _headcount,
      dailyWage: _wageManwon * 10000,
      workStartDate: _workDate,
      workEndDate: _workDate,
      description: '급구 · 바로 투입 가능한 $_trade 기술자를 찾습니다.',
      equipmentNeeded: const [],
      employer: Mocks.employers.first,
      isUrgent: true,
      gradeRequirements: [
        GradeRequirement(
          skillLevel: SkillLevel.senior,
          headcount: _headcount,
          dailyWageWon: _wageManwon * 10000,
        ),
      ],
      recruitAsTeam: _team,
      paymentMethods: [_payment],
      employerName: Mocks.registerEmployerPrefill.name,
      employerPhone: Mocks.registerEmployerPrefill.phone,
    );
    Navigator.of(context).pop(job);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final dateLabel = '${_workDate.month}월 ${_workDate.day}일';

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          MediaQuery.of(context).viewInsets.bottom + AppSpacing.md,
        ),
        child: ListView(
          shrinkWrap: true,
          children: [
            Row(
              children: [
                Icon(Icons.bolt_rounded, color: AppColors.gold),
                const SizedBox(width: AppSpacing.xxs),
                Text('30초 급구 공고', style: textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '현장 세팅 없이 지금 바로 사람을 부릅니다. 공고는 구인 탭 맨 위에 긴급으로 올라갑니다.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _siteController,
              decoration: const InputDecoration(labelText: '현장명'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _trade,
              decoration: const InputDecoration(labelText: '공종'),
              items: Mocks.registerTradeOptions
                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _trade = v);
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _region,
                    decoration: const InputDecoration(labelText: '지역'),
                    items: Mocks.regionOptions
                        .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _region = v);
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _workDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 30)),
                      );
                      if (picked != null) setState(() => _workDate = picked);
                    },
                    child: Text(dateLabel),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Text('인원', style: textTheme.titleSmall),
                IconButton(
                  onPressed: _headcount > 1
                      ? () => setState(() => _headcount -= 1)
                      : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text('$_headcount명', style: textTheme.titleSmall),
                IconButton(
                  onPressed: () => setState(() => _headcount += 1),
                  icon: const Icon(Icons.add_circle_outline),
                ),
                const Spacer(),
                Text('일당', style: textTheme.titleSmall),
                IconButton(
                  onPressed: _wageManwon > 10
                      ? () => setState(() => _wageManwon -= 1)
                      : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text('$_wageManwon만', style: textTheme.titleSmall),
                IconButton(
                  onPressed: () => setState(() => _wageManwon += 1),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text('지급 방식', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xxs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final p in Mocks.registerPaymentOptions)
                  RegisterSelectChip(
                    label: p,
                    selected: _payment == p,
                    onSelected: (_) => setState(() => _payment = p),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              children: [
                RegisterSelectChip(
                  label: '팀으로 구함',
                  selected: _team,
                  onSelected: (v) => setState(() => _team = v),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            ElevatedButton(
              onPressed: _canSubmit ? _submit : null,
              child: const Text('급구 공고 올리기'),
            ),
          ],
        ),
      ),
    );
  }
}
