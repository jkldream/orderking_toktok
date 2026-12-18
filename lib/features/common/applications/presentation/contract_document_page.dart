import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';

/// **계약 확정 문서 한 장** — 일당 / 도급(총 품수) / 도급(총 금액) /
/// 현장 방문 견적 확정 (스펙 1.2, v1.10.0).
///
/// - 양식: 현장명 · 기간 · 공종 · 계약 방식 · 등급 구성 · 금액/품수 · 지급 방식 · 메모
/// - 양쪽(업체·기술자)이 확인 버튼을 누른 시각이 아래에 찍히고,
///   둘 다 확인하면 그 순간 **방식·금액·품수·기간이 잠깁니다** (`is_locked`).
/// - 전자서명·파일 첨부 없음 — 별도 사인·도장 계약서는 메모만 남깁니다.
/// - 견적 방문·견적서 교환은 오프라인에서 하고, 앱에는 최종 확정 문서만 남깁니다.
class ContractDocumentPage extends ConsumerStatefulWidget {
  const ContractDocumentPage({super.key, required this.contractId});

  final String contractId;

  static String _md(DateTime d) => '${d.month}/${d.day}';
  static String _stamp(DateTime d) =>
      '${d.year}.${d.month.toString().padLeft(2, '0')}.'
      '${d.day.toString().padLeft(2, '0')} '
      '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}';

  static String mixLabel(Map<String, int> mix) {
    final parts = [
      for (final g in const ['기공', '준공', '초공'])
        if ((mix[g] ?? 0) > 0) '$g ${mix[g]}',
    ];
    if (parts.isNotEmpty) return parts.join(' · ');
    return mix.entries
        .where((e) => e.value > 0)
        .map((e) => '${e.key} ${e.value}')
        .join(' · ');
  }

  @override
  ConsumerState<ContractDocumentPage> createState() =>
      _ContractDocumentPageState();
}

class _ContractDocumentPageState extends ConsumerState<ContractDocumentPage> {
  final _poomController = TextEditingController();
  final _amountController = TextEditingController();
  final _memoController = TextEditingController();
  String? _loadedFor;
  String? _error;

  @override
  void dispose() {
    _poomController.dispose();
    _amountController.dispose();
    _memoController.dispose();
    super.dispose();
  }

  void _fillFrom(ContractMock contract) {
    if (_loadedFor == contract.id) return;
    _loadedFor = contract.id;
    _poomController.text = contract.contractPoom != null
        ? _poomLabel(contract.contractPoom!)
        : '';
    _amountController.text = contract.contractAmount != null
        ? '${contract.contractAmount}'
        : '';
    _memoController.text = contract.contractMemo;
  }

  static String _poomLabel(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  /// 등급 구성 — 계약에 저장된 구성 → 체결 스냅샷 → 한 사람 등급
  Map<String, int> _compositionOf(ContractMock c) {
    if (c.effectiveGradeComposition.isNotEmpty) {
      return c.effectiveGradeComposition;
    }
    final snap = c.snapshot;
    if (snap != null) {
      final mix = <String, int>{
        for (final g in snap.grades)
          if (g.headcount > 0) g.skillLevel.label: g.headcount,
      };
      if (mix.isNotEmpty) return mix;
    }
    if (c.techTier.trim().isNotEmpty) return {c.techTier.trim(): 1};
    return const {};
  }

  String _siteNameOf(ContractMock c) {
    if (c.snapshot != null && c.snapshot!.siteName.isNotEmpty) {
      return c.snapshot!.siteName;
    }
    final sites = ref.read(employerSitesProvider).sites;
    for (final s in sites) {
      if (s.id == c.siteId) return s.siteName;
    }
    return c.trade.isNotEmpty ? c.trade : '현장';
  }

  void _selectMethod(ContractMock c, ContractMethod method) {
    if (c.isDocumentLocked) return;
    ref
        .read(contractsProvider.notifier)
        .updateContractDocument(c.id, method: method);
    setState(() => _error = null);
  }

  /// 입력한 값을 문서에 저장합니다. 잠긴 문서면 false.
  bool _save(ContractMock c, {bool silent = false}) {
    if (c.isDocumentLocked) {
      if (!silent) {
        setState(() => _error = '양쪽 확인으로 잠긴 문서입니다. 고칠 수 없습니다.');
      }
      return false;
    }
    final method = c.effectiveMethod;
    double? poom;
    int? amount;
    if (method.needsPoom) {
      final parsed = double.tryParse(
        _poomController.text.trim().replaceAll(',', ''),
      );
      if (parsed == null || parsed <= 0) {
        setState(() => _error = '도급(총 품수)은 총 품수를 0보다 크게 입력해 주세요.');
        return false;
      }
      poom = parsed;
    }
    if (method.needsAmount) {
      final parsed = int.tryParse(
        _amountController.text.replaceAll(',', '').replaceAll(' ', ''),
      );
      if (parsed == null || parsed <= 0) {
        setState(() => _error = '이 계약 방식은 총 금액이 필요합니다. 금액을 입력해 주세요.');
        return false;
      }
      amount = parsed;
    } else if (method == ContractMethod.lumpPoom) {
      // 도급(총 품수) — 총 품수가 필수, 총 금액은 적은 경우에만 함께 남깁니다.
      final text = _amountController.text.replaceAll(',', '').replaceAll(' ', '');
      if (text.isNotEmpty) {
        final parsed = int.tryParse(text);
        if (parsed == null || parsed <= 0) {
          setState(() => _error = '총 금액은 숫자로 입력해 주세요.');
          return false;
        }
        amount = parsed;
      }
    }
    if (method == ContractMethod.daily) {
      // 일당 계약은 총액을 일당×품수로 계산하므로 따로 저장하지 않습니다.
      amount = null;
    }
    final outcome = ref
        .read(contractsProvider.notifier)
        .updateContractDocument(
          c.id,
          contractPoom: method == ContractMethod.lumpPoom ? poom : null,
          contractAmount: amount,
          memo: _memoController.text.trim(),
        );
    if (outcome != ContractDocumentOutcome.saved) {
      setState(() => _error = '문서를 저장하지 못했습니다.');
      return false;
    }
    setState(() => _error = null);
    return true;
  }

  void _confirm(ContractMock c, {required bool byEmployer}) {
    if (c.isDocumentLocked) return;
    if (!_save(c, silent: true)) return;
    final outcome = ref
        .read(contractsProvider.notifier)
        .confirmContractDocument(c.id, byEmployer: byEmployer);
    final message = switch (outcome) {
      ContractDocumentOutcome.saved =>
        byEmployer ? '업체 확인을 기록했습니다' : '기술자 확인을 기록했습니다',
      ContractDocumentOutcome.locked => '이미 양쪽 확인으로 잠긴 문서입니다',
      ContractDocumentOutcome.unchanged => '이미 확인한 문서입니다',
      ContractDocumentOutcome.notFound => '계약을 찾을 수 없습니다',
    };
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final contract = ref
        .watch(contractsProvider)
        .where((c) => c.id == widget.contractId)
        .firstOrNull;

    if (contract == null) {
      return Scaffold(
        backgroundColor: AppColors.darkNavy,
        appBar: AppBar(
          backgroundColor: AppColors.navySurface,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          leading: IconButton(
            tooltip: '뒤로',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: const Text('계약 확정 문서'),
        ),
        body: const Center(child: Text('계약을 찾을 수 없습니다.')),
      );
    }

    _fillFrom(contract);
    final locked = contract.isDocumentLocked;
    final method = contract.effectiveMethod;
    final mix = _compositionOf(contract);
    final siteName = _siteNameOf(contract);
    final days = contract.endDate.difference(contract.startDate).inDays + 1;
    final payMethod = contract.payMethod.trim().isNotEmpty
        ? contract.payMethod
        : (contract.snapshot?.payMethod ?? '당일');
    final totalPoom = contract.totalPoom;
    final dailyTotal = contract.totalAmount;

    Widget row(String label, Widget child, {Key? key}) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: AppSpacing.iconHero + AppSpacing.xxs,
            child: Text(label, style: textTheme.bodySmall),
          ),
          Expanded(child: KeyedSubtree(key: key, child: child)),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.darkNavy,
      appBar: AppBar(
        backgroundColor: AppColors.navySurface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          key: const Key('contract-doc-back'),
          tooltip: '뒤로',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('계약 확정 문서'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 머리말 — 잠금 배지
            Row(
              children: [
                Expanded(
                  child: Text(
                    '계약 확정 문서 한 장',
                    style: textTheme.titleMedium!.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  key: const Key('contract-doc-status'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.n3,
                  ),
                  decoration: BoxDecoration(
                    color: (locked ? AppColors.success : AppColors.gold)
                        .withValues(alpha: 0.18),
                    borderRadius: AppRadii.borderPill,
                  ),
                  child: Text(
                    locked ? '최종 확정 · 잠금' : '확정 대기',
                    style: textTheme.labelSmall!.copyWith(
                      color: locked ? AppColors.success : AppColors.gold,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '양쪽이 확인 버튼을 누르면 확인 시각이 아래에 찍히고, 확정된 방식·금액·품수는 잠깁니다. '
              '전자서명·파일 첨부는 두지 않으며, 별도 사인·도장 계약서는 메모만 남깁니다.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),

            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.navySurface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  row(
                    '현장명',
                    Text(
                      siteName,
                      key: const Key('contract-doc-site'),
                      style: textTheme.titleSmall!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  row(
                    '기간',
                    Text(
                      '${ContractDocumentPage._md(contract.startDate)}~'
                      '${ContractDocumentPage._md(contract.endDate)} · 총 $days일',
                      key: const Key('contract-doc-period'),
                      style: textTheme.bodyMedium,
                    ),
                  ),
                  row(
                    '공종',
                    Text(
                      contract.trade.isNotEmpty
                          ? contract.trade
                          : (contract.snapshot?.trade ?? '-'),
                      key: const Key('contract-doc-trade'),
                      style: textTheme.bodyMedium,
                    ),
                  ),
                  row(
                    '당사자',
                    Text(
                      '업체 ${contract.employerName.isEmpty ? '-' : contract.employerName}'
                      ' / 기술자 ${contract.workerName}',
                      style: textTheme.bodyMedium,
                    ),
                  ),
                  const Divider(height: AppSpacing.lg),

                  // ── 계약 방식 ─────────────────────────────────────
                  Text(
                    '계약 방식',
                    style: textTheme.titleSmall!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final m in ContractMethod.values)
                        ChoiceChip(
                          key: Key('contract-method-${m.name}'),
                          label: Text(m.label),
                          selected: method == m,
                          visualDensity: VisualDensity.compact,
                          onSelected: locked ? null : (_) => _selectMethod(contract, m),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    '${method.label} — ${method.description}',
                    style: textTheme.labelSmall!.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (method == ContractMethod.estimateFixed) ...[
                    const SizedBox(height: AppSpacing.hairline),
                    Text(
                      '현장 방문 견적은 오프라인에서 정하고, 앱에는 최종 확정 문서 한 장만 남깁니다.',
                      style: textTheme.labelSmall!.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xs),

                  // ── 등급 구성 ─────────────────────────────────────
                  row(
                    '등급 구성',
                    Text(
                      mix.isEmpty
                          ? '-'
                          : ContractDocumentPage.mixLabel(mix),
                      key: const Key('contract-doc-mix'),
                      style: textTheme.bodyMedium!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),

                  // ── 금액 / 품수 ───────────────────────────────────
                  if (method == ContractMethod.daily) ...[
                    row(
                      '일당',
                      Text(
                        MoneyFormat.won(contract.dailyWage),
                        key: const Key('contract-doc-wage'),
                        style: textTheme.bodyMedium,
                      ),
                    ),
                    row(
                      '금액/품수',
                      Text(
                        '${_poomLabel(totalPoom)}품 · 예상 총액 '
                        '${MoneyFormat.won(dailyTotal)} (일당 × 품수)',
                        key: const Key('contract-doc-amount'),
                        style: textTheme.bodyMedium,
                      ),
                    ),
                  ] else ...[
                    if (method.needsPoom) ...[
                      row(
                        '총 품수',
                        TextField(
                          key: const Key('contract-doc-poom-field'),
                          controller: _poomController,
                          readOnly: locked,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            hintText: '예) 12.5',
                            suffixText: '품',
                          ),
                        ),
                      ),
                      row(
                        '총 금액',
                        TextField(
                          key: const Key('contract-doc-amount-field'),
                          controller: _amountController,
                          readOnly: locked,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            hintText: '예) 3200000',
                            suffixText: '원',
                          ),
                        ),
                      ),
                    ] else ...[
                      row(
                        '총 금액',
                        TextField(
                          key: const Key('contract-doc-amount-field'),
                          controller: _amountController,
                          readOnly: locked,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            hintText: '예) 3200000',
                            suffixText: '원',
                          ),
                        ),
                      ),
                    ],
                    if (contract.contractAmount != null && locked)
                      row(
                        '확정 금액',
                        Text(
                          MoneyFormat.won(contract.contractAmount!),
                          key: const Key('contract-doc-amount'),
                          style: textTheme.bodyMedium!.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                  row(
                    '지급 방식',
                    Text(
                      payMethod,
                      key: const Key('contract-doc-pay-method'),
                      style: textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // ── 메모 ─────────────────────────────────────────
                  Text(
                    '계약 내용 메모',
                    style: textTheme.titleSmall!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  TextField(
                    key: const Key('contract-doc-memo-field'),
                    controller: _memoController,
                    readOnly: locked,
                    maxLines: 3,
                    maxLength: 300,
                    decoration: const InputDecoration(
                      hintText:
                          '예) 자재비 별도, 별도 사인 계약서 있음. 특약 사항을 적어 두세요',
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      _error!,
                      key: const Key('contract-doc-error'),
                      style: textTheme.bodySmall!.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                  ],
                  if (!locked) ...[
                    const SizedBox(height: AppSpacing.xs),
                    SizedBox(
                      height: AppSpacing.xxl,
                      child: OutlinedButton(
                        key: const Key('contract-doc-save'),
                        onPressed: () {
                          final ok = _save(contract);
                          if (ok && mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('계약 문서를 저장했습니다.')),
                            );
                          }
                        },
                        child: const Text('내용 저장'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),

            // ── 양쪽 확인 · 확인 시각 ─────────────────────────────
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.navySurface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(
                  color: locked ? AppColors.success : AppColors.divider,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '확인',
                    style: textTheme.titleSmall!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  _confirmRow(
                    context,
                    label: '업체 확인',
                    at: contract.employerConfirmedAt,
                    buttonKey: const Key('contract-doc-employer-confirm'),
                    buttonLabel: '업체 확인',
                    enabled: !locked && contract.employerConfirmedAt == null,
                    onPressed: () => _confirm(contract, byEmployer: true),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _confirmRow(
                    context,
                    label: '기술자 확인',
                    at: contract.workerConfirmedAt,
                    buttonKey: const Key('contract-doc-worker-confirm'),
                    buttonLabel: '기술자 확인',
                    enabled: !locked && contract.workerConfirmedAt == null,
                    onPressed: () => _confirm(contract, byEmployer: false),
                  ),
                  if (locked) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Container(
                      key: const Key('contract-doc-locked'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.14),
                        borderRadius: AppRadii.borderSm,
                        border: Border.all(color: AppColors.success),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.lock_rounded,
                            size: AppSpacing.iconSm,
                            color: AppColors.success,
                          ),
                          const SizedBox(width: AppSpacing.xxs),
                          Expanded(
                            child: Text(
                              '양쪽 확인 완료 · 최종 확정 — 계약 방식·금액·품수·기간이 잠겼습니다',
                              style: textTheme.labelMedium!.copyWith(
                                color: AppColors.success,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '문서대로 끝나지 않았어도 오프라인 구두 조절로 마감하면 앱에서는 종결로 끝나며, '
                    '앱은 이행 여부를 판정하지 않습니다.',
                    style: textTheme.labelSmall!.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: AppSpacing.xxl,
              child: TextButton(
                key: const Key('contract-doc-close'),
                onPressed: () => context.pop(),
                child: const Text('문서 닫기'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _confirmRow(
    BuildContext context, {
    required String label,
    required DateTime? at,
    required Key buttonKey,
    required String buttonLabel,
    required bool enabled,
    required VoidCallback onPressed,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: textTheme.labelMedium),
              const SizedBox(height: AppSpacing.hairline),
              Text(
                at == null
                    ? '아직 확인하지 않았습니다'
                    : '확인 시각 · ${ContractDocumentPage._stamp(at)}',
                key: Key('confirm-time-$buttonKey'),
                style: textTheme.bodySmall!.copyWith(
                  color: at == null ? AppColors.textTertiary : AppColors.success,
                  fontWeight: at == null ? null : FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        SizedBox(
          height: AppSpacing.xxl - AppSpacing.xxs,
          child: ElevatedButton(
            key: buttonKey,
            onPressed: enabled ? onPressed : null,
            child: Text(buttonLabel),
          ),
        ),
      ],
    );
  }
}
