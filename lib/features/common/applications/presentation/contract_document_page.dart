import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/company/application/company_profile_provider.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/core/constants/app_mode.dart';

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

  /// 계약 문서의 **업체 당사자 이름** — 회사명이어야 합니다.
  /// 옛 목업 계약(site-2 배치)에 현장명이 업체명 자리에 저장돼 있던 것을
  /// 거르고, 스냅샷 → 공고 → 내 회사명 순으로 실제 업체명을 찾습니다.
  /// (2026-12-19 조민2 검수 2 — `당사자 | 업체 분당 정자 오피스`)
  String _employerNameOf(ContractMock c) {
    // 업체 모드에서는 내가 곧 계약의 업체 당사자입니다 — 내 현장에 붙은 계약(완료·입금대기
    // 탭의 기존 목업 포함)에 다른 업체명이 뜨던 문제 (2026-12-19 조민2 참고 2).
    if (ref.read(modeProvider) != AppMode.worker) {
      final myCompany = ref.read(companyProfileProvider).companyName.trim();
      if (myCompany.isNotEmpty) return myCompany;
    }
    final stored = c.employerName.trim();
    final siteName = _siteNameOf(c);
    if (stored.isNotEmpty && stored != siteName) return stored;
    final snapEmployer = c.snapshot?.employerName.trim() ?? '';
    if (snapEmployer.isNotEmpty && snapEmployer != siteName)
      return snapEmployer;
    for (final job in ref.read(jobBoardJobsProvider)) {
      if (job.id == c.jobId) {
        final jobEmployer = job.employerName.trim().isNotEmpty
            ? job.employerName.trim()
            : job.employer.nickname.trim();
        if (jobEmployer.isNotEmpty && jobEmployer != siteName)
          return jobEmployer;
      }
    }
    final companyName = ref.read(companyProfileProvider).companyName.trim();
    if (companyName.isNotEmpty) return companyName;
    return stored.isNotEmpty ? stored : '-';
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
      final text = _amountController.text
          .replaceAll(',', '')
          .replaceAll(' ', '');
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
        byEmployer ? '업체 확인을 기록했습니다' : '워커 확인을 기록했습니다',
      ContractDocumentOutcome.locked => '이미 양쪽 확인으로 잠긴 문서입니다',
      ContractDocumentOutcome.unchanged => '이미 확인한 문서입니다',
      ContractDocumentOutcome.notFound => '계약을 찾을 수 없습니다',
    };
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// 잠긴 계약에서 **추가 계약(2차·3차…)** 조건을 입력받아 새 차수 계약을 만듭니다.
  /// 원 계약은 잠긴 채로 두고, 새 계약 문서로 바로 넘어갑니다.
  Future<void> _openAddRound(ContractMock source, int round) async {
    final created = await showModalBottomSheet<ContractMock>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          _AdditionalContractSheet(source: source, nextRound: round),
    );
    if (created == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${created.contractRound}차 추가 계약을 만들었습니다')),
    );
    if (!mounted) return;
    context.push('/contract/${created.id}');
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final contracts = ref.watch(contractsProvider);
    final contract = contracts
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
    final docLocked = contract.isDocumentLocked;
    // 정산까지 끝난 계약은 계약 문서도 최종 확정으로 봅니다 — `완료` 탭에서 연
    // 계약 문서가 `확정 대기 / 아직 확인하지 않았습니다`로 보여 상태가 엇갈리던
    // 문제 (2026-12-19 조민2 검수 5).
    final settledDone =
        contract.settlementOn(DateTime.now()) == ContractSettlement.done;
    final locked = docLocked || settledDone;
    final method = contract.effectiveMethod;
    final mix = _compositionOf(contract);
    final siteName = _siteNameOf(contract);
    final employerName = _employerNameOf(contract);
    final days = contract.endDate.difference(contract.startDate).inDays + 1;
    final payMethod = contract.payMethod.trim().isNotEmpty
        ? contract.payMethod
        : (contract.snapshot?.payMethod ?? '당일');
    final totalPoom = contract.totalPoom;
    final dailyTotal = contract.totalAmount;
    // 같은 현장·상대방 아래 이어진 계약 한 줄기 (1차 + 추가 계약 2차·3차…)
    final contractsNotifier = ref.read(contractsProvider.notifier);
    final family = contractsNotifier.familyOf(contract.id);
    final nextRound = contractsNotifier.nextRoundFor(contract.id);
    final familySource = contractsNotifier.rootOf(contract.id) ?? contract;

    Widget row(String label, Widget child, {Key? key}) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: AppSpacing.iconHero + AppSpacing.xxs,
            child: Text(label, style: textTheme.bodySmall),
          ),
          Expanded(
            child: KeyedSubtree(key: key, child: child),
          ),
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
                    contract.isAdditionalContract
                        ? '${contract.contractRound}차 계약 확정 문서'
                        : '계약 확정 문서 한 장',
                    style: textTheme.titleMedium!.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (contract.contractRound > 1) ...[
                  Container(
                    key: const Key('contract-doc-round'),
                    margin: const EdgeInsets.only(right: AppSpacing.xxs),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.n3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.info.withValues(alpha: 0.18),
                      borderRadius: AppRadii.borderPill,
                      border: Border.all(
                        color: AppColors.info.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Text(
                      '${contract.contractRound}차 추가 계약',
                      style: textTheme.labelSmall!.copyWith(
                        color: AppColors.info,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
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
                    locked
                        ? (docLocked ? '최종 확정 · 잠금' : '정산 완료 · 최종 확정')
                        : '확정 대기',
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
            // 같은 현장·상대방 아래 이어진 계약 한 줄기 — 1차·2차·3차… 차수 배지로 구분
            if (family.length > 1) ...[
              const SizedBox(height: AppSpacing.xs),
              Container(
                key: const Key('contract-doc-family'),
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: AppColors.navySurface,
                  borderRadius: AppRadii.borderMd,
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '같은 현장 계약 ${family.length}건 — 차수 배지로 구분합니다',
                      style: textTheme.labelSmall!.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Wrap(
                      spacing: AppSpacing.xxs,
                      runSpacing: AppSpacing.xxs,
                      children: [
                        for (final c in family)
                          ChoiceChip(
                            key: Key('contract-doc-family-${c.id}'),
                            label: Text(
                              '${c.contractRound}차'
                              '${c.id == contract.id ? ' · 지금 문서' : ''}'
                              '${c.isDocumentLocked ? ' · 잠금' : (c.settlementOn(DateTime.now()) == ContractSettlement.done ? ' · 정산 완료' : ' · 확정 대기')}',
                            ),
                            selected: c.id == contract.id,
                            visualDensity: VisualDensity.compact,
                            onSelected: c.id == contract.id
                                ? null
                                : (_) => context.push('/contract/${c.id}'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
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
                      '업체 ${employerName.isEmpty ? '-' : employerName}'
                      ' / 워커 ${contract.workerName}',
                      key: const Key('contract-doc-party'),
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
                          onSelected: locked
                              ? null
                              : (_) => _selectMethod(contract, m),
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
                      mix.isEmpty ? '-' : ContractDocumentPage.mixLabel(mix),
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
                      hintText: '예) 자재비 별도, 별도 사인 계약서 있음. 특약 사항을 적어 두세요',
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
                    noneLabel: settledDone
                        ? '정산 완료 — 입금 확인까지 마쳐 문서도 확정되었습니다'
                        : null,
                    buttonKey: const Key('contract-doc-employer-confirm'),
                    buttonLabel: '업체 확인',
                    enabled: !locked && contract.employerConfirmedAt == null,
                    onPressed: () => _confirm(contract, byEmployer: true),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _confirmRow(
                    context,
                    label: '워커 확인',
                    at: contract.workerConfirmedAt,
                    noneLabel: settledDone
                        ? '정산 완료 — 입금 확인까지 마쳐 문서도 확정되었습니다'
                        : null,
                    buttonKey: const Key('contract-doc-worker-confirm'),
                    buttonLabel: '워커 확인',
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
            // 잠긴 계약 — 원 계약의 잠금은 그대로 두고 추가 계약(2차·3차…)을 새로 얹습니다.
            if (locked) ...[
              Container(
                key: const Key('contract-doc-add-round-box'),
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.info.withValues(alpha: 0.08),
                  borderRadius: AppRadii.borderMd,
                  border: Border.all(
                    color: AppColors.info.withValues(alpha: 0.5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '추가 계약 ($nextRound차)',
                      style: textTheme.titleSmall!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '잠긴 원 계약(${familySource.contractRound}차)은 그대로 두고, 같은 현장·상대방 아래 '
                      '$nextRound차 계약을 새로 얹습니다. 추가 계약도 양쪽 확인으로 잠기고 '
                      '달력·정산 흐름에 함께 올라갑니다.',
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    SizedBox(
                      height: AppSpacing.xxl,
                      child: ElevatedButton.icon(
                        key: const Key('contract-doc-add-round'),
                        onPressed: () => _openAddRound(familySource, nextRound),
                        icon: const Icon(
                          Icons.add_circle_outline_rounded,
                          size: AppSpacing.iconMd,
                        ),
                        label: Text(
                          '+ 추가 계약 ($nextRound차)',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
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
    String? noneLabel,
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
                    ? (noneLabel ?? '아직 확인하지 않았습니다')
                    : '확인 시각 · ${ContractDocumentPage._stamp(at)}',
                key: Key('confirm-time-$buttonKey'),
                style: textTheme.bodySmall!.copyWith(
                  color: at == null
                      ? AppColors.textTertiary
                      : AppColors.success,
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

/// 잠긴 계약에서 **추가 계약(2차·3차…)** 조건을 입력하는 시트 (2026-12-19 확정).
///
/// 원 계약(1차)은 잠긴 채로 두고, 같은 현장·상대방 아래 새 차수 계약을 만듭니다.
/// 입력한 조건: 계약 방식 · 기간 · 일당/품수/금액 · 지급 방식 · 메모.
class _AdditionalContractSheet extends ConsumerStatefulWidget {
  const _AdditionalContractSheet({
    required this.source,
    required this.nextRound,
  });

  /// 잠긴 계약을 덮고 있는 한 줄기의 원 계약(최상위 root)
  final ContractMock source;

  /// 새로 만들 차수 (2, 3, 4…)
  final int nextRound;

  @override
  ConsumerState<_AdditionalContractSheet> createState() =>
      _AdditionalContractSheetState();
}

class _AdditionalContractSheetState
    extends ConsumerState<_AdditionalContractSheet> {
  late ContractMethod _method;
  late DateTime _start;
  late DateTime _end;
  late final TextEditingController _wageController;
  final _poomController = TextEditingController();
  final _amountController = TextEditingController();
  final _memoController = TextEditingController();
  late double _dayPoom;
  late String _payMethod;
  String? _error;

  static const _payMethods = ['당일', '익일', '마감 후', '주급', '월말'];
  static const _poomChoices = [0.5, 1.0, 1.5, 2.0];

  static String _md(DateTime d) => '${d.month}/${d.day}';
  static String _poomLabel(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  ContractMock get source => widget.source;

  @override
  void initState() {
    super.initState();
    _method = source.effectiveMethod;
    final today = DateTime.now();
    final base = DateTime(today.year, today.month, today.day);
    final afterEnd = source.endDate.add(const Duration(days: 1));
    _start = afterEnd.isBefore(base) ? base : afterEnd;
    final span = source.endDate
        .difference(
          DateTime(
            source.startDate.year,
            source.startDate.month,
            source.startDate.day,
          ),
        )
        .inDays;
    _end = _start.add(Duration(days: span < 0 ? 0 : span));
    _wageController = TextEditingController(text: '${source.dailyWage}');
    _dayPoom = source.poom > 0 ? source.poom : 1.0;
    _payMethod = source.payMethod.trim().isNotEmpty
        ? source.payMethod.trim()
        : '당일';
    if (!_payMethods.contains(_payMethod)) _payMethod = '당일';
    _memoController.text = source.contractMemo;
    if (source.contractRound >= 1) {
      // 품수·금액 입력값은 비워 둡니다 — 사용자가 새 차수 조건을 적습니다.
    }
  }

  @override
  void dispose() {
    _wageController.dispose();
    _poomController.dispose();
    _amountController.dispose();
    _memoController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final first = isStart ? today : _start;
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _start : _end,
      firstDate: first,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _start = picked;
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = picked.isBefore(_start) ? _start : picked;
      }
    });
  }

  void _submit() {
    final wage = int.tryParse(
      _wageController.text.replaceAll(',', '').replaceAll(' ', ''),
    );
    if (wage == null || wage <= 0) {
      setState(() => _error = '일당을 숫자로 입력해 주세요.');
      return;
    }
    if (_end.isBefore(_start)) {
      setState(() => _error = '종료일은 시작일보다 빠를 수 없습니다.');
      return;
    }
    double? poom;
    int? amount;
    if (_method.needsPoom) {
      final parsed = double.tryParse(
        _poomController.text.trim().replaceAll(',', ''),
      );
      if (parsed == null || parsed <= 0) {
        setState(() => _error = '도급(총 품수)은 총 품수를 0보다 크게 입력해 주세요.');
        return;
      }
      poom = parsed;
    }
    if (_method.needsAmount) {
      final parsed = int.tryParse(
        _amountController.text.replaceAll(',', '').replaceAll(' ', ''),
      );
      if (parsed == null || parsed <= 0) {
        setState(() => _error = '이 계약 방식은 총 금액이 필요합니다. 금액을 입력해 주세요.');
        return;
      }
      amount = parsed;
    } else if (_method == ContractMethod.lumpPoom) {
      final text = _amountController.text
          .replaceAll(',', '')
          .replaceAll(' ', '');
      if (text.isNotEmpty) {
        final parsed = int.tryParse(text);
        if (parsed == null || parsed <= 0) {
          setState(() => _error = '총 금액은 숫자로 입력해 주세요.');
          return;
        }
        amount = parsed;
      }
    }
    if (_method == ContractMethod.daily) amount = null;

    final created = ref
        .read(contractsProvider.notifier)
        .addAdditionalContract(
          source.id,
          method: _method,
          startDate: _start,
          endDate: _end,
          dailyWage: wage,
          poom: _method == ContractMethod.daily ? _dayPoom : 1.0,
          contractPoom: _method == ContractMethod.lumpPoom ? poom : null,
          contractAmount: amount,
          payMethod: _payMethod,
          memo: _memoController.text.trim(),
        );
    if (created == null) {
      setState(() => _error = '추가 계약을 만들지 못했습니다.');
      return;
    }
    Navigator.of(context).pop(created);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final round = widget.nextRound;
    final siteName = source.snapshot?.siteName.trim().isNotEmpty == true
        ? source.snapshot!.siteName
        : (source.trade.isNotEmpty ? source.trade : '현장');
    final worker = source.workerName.trim().isEmpty
        ? (source.teamLeaderName.trim().isEmpty
              ? '팀 계약'
              : '팀 계약 · 팀장 ${source.teamLeaderName}')
        : source.workerName;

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
              '추가 계약 ($round차)',
              key: const Key('add-round-title'),
              style: textTheme.titleMedium!.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '$siteName · $worker · ${source.trade}\n'
              '원 계약(${source.contractRound}차)은 잠긴 채로 두고, 같은 현장·상대방 아래 '
              '$round차 계약을 새로 만듭니다. 새 계약도 양쪽 확인을 거쳐 잠깁니다.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),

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
                    key: Key('add-round-method-${m.name}'),
                    label: Text(m.label),
                    selected: _method == m,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() {
                      _method = m;
                      _error = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),

            Text(
              '기간',
              style: textTheme.titleSmall!.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('add-round-start-date'),
                    onPressed: () => _pickDate(isStart: true),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xxs,
                      ),
                    ),
                    child: Text(
                      '시작 ${_md(_start)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xxs),
                Expanded(
                  child: OutlinedButton(
                    key: const Key('add-round-end-date'),
                    onPressed: () => _pickDate(isStart: false),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xxs,
                      ),
                    ),
                    child: Text(
                      '종료 ${_md(_end)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),

            // 일당 (일당 계약이면 하루 품수도 함께)
            Row(
              children: [
                SizedBox(
                  width: AppSpacing.iconHero,
                  child: Text('일당', style: textTheme.bodySmall),
                ),
                Expanded(
                  child: TextField(
                    key: const Key('add-round-wage-field'),
                    controller: _wageController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: '예) 250000',
                      suffixText: '원',
                    ),
                  ),
                ),
              ],
            ),
            if (_method == ContractMethod.daily) ...[
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  SizedBox(
                    width: AppSpacing.iconHero,
                    child: Text('하루 품수', style: textTheme.bodySmall),
                  ),
                  Expanded(
                    child: Wrap(
                      spacing: AppSpacing.xxs,
                      children: [
                        for (final value in _poomChoices)
                          ChoiceChip(
                            key: Key(
                              'add-round-poom-${value.toStringAsFixed(1)}',
                            ),
                            label: Text('${_poomLabel(value)}품'),
                            selected: _dayPoom == value,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) => setState(() => _dayPoom = value),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
            if (_method.needsPoom) ...[
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  SizedBox(
                    width: AppSpacing.iconHero,
                    child: Text('총 품수', style: textTheme.bodySmall),
                  ),
                  Expanded(
                    child: TextField(
                      key: const Key('add-round-total-poom-field'),
                      controller: _poomController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        hintText: '예) 12.5',
                        suffixText: '품',
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (_method.needsAmount || _method == ContractMethod.lumpPoom) ...[
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  SizedBox(
                    width: AppSpacing.iconHero,
                    child: Text(
                      _method == ContractMethod.lumpPoom ? '총 금액(선택)' : '총 금액',
                      style: textTheme.bodySmall,
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      key: const Key('add-round-amount-field'),
                      controller: _amountController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        hintText: '예) 3200000',
                        suffixText: '원',
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            Text('지급 방식', style: textTheme.bodySmall),
            const SizedBox(height: AppSpacing.xxs),
            Wrap(
              spacing: AppSpacing.xxs,
              children: [
                for (final m in _payMethods)
                  ChoiceChip(
                    key: Key('add-round-pay-$m'),
                    label: Text(m),
                    selected: _payMethod == m,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _payMethod = m),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              key: const Key('add-round-memo-field'),
              controller: _memoController,
              maxLines: 2,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: '메모 (선택)',
                hintText: '예) 추가 작업분 — 2차 계약',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                _error!,
                key: const Key('add-round-error'),
                style: textTheme.bodySmall!.copyWith(color: AppColors.error),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: AppSpacing.xxl,
              child: ElevatedButton(
                key: const Key('add-round-submit'),
                onPressed: _submit,
                child: Text(
                  '$round차 추가 계약 만들기',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
