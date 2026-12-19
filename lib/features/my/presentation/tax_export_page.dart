import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/my/application/tax_export.dart';
import 'package:order_king/features/my/application/tax_export_provider.dart';
import 'package:order_king/shared/providers/mode_provider.dart';

/// 세무 내보내기 — 정산 장부 CSV·표 미리보기 (스펙 2.4.1·3.2·4.5, 확정).
///
/// - 범위는 **정산 장부만** (날짜·현장·품수·금액·입금 확인 상태).
/// - 신분증·통장 사본 등 **안심 서류 이미지는 서버에 저장하지 않으며** 내보내기
///   자료에도 포함되지 않습니다 (스펙 1.10).
/// - 내보내기 전에 동의(4.5)를 받고 기록을 남깁니다.
/// - 자기 신고만으로 개방하고, 사업자 인증은 추후입니다 (스펙 2.4.1).
class TaxExportPage extends ConsumerStatefulWidget {
  const TaxExportPage({super.key});

  @override
  ConsumerState<TaxExportPage> createState() => _TaxExportPageState();
}

class _TaxExportPageState extends ConsumerState<TaxExportPage> {
  bool _showCsv = false;

  static String _two(int n) => n.toString().padLeft(2, '0');
  static String _dateTime(DateTime d) =>
      '${d.year}-${_two(d.month)}-${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';

  Future<void> _copyCsv(List<TaxLedgerRow> rows) async {
    final csv = buildTaxLedgerCsv(rows);
    var copied = true;
    try {
      await Clipboard.setData(ClipboardData(text: csv));
    } catch (_) {
      // 클립보드를 쓸 수 없는 환경(웹 미리보기·테스트)에서는 미리보기로 안내합니다.
      copied = false;
    }
    if (!mounted) return;
    setState(() => _showCsv = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          copied
              ? 'CSV를 복사했습니다 (${rows.length}건)'
              : 'CSV를 만들었습니다 (${rows.length}건) · 아래 미리보기에서 복사하세요',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final workerSide = ref.watch(modeProvider) == AppMode.worker;
    final consent = ref.watch(taxExportConsentProvider);
    final contracts = ref.watch(contractsProvider);
    final sites = ref.watch(employerSitesProvider).sites;
    final rows = buildTaxLedger(
      contracts: contracts,
      sites: sites,
      workerSide: workerSide,
      externalJobs: workerSide ? Mocks.workerExternalJobs : const [],
    );

    return Scaffold(
      backgroundColor: AppColors.darkNavy,
      appBar: AppBar(
        backgroundColor: AppColors.navySurface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: '뒤로',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('세무 내보내기'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.xxl,
        ),
        children: [
          Text(
            workerSide
                ? '내 스케줄의 출역·외부 일감·정산 장부를 세무 자료로 내보냅니다.'
                : '업체가 지급한 노임 정산 장부를 세무 자료로 내보냅니다.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.navySurface,
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '안심 서류 이미지는 서버에 저장하지 않습니다',
                  style: textTheme.titleSmall!.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '내보내는 자료는 오더킹에 기록된 정산 장부(날짜, 현장명, 품수, 금액, '
                  '입금 확인 상태)에 한합니다. 신분증·통장 사본 등 서류 이미지는 '
                  '오더킹 서버에 저장되지 않으며, 내보내기 자료에도 포함되지 않습니다.',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          if (!consent.agreed) ...[
            Text(
              '세무 자료 내보내기 동의',
              style: textTheme.titleMedium!.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.navySurface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(
                  color: AppColors.gold.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '1. 내보내는 자료는 오더킹에 기록된 정산 장부(날짜, 현장명, 품수, '
                    '금액, 입금 확인 상태)에 한합니다. 신분증·통장 사본 등 서류 이미지는 '
                    '오더킹 서버에 저장되지 않으며, 내보내기 자료에도 포함되지 않습니다.',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '2. 내보낸 파일의 보관·전달·사용에 대한 책임은 본인에게 있습니다. '
                    '파일에는 거래 상대방의 이름 등 개인정보가 포함될 수 있으므로, '
                    '세무 신고 등 본래 목적 외로 사용하지 않겠습니다.',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '3. 장부 기록은 당사자가 앱에 입력·확인한 내용을 기준으로 하며, '
                    '실제 지급 사실과 다를 수 있습니다. 신고 전 실제 입출금 내역과 '
                    '대조하시기 바랍니다.',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '위 내용을 확인했으며, 정산 장부 내보내기에 동의합니다.',
                    style: textTheme.bodyMedium!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: AppSpacing.xxl,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: const Text('취소'),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: AppSpacing.xxl,
                    child: ElevatedButton(
                      key: const Key('tax-export-agree'),
                      onPressed: () {
                        ref.read(taxExportConsentProvider.notifier).agree();
                      },
                      child: const Text(
                        '동의하고 내보내기',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  size: AppSpacing.iconMd,
                  color: AppColors.success,
                ),
                const SizedBox(width: AppSpacing.xxs),
                Expanded(
                  child: Text(
                    '세무 내보내기 동의 완료'
                    '${consent.agreedAt == null ? '' : ' · ${_dateTime(consent.agreedAt!)}'}',
                    style: textTheme.bodySmall!.copyWith(
                      color: AppColors.success,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              '정산 장부 미리보기',
              style: textTheme.titleMedium!.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '총 ${rows.length}건 · 총 ${MoneyFormat.poom(ledgerTotalPoom(rows))}품 · '
              '${MoneyFormat.won(ledgerTotalWon(rows))}',
              style: textTheme.bodyMedium!.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.gold,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            if (rows.isEmpty)
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.navySurface,
                  borderRadius: AppRadii.borderMd,
                  border: Border.all(color: AppColors.divider),
                ),
                child: Text(
                  '내보낼 정산 장부가 아직 없습니다.',
                  style: textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              )
            else
              _LedgerTable(rows: rows),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: AppSpacing.xxl,
                    child: ElevatedButton.icon(
                      key: const Key('tax-export-copy-csv'),
                      onPressed: rows.isEmpty ? null : () => _copyCsv(rows),
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text(
                        'CSV 복사',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: SizedBox(
                    height: AppSpacing.xxl,
                    child: OutlinedButton(
                      key: const Key('tax-export-toggle-csv'),
                      onPressed: () => setState(() => _showCsv = !_showCsv),
                      child: Text(_showCsv ? 'CSV 접기' : 'CSV 미리보기'),
                    ),
                  ),
                ),
              ],
            ),
            if (_showCsv) ...[
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.navySurface,
                  borderRadius: AppRadii.borderMd,
                  border: Border.all(color: AppColors.divider),
                ),
                // 2026-12-19 조민2 검수 4 — SelectableText 한 덩어리로 여러 줄을
                // 넣으면 웹에서 줄 끝 글자가 빠지거나 기호가 붙으므로, 한 줄씩
                // 따로 그립니다. (내용은 buildTaxLedgerCsvPreview와 같습니다)
                child: Column(
                  key: const Key('tax-export-csv-preview'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final line in buildTaxLedgerCsvPreview(
                      rows,
                    ).split('\n'))
                      SelectableText(line, style: textTheme.bodySmall),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Text(
              '* 내보낸 파일의 보관·전달 책임은 본인에게 있습니다. 신고 전 실제 '
              '입출금 내역과 대조하시기 바랍니다.',
              style: textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _LedgerTable extends StatelessWidget {
  const _LedgerTable({required this.rows});

  final List<TaxLedgerRow> rows;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    Widget cell(
      String text, {
      int flex = 2,
      bool bold = false,
      bool right = false,
    }) {
      return Expanded(
        flex: flex,
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: right ? TextAlign.right : TextAlign.left,
          style: textTheme.labelSmall!.copyWith(
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            color: bold ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      );
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          Container(
            color: AppColors.navyElevated,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              children: [
                cell('날짜', flex: 2, bold: true),
                cell('현장', flex: 4, bold: true),
                cell('품수', flex: 1, right: true, bold: true),
                cell('금액', flex: 3, right: true, bold: true),
                cell('확인', flex: 3, right: true, bold: true),
              ],
            ),
          ),
          for (final r in rows) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                children: [
                  cell('${r.date.month}/${r.date.day}', flex: 2),
                  cell(r.siteName, flex: 4),
                  cell(MoneyFormat.poom(r.poom), flex: 1, right: true),
                  cell(MoneyFormat.won(r.amountWon), flex: 3, right: true),
                  cell(r.status, flex: 3, right: true),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
