import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/applications/application/application_models.dart';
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
    builder: (sheetContext) =>
        _WorkerApplyInfoSheet(job: job, profile: profile),
  );
}

/// 지원 전 확인 결과 — 지원할 때 팀장이 희망 구성과 다르게 **제안 등급 구성**을
/// 보낼 수 있습니다 (스펙 1.2, v1.10.0). 그대로 지원하면 [proposedGradeMix]가 null입니다.
///
/// [techTier]는 이 시트에서 **골라서 지원한 등급**입니다 (2026-12-19 팀장 지시 —
/// 자기 등급 이하로 낮춰서 지원 가능).
class WorkerApplyProposal {
  const WorkerApplyProposal({
    required this.techTier,
    this.proposedGradeMix,
    this.proposalMemo = '',
  });

  /// 지원할 때 고른 등급 — 예: 기공이 준공 자리로 지원 → '준공'
  final String techTier;

  /// 희망 구성과 다른 제안 구성 `{'기공': 1, '준공': 2, '초공': 0}` — 그대로면 null
  final Map<String, int>? proposedGradeMix;

  /// 제안 메모 — 간단한 이유 한 줄
  final String proposalMemo;

  bool get hasProposal => proposedGradeMix != null;
}

/// 지원 전 확인 시트 — **현장·기간·일당·등급·지급 방식을 그대로 보여 주고**
/// `[이 조건으로 지원하기]`를 한 번 더 눌러야 실제로 지원됩니다.
/// (2026-12-18 구름이 기술자 2차 검수 1: 지원 확인 단계)
///
/// 이 시트에서 워커는 **지원할 등급을 직접 고릅니다** — 자기 등급 이하로 낮춰서
/// 지원할 수 있습니다 (예: 기공이 준공 자리로). 또 팀장은 희망 구성과 다른
/// **제안 등급 구성**과 메모를 적을 수 있습니다 (스펙 1.2 희망/제안 구성 — 금액 차이 표시 없음).
/// 취소하면 null을 돌려줍니다.
Future<WorkerApplyProposal?> showWorkerApplyConfirmSheet(
  BuildContext context, {
  required JobPostingMock job,
  required String profileTier,
  String initialTier = '',
}) async {
  final result = await showModalBottomSheet<WorkerApplyProposal>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.navySurface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.lg)),
    ),
    builder: (sheetContext) => _WorkerApplyConfirmSheet(
      job: job,
      profileTier: profileTier,
      initialTier: initialTier,
    ),
  );
  return result;
}

class _WorkerApplyConfirmSheet extends StatefulWidget {
  const _WorkerApplyConfirmSheet({
    required this.job,
    required this.profileTier,
    this.initialTier = '',
  });

  final JobPostingMock job;

  /// 내 프로필 등급 (예: 기공) — 이 등급 이하로만 지원할 수 있습니다
  final String profileTier;

  /// 앞 시트에서 이미 고른 등급 (있으면 그 등급으로 시작)
  final String initialTier;

  @override
  State<_WorkerApplyConfirmSheet> createState() =>
      _WorkerApplyConfirmSheetState();
}

class _WorkerApplyConfirmSheetState extends State<_WorkerApplyConfirmSheet> {
  static const _grades = ['기공', '준공', '초공'];

  /// 희망 구성 — 공고가 모집하는 등급별 인원
  late final Map<String, int> _desired;

  /// 제안 구성 — 처음에는 희망 구성 그대로, 여기서 고치면 제안이 됩니다.
  late final Map<String, int> _proposed;
  final _memoController = TextEditingController();

  /// 제안 등급 구성 — 기본 접힘, 토글을 눌렀을 때만 펼칩니다.
  bool _proposalExpanded = false;

  /// 내가 지원할 수 있는 등급 (공고 모집 등급 ∩ 내 등급 이하), 높은 순
  late final List<String> _options;

  /// 고른 지원 등급
  late String _grade;

  JobPostingMock get job => widget.job;

  static String _md(DateTime d) => '${d.month}/${d.day}';

  @override
  void initState() {
    super.initState();
    _options = applicableApplyGrades(job, widget.profileTier);
    _grade = _options.contains(widget.initialTier)
        ? widget.initialTier
        : defaultApplyGrade(job, widget.profileTier);
    _desired = <String, int>{for (final g in _grades) g: 0};
    for (final req in job.effectiveGradeRequirements) {
      if (req.headcount <= 0) continue;
      _desired[req.skillLevel.label] =
          (_desired[req.skillLevel.label] ?? 0) + req.headcount;
    }
    if (_desired.values.every((v) => v == 0)) {
      _desired[_grade] = job.headcount > 0 ? job.headcount : 1;
    }
    _proposed = Map<String, int>.from(_desired);
  }

  @override
  void dispose() {
    _memoController.dispose();
    super.dispose();
  }

  String _mixLabel(Map<String, int> mix) {
    final parts = [
      for (final g in _grades)
        if ((mix[g] ?? 0) > 0) '$g ${mix[g]}',
    ];
    return parts.isEmpty ? '없음' : parts.join(' · ');
  }

  /// 모집 줄 — 복수 등급 공개 모집은 `기공·준공 · 1명`, 기존 공고는 등급별 인원
  String get _desiredLabel =>
      job.isOpenGradePool ? job.recruitHeadcountLabel : _mixLabel(_desired);

  bool get _changed {
    for (final g in _grades) {
      if ((_proposed[g] ?? 0) != (_desired[g] ?? 0)) return true;
    }
    return false;
  }

  void _submit() {
    if (_options.isEmpty) return;
    final memo = _memoController.text.trim();
    final total = _proposed.values.fold<int>(0, (s, v) => s + v);
    if (_changed && total <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('제안 구성에는 최소 1명이 있어야 합니다.')));
      return;
    }
    Navigator.of(context).pop(
      WorkerApplyProposal(
        techTier: _grade,
        proposedGradeMix: _changed ? Map<String, int>.from(_proposed) : null,
        proposalMemo: memo,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final days = job.workEndDate.difference(job.workStartDate).inDays + 1;
    final payMethod = job.paymentMethods.isEmpty
        ? '당일'
        : job.paymentMethods.first;
    final gradeWage = job.dailyWageForGrade(_grade);
    // 복수 등급 공개 모집은 등급별 인원 구성(제안 등급 구성)이 없어 제안 칸을 감춥니다.
    final showProposal = !job.isOpenGradePool;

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
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          MediaQuery.of(context).viewInsets.bottom + AppSpacing.md,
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
              '지원하면 업체 지원자 목록에 올라갑니다 · 체결은 내가 [체결하기]로 확정합니다.',
              key: const Key('worker-apply-intro'),
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            row(
              '현장',
              job.siteName,
              key: const Key('worker-apply-confirm-site'),
            ),
            row(
              '공종',
              '${job.tradeName} · $_grade',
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
              '${MoneyFormat.won(gradeWage)} · $payMethod 지급',
              key: const Key('worker-apply-confirm-wage'),
            ),
            row(
              '모집',
              job.isOpenGradePool
                  ? job.recruitHeadcountLabel
                  : '${job.headcount}명',
            ),
            if (showProposal)
              row(
                '모집 등급',
                _desiredLabel,
                key: const Key('worker-apply-desired-mix'),
              ),
            const SizedBox(height: AppSpacing.xs),
            // ── 지원 등급 선택 (2026-12-19 팀장 지시) ────────────────
            Text(
              '지원 등급',
              style: textTheme.titleSmall!.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.hairline),
            // 모집 등급이 하나뿐이면 `이하로 낮춰` 안내가 맞지 않아 보여 주지 않습니다
            // (2026-12-19 다현 검수 3).
            if (_options.length > 1)
              Text(
                '내 등급(${widget.profileTier.isEmpty ? '미정' : widget.profileTier}) '
                '이하로 낮춰서 지원할 수 있습니다. 고른 등급으로 지원자 목록과 '
                '계약서에 표시됩니다.',
                key: const Key('worker-apply-grade-hint'),
                style: textTheme.bodySmall,
              ),
            const SizedBox(height: AppSpacing.xs),
            if (_options.isEmpty)
              Text(
                '내 등급($widget.profileTier)으로 지원할 수 있는 모집 등급이 없습니다 · '
                '공고 모집 등급: ${job.recruitGradeLabel}',
                key: const Key('worker-apply-grade-none'),
                style: textTheme.bodySmall!.copyWith(color: AppColors.warning),
              )
            else
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xxs,
                children: [
                  for (final grade in _options)
                    ChoiceChip(
                      key: Key('worker-apply-grade-$grade'),
                      label: Text(grade),
                      selected: _grade == grade,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() {
                        _grade = grade;
                      }),
                    ),
                ],
              ),
            if (showProposal) ...[
              const Divider(height: AppSpacing.lg),
              // ── 제안 등급 구성 (스펙 1.2, v1.10.0) ────────────────────
              // 기본은 접힘 — `모집 등급 그대로 지원합니다` 한 줄 + 토글만 보여 주고,
              // 토글을 눌렀을 때만 스테퍼·메모를 펼칩니다 (2026-12-19 다현 검수 3).
              Text(
                '제안 등급 구성 (선택)',
                style: textTheme.titleSmall!.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                _changed
                    ? '제안 구성 — ${_mixLabel(_proposed)}'
                    : '모집 등급 그대로 지원합니다',
                key: const Key('apply-proposal-summary'),
                style: textTheme.bodySmall!.copyWith(
                  color: _changed ? AppColors.gold : AppColors.textSecondary,
                  fontWeight: _changed ? FontWeight.w700 : null,
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('apply-proposal-toggle'),
                  onPressed: () =>
                      setState(() => _proposalExpanded = !_proposalExpanded),
                  style: TextButton.styleFrom(
                    // 20px 남짓이던 터치 영역을 최소 44px 높이로 넓힙니다
                    // (2026-12-19 재검수 9).
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xxs,
                      vertical: AppSpacing.n10,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(
                    _proposalExpanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _proposalExpanded ? '접기' : '팀 구성 다르게 제안하기',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              if (_proposalExpanded) ...[
                Text(
                  '팀 현실에 맞게 등급·인원을 다르게 제안할 수 있습니다. '
                  '업체가 수락하면 그 구성이 계약 확정 구성이 됩니다. '
                  '등급을 바꿔 제안해도 일당은 공고에 적힌 금액 그대로입니다.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                for (final grade in _grades)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                    child: Row(
                      children: [
                        SizedBox(
                          width: AppSpacing.iconHero,
                          child: Text(grade, style: textTheme.bodySmall),
                        ),
                        IconButton(
                          key: Key('apply-proposal-minus-$grade'),
                          visualDensity: VisualDensity.compact,
                          onPressed: (_proposed[grade] ?? 0) <= 0
                              ? null
                              : () => setState(
                                  () => _proposed[grade] =
                                      (_proposed[grade] ?? 0) - 1,
                                ),
                          icon: const Icon(
                            Icons.remove_circle_outline,
                            size: 20,
                          ),
                        ),
                        Text(
                          '${_proposed[grade] ?? 0}명',
                          key: Key('apply-proposal-count-$grade'),
                          style: textTheme.titleSmall,
                        ),
                        IconButton(
                          key: Key('apply-proposal-plus-$grade'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(
                            () =>
                                _proposed[grade] = (_proposed[grade] ?? 0) + 1,
                          ),
                          icon: const Icon(Icons.add_circle_outline, size: 20),
                        ),
                        const Spacer(),
                        Text(
                          '모집 ${_desired[grade] ?? 0}명',
                          style: textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  key: const Key('worker-apply-proposal-memo'),
                  controller: _memoController,
                  maxLines: 2,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: '제안 메모 (선택)',
                    hintText: '예) 지금 팀에 준공이 둘 있어요',
                  ),
                ),
              ],
            ],
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: AppSpacing.xxl,
              child: ElevatedButton(
                key: const Key('worker-apply-confirm-submit'),
                onPressed: _options.isEmpty ? null : _submit,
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
  late final TextEditingController _phone = TextEditingController(
    text: widget.profile.phone,
  );
  late String _trade = widget.profile.trade.trim().isNotEmpty
      ? widget.profile.trade.trim()
      : widget.job.tradeName;
  late String _tier = defaultApplyGrade(
    widget.job,
    widget.profile.skillTier.trim(),
  );
  String? _phoneError;

  /// 내 등급 이하로 지원할 수 있는 등급
  late final List<String> _gradeOptions = applicableApplyGrades(
    widget.job,
    widget.profile.skillTier.trim(),
  );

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
    Navigator.of(
      context,
    ).pop(WorkerApplyInfo(phone: phone, trade: _trade, techTier: _tier));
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
              Text('지원 등급', style: textTheme.labelMedium),
              const SizedBox(height: AppSpacing.xxs),
              if (_gradeOptions.isEmpty)
                Text(
                  '내 등급(${widget.profile.skillTier})으로 지원할 수 있는 모집 등급이 없습니다 · '
                  '공고 모집 등급: ${widget.job.recruitGradeLabel}',
                  style: textTheme.bodySmall!.copyWith(
                    color: AppColors.warning,
                  ),
                )
              else
                Wrap(
                  spacing: AppSpacing.xs,
                  children: [
                    for (final tier in _gradeOptions)
                      ChoiceChip(
                        label: Text(tier),
                        selected: _tier == tier,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _tier = tier),
                      ),
                  ],
                ),
              if (_gradeOptions.length > 1) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '내 등급 이하로 낮춰서 지원할 수 있습니다.',
                  style: textTheme.labelSmall!.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              ElevatedButton(
                onPressed: _gradeOptions.isEmpty ? null : _submit,
                child: const Text('지원하기'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
