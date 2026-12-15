import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/ok_chip.dart';

/// 인력배치 전체화면 — 상단 뒤로가기만, 공정은 이 페이지에서 탭 전환
class SiteDispatchPage extends ConsumerStatefulWidget {
  const SiteDispatchPage({super.key, required this.siteId});

  final String siteId;

  @override
  ConsumerState<SiteDispatchPage> createState() => _SiteDispatchPageState();
}

class _SiteDispatchPageState extends ConsumerState<SiteDispatchPage> {
  String? _selectedProcessId;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final site = ref.watch(
      employerSitesProvider.select((s) => s.siteById(widget.siteId)),
    );

    if (site == null) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: const Text('인력배치'),
        ),
        body: const Center(child: Text('현장을 찾을 수 없습니다.')),
      );
    }

    final processes = site.processes;
    final selectedId = _selectedProcessId ??
        (processes.isNotEmpty ? processes.first.id : null);
    SiteProcessMock? selected;
    for (final p in processes) {
      if (p.id == selectedId) {
        selected = p;
        break;
      }
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xxs,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('인력배치', style: textTheme.titleLarge),
                        Text(site.siteName, style: textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (processes.isEmpty)
              Expanded(
                child: Center(
                  child: Text(
                    '등록된 공정이 없습니다. 현장 카드에서 공정추가를 먼저 해 주세요.',
                    style: textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else ...[
              SizedBox(
                height: AppSpacing.xxl,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  itemCount: processes.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final p = processes[index];
                    final selectedChip = p.id == selected?.id;
                    final color = AppColors.resolveProcessColor(
                      p.name,
                      p.colorOverrideArgb,
                    );
                    return FilterChip(
                      label: Text(p.name),
                      selected: selectedChip,
                      showCheckmark: false,
                      selectedColor: color.withValues(alpha: 0.35),
                      onSelected: (_) =>
                          setState(() => _selectedProcessId = p.id),
                    );
                  },
                ),
              ),
              const Divider(),
              Expanded(
                child: selected == null
                    ? const SizedBox.shrink()
                    : _ProcessDispatchPanel(
                        siteId: site.id,
                        process: selected,
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProcessDispatchPanel extends ConsumerWidget {
  const _ProcessDispatchPanel({
    required this.siteId,
    required this.process,
  });

  final String siteId;
  final SiteProcessMock process;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final notifier = ref.read(employerSitesProvider.notifier);
    final color = AppColors.resolveProcessColor(
      process.name,
      process.colorOverrideArgb,
    );

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(AppSpacing.xs),
            border: Border.all(color: color),
          ),
          child: Text(
            '${process.name} · '
            '${process.startDate.month}/${process.startDate.day}'
            ' ~ ${process.endDate.month}/${process.endDate.day}',
            style: textTheme.titleSmall,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text('필요 인원 (가설)', style: textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        _HeadcountRow(
          label: '기공',
          value: process.seniorHeadcount,
          onChanged: (v) => notifier.updateProcessHeadcount(
            siteId: siteId,
            processId: process.id,
            senior: v,
          ),
        ),
        _HeadcountRow(
          label: '준공',
          value: process.midHeadcount,
          onChanged: (v) => notifier.updateProcessHeadcount(
            siteId: siteId,
            processId: process.id,
            mid: v,
          ),
        ),
        _HeadcountRow(
          label: '초공',
          value: process.juniorHeadcount,
          onChanged: (v) => notifier.updateProcessHeadcount(
            siteId: siteId,
            processId: process.id,
            junior: v,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('배치된 인력', style: textTheme.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        _PlacementList(siteId: siteId, trade: process.name),
      ],
    );
  }
}

/// 이 공정에 배치된 인력 — 채용([ApplicationsNotifier.hire])이 만든 계약 목록.
class _PlacementList extends ConsumerWidget {
  const _PlacementList({required this.siteId, required this.trade});

  final String siteId;
  final String trade;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final placements = ref
        .watch(contractsProvider)
        .where((c) => c.siteId == siteId && c.trade == trade)
        .toList();

    if (placements.isEmpty) {
      return Text(
        '아직 배치된 인력이 없습니다.\n구인 탭에서 지원자를 채용하면 여기에 들어옵니다.',
        style: textTheme.bodySmall,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final contract in placements)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.xs),
              decoration: BoxDecoration(
                color: AppColors.navyElevated,
                borderRadius: BorderRadius.circular(AppSpacing.xs),
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(contract.workerName, style: textTheme.titleSmall),
                        Text(
                          '${contract.trade} · '
                          '${contract.startDate.month}/${contract.startDate.day}'
                          ' ~ ${contract.endDate.month}/${contract.endDate.day}',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const OkChip(label: '채용 확정'),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _HeadcountRow extends StatelessWidget {
  const _HeadcountRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          SizedBox(
            width: AppSpacing.xxl,
            child: Text(label, style: textTheme.titleSmall),
          ),
          IconButton(
            onPressed: value > 0 ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove),
          ),
          Text('$value명', style: textTheme.titleMedium),
          IconButton(
            onPressed: value < 99 ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
