import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/admin/application/admin_access_provider.dart';
import 'package:order_king/features/admin/application/admin_aggregate.dart';
import 'package:order_king/features/admin/application/admin_visit_log_provider.dart';
import 'package:order_king/features/admin/presentation/widgets/admin_map_section.dart';
import 'package:order_king/features/common/job_board/application/job_board_providers.dart';

/// `/admin` — 잠금을 통과해야 관리자 화면이 열립니다.
///
/// 잠금 상태는 [adminUnlockedProvider] 하나로 관리하고,
/// 앱을 다시 열거나 '잠금'을 누르면 다시 잠깁니다.
class AdminPage extends ConsumerWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unlocked = ref.watch(adminUnlockedProvider);
    return unlocked ? const AdminDashboardPage() : const AdminLockView();
  }
}

/// 관리자 숫자 네 자리 잠금.
class AdminLockView extends ConsumerStatefulWidget {
  const AdminLockView({super.key});

  @override
  ConsumerState<AdminLockView> createState() => _AdminLockViewState();
}

class _AdminLockViewState extends ConsumerState<AdminLockView> {
  String _code = '';
  String? _error;

  void _press(String digit) {
    if (_code.length >= kAdminPasscodeLength) return;
    final next = '$_code$digit';
    setState(() {
      _code = next;
      _error = null;
    });
    if (next.length == kAdminPasscodeLength) _submit(next);
  }

  void _backspace() {
    if (_code.isEmpty) return;
    setState(() {
      _code = _code.substring(0, _code.length - 1);
      _error = null;
    });
  }

  void _submit(String code) {
    final ok = ref.read(adminUnlockedProvider.notifier).submit(code);
    if (!ok) {
      setState(() {
        _code = '';
        _error = '코드가 맞지 않습니다. 다시 눌러 주세요.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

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
        title: const Text('관리자'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            // 넓은 화면(PC)에서도 키패드가 폰 폭으로 보이게
            constraints: const BoxConstraints(maxWidth: 420),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.xl,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 64,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.goldSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.lock_outline_rounded,
                            size: 30,
                            color: AppColors.gold,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          '관리자 화면',
                          style: textTheme.titleLarge!.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text('숫자 네 자리를 눌러 주세요', style: textTheme.bodySmall),
                        const SizedBox(height: AppSpacing.lg),
                        _CodeDots(
                          length: kAdminPasscodeLength,
                          filled: _code.length,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SizedBox(
                          height: 20,
                          child: Text(
                            _error ?? '',
                            style: textTheme.bodySmall!.copyWith(
                              color: AppColors.error,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _Keypad(onDigit: _press, onBackspace: _backspace),
                        const SizedBox(height: AppSpacing.lg),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.navySurface,
                            borderRadius: AppRadii.borderMd,
                            border: Border.all(color: AppColors.divider),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.admin_panel_settings_outlined,
                                size: 22,
                                color: AppColors.gold,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                '운영자만 들어올 수 있습니다',
                                style: textTheme.titleSmall!.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.hairline),
                              Text(
                                '잠금 번호는 운영자에게만 안내됩니다.\n'
                                '번호를 분실했다면 운영자에게 다시 받으세요.',
                                style: textTheme.bodySmall,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _CodeDots extends StatelessWidget {
  const _CodeDots({required this.length, required this.filled});

  final int length;
  final int filled;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < length; i++)
          Container(
            width: 14,
            height: 14,
            margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < filled ? AppColors.gold : Colors.transparent,
              border: Border.all(
                color: i < filled ? AppColors.gold : AppColors.textTertiary,
                width: 1.5,
              ),
            ),
          ),
      ],
    );
  }
}

/// 키패드 한 칸 높이
const double _keypadHeight = 54;

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onDigit, required this.onBackspace});

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    const rows = <List<String>>[
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', '⌫'],
    ];

    return Column(
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Row(
              children: [
                for (final key in row) ...[
                  Expanded(
                    child: key.isEmpty
                        ? const SizedBox(height: _keypadHeight)
                        : _KeypadButton(
                            label: key,
                            onTap: key == '⌫'
                                ? onBackspace
                                : () => onDigit(key),
                          ),
                  ),
                  if (key != row.last) const SizedBox(width: AppSpacing.xs),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _KeypadButton extends StatelessWidget {
  const _KeypadButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isBackspace = label == '⌫';
    return SizedBox(
      height: _keypadHeight,
      child: Material(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        child: InkWell(
          key: isBackspace
              ? const Key('admin-key-backspace')
              : Key('admin-key-$label'),
          onTap: onTap,
          borderRadius: AppRadii.borderMd,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: AppColors.divider),
            ),
            child: isBackspace
                ? Icon(
                    Icons.backspace_outlined,
                    size: 20,
                    color: AppColors.textSecondary,
                  )
                : Text(
                    label,
                    style: Theme.of(context).textTheme.titleMedium!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────
// 관리자 대시보드 — 지역별 집계 · 지도 · 업체 목록 · 열람 기록
// ─────────────────────────────────────────────────────────────────────

class AdminDashboardPage extends ConsumerStatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  ConsumerState<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends ConsumerState<AdminDashboardPage> {
  final GlobalKey _employersSectionKey = GlobalKey();

  /// 0 = 지역 집계, 1 = 신고 목록 (스펙 2.4.2)
  int _tab = 0;

  static final _postDateFormat = DateFormat('M/d');
  static final _visitedAtFormat = DateFormat('M/d HH:mm');

  void _filterByRegion(String code) {
    ref.read(adminRegionFilterProvider.notifier).state = code;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _employersSectionKey.currentContext;
      if (target == null) return;
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _openEmployer(AdminEmployerMock employer) {
    ref
        .read(adminVisitLogProvider.notifier)
        .record(employerId: employer.id, employerName: employer.name);
    context.push('/admin/employer/${employer.id}');
  }

  void _lock() {
    ref.read(adminUnlockedProvider.notifier).lock();
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final rows = ref.watch(adminRegionAggregatesProvider);
    final totals = ref.watch(adminAggregateTotalsProvider);
    final filterCode = ref.watch(adminRegionFilterProvider);
    final employers = ref.watch(adminEmployerListProvider);
    final visits = ref.watch(adminVisitLogProvider);
    final pendingReports = ref
        .watch(jobReportsProvider)
        .where((r) => r.isPending)
        .length;
    final textTheme = Theme.of(context).textTheme;
    final filterRegion = filterCode == null
        ? null
        : Mocks.adminRegionByCode(filterCode);

    // 데모 스위치를 끄면(kUseMockData = false) 화면은 빈 상태로 떨어집니다.
    if (Mocks.adminEmployers.isEmpty && Mocks.adminRegions.isEmpty) {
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
          title: const Text('관리자'),
        ),
        body: Center(child: Text('아직 데이터가 없습니다.', style: textTheme.bodyMedium)),
      );
    }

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
        title: const Text('관리자'),
        actions: [
          TextButton.icon(
            onPressed: _lock,
            icon: Icon(Icons.lock_outline_rounded, size: 18),
            label: const Text('잠금'),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: Column(
        children: [
          _AdminTabBar(
            selected: _tab,
            pendingReports: pendingReports,
            onSelect: (tab) => setState(() => _tab = tab),
          ),
          Expanded(
            child: _tab == 0
                ? ListView(
        key: const Key('admin-scroll'),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.xxl,
        ),
        children: [
          _ReadOnlyNotice(totals: totals),
          const SizedBox(height: AppSpacing.md),

          _SectionHeader(title: '① 지역별 집계', detail: '${rows.length}개 지역'),
          const SizedBox(height: AppSpacing.xs),
          _RegionTable(
            rows: rows,
            totals: totals,
            selectedCode: filterCode,
            onSelect: _filterByRegion,
          ),
          const SizedBox(height: AppSpacing.md),

          _SectionHeader(title: '② 지도', detail: '핀 숫자 = 구인공고 수'),
          const SizedBox(height: AppSpacing.xs),
          AdminMapSection(
            rows: rows,
            onRegionTap: (row) => _showRegionSummary(row),
          ),
          const SizedBox(height: AppSpacing.md),

          _SectionHeader(
            key: _employersSectionKey,
            title: '③ 업체 목록',
            detail: '${employers.length}곳',
          ),
          if (filterRegion != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                _FilterChip(
                  label: filterRegion.name,
                  onClear: () =>
                      ref.read(adminRegionFilterProvider.notifier).state = null,
                ),
                const SizedBox(width: AppSpacing.xs),
                Text('이 지역 업체만 보는 중', style: textTheme.bodySmall),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          if (employers.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                '아직 데이터가 없습니다.',
                style: textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            )
          else
            for (final employer in employers)
              _EmployerTile(
                employer: employer,
                onTap: () => _openEmployer(employer),
              ),
          const SizedBox(height: AppSpacing.md),

          _SectionHeader(title: '열람 기록', detail: '${visits.length}건'),
          const SizedBox(height: AppSpacing.xs),
          if (visits.isEmpty)
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.navySurface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: AppColors.divider),
              ),
              child: Text(
                '아직 열람 기록이 없습니다.\n업체를 열면 여기에 남습니다.',
                style: textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: AppColors.navySurface,
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                children: [
                  for (final (index, visit) in visits.take(10).indexed) ...[
                    if (index > 0) Divider(height: 1, color: AppColors.divider),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.visibility_outlined,
                            size: 16,
                            color: AppColors.textTertiary,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              visit.employerName,
                              style: textTheme.bodyMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            _visitedAtFormat.format(visit.viewedAt),
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      )
              : const AdminReportsTab(),
          ),
        ],
      ),
    );
  }

  void _showRegionSummary(AdminRegionAggregate row) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  row.region.name,
                  style: textTheme.titleLarge!.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '현장 ${row.siteCount}건 · 공고 ${row.jobCount}건 · '
                  '이번 달 ${_poom(row.poom)}품',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Divider(height: 1, color: AppColors.divider),
                if (row.employers.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      '이 지역에 등록된 업체가 없습니다.',
                      style: textTheme.bodySmall,
                    ),
                  )
                else
                  for (final employer in row.employers)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(employer.name, style: textTheme.titleSmall),
                      subtitle: Text(
                        '현장 ${employer.siteCount} · 공고 ${employer.jobCount} · '
                        '최근 공고 ${_postDateFormat.format(employer.recentPostDate)}',
                        style: textTheme.bodySmall,
                      ),
                      trailing: Text(
                        '${_poom(employer.monthPoom)}품',
                        style: textTheme.titleSmall!.copyWith(
                          color: AppColors.gold,
                        ),
                      ),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _openEmployer(employer);
                      },
                    ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 품수 표기 — 9.0은 '9', 14.5는 '14.5'
String _poom(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(1);

class _ReadOnlyNotice extends StatelessWidget {
  const _ReadOnlyNotice({required this.totals});

  final AdminAggregateTotals totals;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.goldSoft,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline_rounded, size: 18, color: AppColors.gold),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '읽기 전용 — 이 화면에서는 아무것도 바뀌지 않습니다',
                  style: textTheme.labelMedium!.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.hairline),
                Text(
                  '업체 ${totals.employerCount}곳 · 현장 ${totals.siteCount}건 · '
                  '공고 ${totals.jobCount}건 · 이번 달 ${_poom(totals.poom)}품',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({super.key, required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xxs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            title,
            style: textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w800),
          ),
          const Spacer(),
          Text(detail, style: textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _RegionTable extends StatelessWidget {
  const _RegionTable({
    required this.rows,
    required this.totals,
    required this.selectedCode,
    required this.onSelect,
  });

  final List<AdminRegionAggregate> rows;
  final AdminAggregateTotals totals;
  final String? selectedCode;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    Widget cell(
      String text, {
      int flex = 3,
      bool bold = false,
      bool right = false,
    }) {
      return Expanded(
        flex: flex,
        child: Text(
          text,
          textAlign: right ? TextAlign.right : TextAlign.left,
          style: textTheme.bodySmall!.copyWith(
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            color: bold ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      );
    }

    Widget row({
      required String region,
      required String sites,
      required String jobs,
      required String poom,
      bool bold = false,
      String? code,
    }) {
      final selected = code != null && code == selectedCode;
      return InkWell(
        key: code == null ? null : Key('admin-region-$code'),
        onTap: code == null ? null : () => onSelect(code),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.sm,
          ),
          color: selected ? AppColors.goldSoft : Colors.transparent,
          child: Row(
            children: [
              cell(region, flex: 4, bold: bold),
              cell(sites, right: true, bold: bold),
              cell(jobs, right: true, bold: bold),
              cell(poom, right: true, bold: bold),
            ],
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
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              children: [
                cell('지역', flex: 4, bold: true),
                cell('현장', right: true, bold: true),
                cell('공고', right: true, bold: true),
                cell('품수', right: true, bold: true),
              ],
            ),
          ),
          for (final rowData in rows) ...[
            Divider(height: 1, color: AppColors.divider),
            row(
              code: rowData.region.code,
              region: rowData.region.name,
              sites: '${rowData.siteCount}',
              jobs: '${rowData.jobCount}',
              poom: _poom(rowData.poom),
            ),
          ],
          Divider(height: 1, color: AppColors.divider),
          Container(
            color: AppColors.navyElevated,
            child: row(
              region: '합계',
              sites: '${totals.siteCount}',
              jobs: '${totals.jobCount}',
              poom: _poom(totals.poom),
              bold: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.onClear});

  final String label;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(left: 12, right: 4),
      decoration: BoxDecoration(
        color: AppColors.goldSoft,
        borderRadius: AppRadii.borderPill,
        border: Border.all(color: AppColors.gold),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium!.copyWith(
              color: AppColors.gold,
              fontWeight: FontWeight.w700,
            ),
          ),
          IconButton(
            tooltip: '지역 필터 해제',
            onPressed: onClear,
            iconSize: 16,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            icon: Icon(Icons.close_rounded, color: AppColors.gold),
          ),
        ],
      ),
    );
  }
}

class _EmployerTile extends StatelessWidget {
  const _EmployerTile({required this.employer, required this.onTap});

  final AdminEmployerMock employer;
  final VoidCallback onTap;

  static final _dateFormat = DateFormat('M/d');

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final region = Mocks.adminRegionByCode(employer.regionCode);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Material(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        child: InkWell(
          key: Key('admin-employer-${employer.id}'),
          onTap: onTap,
          borderRadius: AppRadii.borderMd,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        employer.name,
                        style: textTheme.titleSmall!.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppSpacing.hairline),
                      Text(
                        '${region?.name ?? '-'} · 현장 ${employer.siteCount} · '
                        '공고 ${employer.jobCount}',
                        style: textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppSpacing.hairline),
                      Text(
                        '최근 공고 ${_dateFormat.format(employer.recentPostDate)}',
                        style: textTheme.bodySmall!.copyWith(
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${_poom(employer.monthPoom)}품',
                      style: textTheme.titleSmall!.copyWith(
                        color: AppColors.gold,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.hairline),
                    Text('이번 달', style: textTheme.labelSmall),
                  ],
                ),
                const SizedBox(width: AppSpacing.hairline),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 관리자 화면 탭 — 지역 집계 / 신고 목록 (스펙 2.4.2).
class _AdminTabBar extends StatelessWidget {
  const _AdminTabBar({
    required this.selected,
    required this.pendingReports,
    required this.onSelect,
  });

  final int selected;
  final int pendingReports;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    Widget tab(int index, String label, Key key) {
      final on = selected == index;
      return Expanded(
        child: GestureDetector(
          key: key,
          behavior: HitTestBehavior.opaque,
          onTap: () => onSelect(index),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              color: on ? AppColors.goldSoft : Colors.transparent,
              borderRadius: AppRadii.borderMd,
              border: Border.all(
                color: on ? AppColors.gold : AppColors.divider,
              ),
            ),
            child: Text(
              label,
              style: textTheme.labelMedium!.copyWith(
                fontWeight: on ? FontWeight.w800 : FontWeight.w500,
                color: on ? AppColors.gold : AppColors.textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          tab(0, '지역 집계', const Key('admin-tab-dashboard')),
          const SizedBox(width: AppSpacing.xs),
          tab(
            1,
            pendingReports > 0 ? '신고 목록 $pendingReports' : '신고 목록',
            const Key('admin-tab-reports'),
          ),
        ],
      ),
    );
  }
}

/// 관리자 신고 목록 탭 — 접수된 신고를 확인하고 `[공고 내리기]` / `[문제없음]`
/// 두 버튼으로 처리합니다 (스펙 2.4.2, 확정).
class AdminReportsTab extends ConsumerWidget {
  const AdminReportsTab({super.key});

  static final _dateFormat = DateFormat('M/d HH:mm');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final reports = ref.watch(jobReportsProvider);

    if (reports.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Text(
            '접수된 신고가 없습니다.',
            style: textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView.separated(
      key: const Key('admin-reports-list'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xxl,
      ),
      itemCount: reports.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
      itemBuilder: (context, index) {
        final report = reports[index];
        final statusColor = switch (report.status) {
          JobReportStatus.received => AppColors.gold,
          JobReportStatus.hidden => AppColors.error,
          JobReportStatus.noIssue => AppColors.textSecondary,
        };

        return Container(
          key: Key('admin-report-${report.id}'),
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.navySurface,
            borderRadius: AppRadii.borderMd,
            border: Border.all(
              color: report.isPending
                  ? AppColors.gold.withValues(alpha: 0.4)
                  : AppColors.divider,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      report.jobTitle,
                      style: textTheme.titleSmall!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.n7,
                      vertical: AppSpacing.hairline,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.16),
                      borderRadius: AppRadii.borderPill,
                    ),
                    child: Text(
                      report.status.label,
                      style: textTheme.labelSmall!.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '사유 ${report.reason} · 접수 ${_dateFormat.format(report.reportedAt)}',
                style: textTheme.bodySmall,
              ),
              if (report.detail.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.hairline),
                Text(
                  '상세 ${report.detail}',
                  key: Key('admin-report-detail-${report.id}'),
                  style: textTheme.bodySmall,
                ),
              ],
              if (report.handledAt != null) ...[
                const SizedBox(height: AppSpacing.hairline),
                Text(
                  '처리 ${_dateFormat.format(report.handledAt!)}',
                  style: textTheme.labelSmall!.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
              if (report.isPending) ...[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: AppSpacing.xxl - AppSpacing.xs,
                        child: OutlinedButton(
                          key: Key('report-dismiss-${report.id}'),
                          onPressed: () {
                            final ok = ref
                                .read(jobReportsProvider.notifier)
                                .dismiss(report.id);
                            if (!ok) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${report.jobTitle} · 문제없음으로 처리했습니다',
                                ),
                              ),
                            );
                          },
                          child: const Text('문제없음'),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: SizedBox(
                        height: AppSpacing.xxl - AppSpacing.xs,
                        child: ElevatedButton(
                          key: Key('report-hide-${report.id}'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.error,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () {
                            final ok = ref
                                .read(jobReportsProvider.notifier)
                                .hideJob(report.id);
                            if (!ok) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${report.jobTitle} · 공고를 내렸습니다 (숨김 처리)',
                                ),
                              ),
                            );
                          },
                          child: const Text(
                            '공고 내리기',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
