import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_font_sizes.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/worker/contacts/application/worker_directory_provider.dart';
import 'package:order_king/features/worker/team/application/team_models.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';
import 'package:url_launcher/url_launcher.dart';

/// 기술자 인맥 — 내가 팀장으로서 부르거나 함께 일한 **기술자·팀원** 장부.
///
/// 스펙 3.3·1.8(확정):
/// - 내가 부르거나 함께 일한 사람만 저장합니다. **업체는 인맥에 저장하지 않습니다**
///   (업체와의 이력은 계약·스케줄 기록에만 남습니다).
/// - 기록은 영구 유지, 숨기기는 본인이 하며 되돌릴 수 있습니다.
/// - A/B/C 분류·메모·이력(`worker_directory_events`)을 남기고, 카드에서 바로
///   전화를 걸거나 같은 기록의 사람을 팀으로 초대해 연결합니다.
class WorkerContactsPage extends ConsumerStatefulWidget {
  const WorkerContactsPage({super.key});

  @override
  ConsumerState<WorkerContactsPage> createState() => _WorkerContactsPageState();
}

class _WorkerContactsPageState extends ConsumerState<WorkerContactsPage> {
  DirectoryGrade? _gradeFilter;
  String? _tradeFilter;
  bool _showHidden = false;

  int _daysAgo(DateTime? day) {
    if (day == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today.difference(day).inDays;
  }

  Color _gradeColor(DirectoryGrade grade) => switch (grade) {
    DirectoryGrade.ace => AppColors.success,
    DirectoryGrade.reserve => AppColors.info,
    DirectoryGrade.normal => AppColors.textSecondary,
  };

  /// 바로 연락 — 전화 앱을 열고, 열 수 없는 환경(웹·테스트)에서는 번호를 복사해 안내합니다.
  Future<void> _dial(DirectoryContactMock contact) async {
    final digits = contact.phone.replaceAll(RegExp('[^0-9+]'), '');
    if (digits.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: digits);
    var opened = false;
    try {
      opened = await launchUrl(uri);
    } catch (_) {
      opened = false;
    }
    if (opened || !mounted) return;
    await Clipboard.setData(ClipboardData(text: contact.phone));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('전화 앱을 열 수 없어 번호를 복사했습니다 · ${contact.phone}')),
    );
  }

  Future<void> _openDetail(DirectoryContactMock contact) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _WorkerContactDetailSheet(
        workerId: contact.workerId,
        onDial: () => _dial(contact),
      ),
    );
    if (action == null || !mounted) return;
    // 시트가 닫힌 뒤 목록 화면에서 알림을 보여 줍니다.
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          action == 'unhidden'
              ? '${contact.nickname} 님을 숨김 해제했습니다.'
              : '${contact.nickname} 님을 숨겼습니다 · 기록은 그대로 남습니다.',
        ),
      ),
    );
  }

  /// 함께 일한 기술자 등록 — 기록이 있는 후보만 보여 줍니다.
  Future<void> _openAddSheet() async {
    final candidates = workerWorkedCandidates(
      contacts: ref.read(workerDirectoryProvider).contacts,
    );
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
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
                  '함께 일한 기술자 추가',
                  style: textTheme.titleMedium!.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '함께 일한 기록이 있는 기술자만 인맥에 올릴 수 있습니다. '
                  '직접 검색해 아무나 추가하지 않고, 업체는 인맥에 저장하지 않습니다.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (candidates.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      '함께 일한 기술자가 모두 인맥에 있습니다.',
                      style: textTheme.bodySmall,
                    ),
                  )
                else
                  for (final c in candidates)
                    Container(
                      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.navySurface,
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
                                  c.nickname,
                                  style: textTheme.titleSmall!.copyWith(
                                    fontSize: AppFontSizes.body,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.hairline),
                                Text(
                                  '공종 ${c.tradeCode} · ${c.techTier} · '
                                  '함께 일한 기록 ${c.contractCount}건',
                                  style: textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            key: Key('worker-contact-add-${c.workerId}'),
                            onPressed: () {
                              final added = ref
                                  .read(workerDirectoryProvider.notifier)
                                  .addWorkedContact(c);
                              Navigator.of(sheetContext).pop();
                              if (!added || !mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '${c.nickname} 님을 인맥에 등록했습니다.',
                                  ),
                                ),
                              );
                            },
                            child: const Text('인맥에 추가'),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(workerDirectoryProvider);
    final all = state.contacts;
    final visibleAll = state.visibleContacts;
    final hiddenAll = state.hiddenContacts;

    final trades = <String>[];
    for (final c in all) {
      if (!trades.contains(c.tradeCode)) trades.add(c.tradeCode);
    }

    // 기본 정렬 A→B→C (스펙 1.8), 같은 등급 안에서는 최근 함께 일한 순
    final sorted = [...(_showHidden ? hiddenAll : visibleAll)]
      ..sort((a, b) {
        final byGrade = a.grade.code.compareTo(b.grade.code);
        if (byGrade != 0) return byGrade;
        final ad = a.lastWorked, bd = b.lastWorked;
        if (ad == null && bd == null) return 0;
        if (ad == null) return 1;
        if (bd == null) return -1;
        return bd.compareTo(ad);
      });

    final list = sorted.where((c) {
      if (_gradeFilter != null && c.grade != _gradeFilter) return false;
      if (_tradeFilter != null && c.tradeCode != _tradeFilter) return false;
      return true;
    }).toList();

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
                '인맥',
                style: textTheme.headlineSmall!.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text('${visibleAll.length}명 저장', style: textTheme.bodySmall),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Text(
            '내가 부르거나 함께 일한 기술자·팀원만 저장합니다.',
            style: textTheme.bodySmall,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Text(
            '업체는 인맥에 저장하지 않습니다 — 업체와의 이력은 계약·스케줄 기록에만 남습니다.',
            style: textTheme.bodySmall!.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ),
        // 공종 필터
        SizedBox(
          height: AppSpacing.xxl,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            children: [
              _filterChip(
                key: const Key('worker-contact-trade-all'),
                label: '전체 공종',
                selected: _tradeFilter == null,
                color: AppColors.gold,
                onTap: () => setState(() => _tradeFilter = null),
              ),
              for (final trade in trades)
                _filterChip(
                  key: Key('worker-contact-trade-$trade'),
                  label: trade,
                  selected: _tradeFilter == trade,
                  color: AppColors.gold,
                  onTap: () => setState(
                    () => _tradeFilter = _tradeFilter == trade ? null : trade,
                  ),
                ),
            ],
          ),
        ),
        // 분류 필터 — 최우선 A · 예비 B · 제외 C + 숨긴 인맥
        SizedBox(
          height: AppSpacing.xxl,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            children: [
              _filterChip(
                key: const Key('worker-contact-filter-all'),
                label: '전체 ${visibleAll.length}',
                selected: _gradeFilter == null && !_showHidden,
                color: AppColors.gold,
                onTap: () => setState(() {
                  _gradeFilter = null;
                  _showHidden = false;
                }),
              ),
              for (final grade in DirectoryGrade.values)
                _filterChip(
                  key: Key('worker-contact-filter-${grade.code}'),
                  label:
                      '${grade.label} ${grade.code} '
                      '${visibleAll.where((c) => c.grade == grade).length}',
                  selected: _gradeFilter == grade && !_showHidden,
                  color: _gradeColor(grade),
                  onTap: () => setState(() {
                    _showHidden = false;
                    _gradeFilter = _gradeFilter == grade ? null : grade;
                  }),
                ),
              _filterChip(
                key: const Key('worker-contact-filter-hidden'),
                label: '숨긴 ${hiddenAll.length}',
                selected: _showHidden,
                color: AppColors.textSecondary,
                onTap: () => setState(() {
                  _showHidden = !_showHidden;
                  _gradeFilter = null;
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Expanded(
          child: list.isEmpty
              ? OkEmptyState(
                  message: _showHidden
                      ? '숨긴 인맥이 없습니다.'
                      : (_gradeFilter == null && _tradeFilter == null
                            ? '저장된 인맥이 없습니다.'
                            : '조건에 맞는 인맥이 없습니다.'),
                  hint: _showHidden
                      ? '인맥을 숨기면 기록은 그대로 남고 이곳에서 되돌릴 수 있습니다.'
                      : (_gradeFilter == null && _tradeFilter == null
                            ? '함께 일한 사람이 쌓입니다.\n함께 일한 기술자를 등록해 두세요.'
                            : '필터를 바꿔 보세요.'),
                  icon: Icons.people_outline_rounded,
                  actionLabel: _gradeFilter == null && _tradeFilter == null && !_showHidden
                      ? null
                      : '전체 보기',
                  onAction: _gradeFilter == null && _tradeFilter == null && !_showHidden
                      ? null
                      : () => setState(() {
                          _gradeFilter = null;
                          _tradeFilter = null;
                          _showHidden = false;
                        }),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xxl + AppSpacing.xxl,
                  ),
                  itemCount: list.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final c = list[index];
                    return _contactCard(
                      context,
                      c,
                      eventCount: state.eventsFor(c.workerId).length,
                      hidden: state.isHidden(c.workerId),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: SizedBox(
            height: AppSpacing.xxl,
            child: OutlinedButton.icon(
              key: const Key('worker-contact-add'),
              onPressed: _openAddSheet,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.gold,
                side: BorderSide(color: AppColors.gold),
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.borderSm,
                ),
              ),
              icon: const Icon(Icons.person_add_alt_1_rounded, size: AppSpacing.iconMd),
              label: const Text(
                '함께 일한 사람 추가',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _filterChip({
    required Key key,
    required String label,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xxs),
      child: GestureDetector(
        key: key,
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.n14),
          margin: const EdgeInsets.symmetric(vertical: AppSpacing.n6),
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: 0.18)
                : AppColors.chipBackground,
            borderRadius: AppRadii.borderPill,
            border: Border.all(color: selected ? color : Colors.transparent),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium!.copyWith(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? color : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _contactCard(
    BuildContext context,
    DirectoryContactMock c, {
    required int eventCount,
    required bool hidden,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final color = _gradeColor(c.grade);
    final days = _daysAgo(c.lastWorked);

    return Material(
      color: AppColors.navySurface,
      borderRadius: AppRadii.borderMd,
      child: InkWell(
        key: Key('worker-contact-card-${c.workerId}'),
        borderRadius: AppRadii.borderMd,
        onTap: () => _openDetail(c),
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.sm,
            AppSpacing.sm,
            AppSpacing.xs,
            AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: AppRadii.borderMd,
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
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
                                style: textTheme.titleSmall!.copyWith(
                                  fontSize: AppFontSizes.body,
                                ),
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
                            if (hidden) ...[
                              const SizedBox(width: AppSpacing.xxs),
                              Text(
                                '숨김',
                                style: textTheme.labelSmall!.copyWith(
                                  color: AppColors.textTertiary,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: AppSpacing.n3),
                        Text(
                          '공종 ${c.tradeCode} · ${c.techTier} · 함께 ${c.contractCount}건',
                          style: textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.hairline),
                        Text(
                          c.lastWorked == null
                              ? (c.memo.isEmpty ? '함께 일한 기록 없음' : c.memo)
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
                  IconButton(
                    key: Key('worker-contact-call-${c.workerId}'),
                    tooltip: '${c.nickname}에게 전화',
                    onPressed: () => _dial(c),
                    iconSize: 21,
                    color: AppColors.textPrimary,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      backgroundColor: AppColors.navyElevated,
                      shape: const CircleBorder(),
                    ),
                    icon: const Icon(Icons.call_outlined),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                height: AppSpacing.xxl - AppSpacing.xs,
                child: OutlinedButton.icon(
                  key: Key('worker-contact-detail-${c.workerId}'),
                  onPressed: () => _openDetail(c),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xxs,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.tune_rounded, size: AppSpacing.iconSm),
                  label: Text(
                    hidden
                        ? '숨김 해제 · 메모'
                        : '메모·분류${eventCount > 0 ? ' ($eventCount)' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelMedium!.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 인맥 한 사람 상세 — 분류·메모·활동 이력·숨김·팀 초대·전화.
class _WorkerContactDetailSheet extends ConsumerStatefulWidget {
  const _WorkerContactDetailSheet({
    required this.workerId,
    required this.onDial,
  });

  final String workerId;
  final VoidCallback onDial;

  @override
  ConsumerState<_WorkerContactDetailSheet> createState() =>
      _WorkerContactDetailSheetState();
}

class _WorkerContactDetailSheetState
    extends ConsumerState<_WorkerContactDetailSheet> {
  late final TextEditingController _memoController;

  @override
  void initState() {
    super.initState();
    final contact = ref.read(workerDirectoryProvider).byId(widget.workerId);
    _memoController = TextEditingController(text: contact?.memo ?? '');
  }

  @override
  void dispose() {
    _memoController.dispose();
    super.dispose();
  }

  Color _gradeColor(DirectoryGrade grade) => switch (grade) {
    DirectoryGrade.ace => AppColors.success,
    DirectoryGrade.reserve => AppColors.info,
    DirectoryGrade.normal => AppColors.textSecondary,
  };

  static String _two(int n) => n.toString().padLeft(2, '0');
  String _dateTime(DateTime d) =>
      '${d.month}/${d.day} ${_two(d.hour)}:${_two(d.minute)}';

  void _saveMemo() {
    final saved = ref
        .read(workerDirectoryProvider.notifier)
        .setMemo(widget.workerId, _memoController.text);
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(saved ? '메모를 저장했습니다.' : '바뀐 내용이 없습니다.'),
      ),
    );
  }

  void _inviteToTeam(DirectoryContactMock contact) {
    final candidate = TeamInviteCandidate(
      id: contact.workerId,
      name: contact.nickname,
      trade: contact.tradeCode,
      techTier: contact.techTier,
      dailyWage: Mocks.defaultDailyWageManwonByLevel[contact.techTier] != null
          ? Mocks.defaultDailyWageManwonByLevel[contact.techTier]! * 10000
          : 250000,
      phone: contact.phone,
    );
    final info = ref.read(teamInfoProvider);
    final invited = ref
        .read(teamSettlementProvider.notifier)
        .invite(candidate);
    final messenger = ScaffoldMessenger.of(context);
    if (!invited) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('이미 팀에 있거나 초대를 보낸 사람입니다.'),
        ),
      );
      return;
    }
    ref
        .read(workerDirectoryProvider.notifier)
        .recordTeamInvite(
          contact.workerId,
          teamName: info.name,
        );
    messenger.showSnackBar(
      SnackBar(content: Text('${contact.nickname} 님에게 팀 초대를 보냈습니다.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(workerDirectoryProvider);
    final contact = state.byId(widget.workerId);
    if (contact == null) return const SizedBox.shrink();
    final events = state.eventsFor(widget.workerId);
    final hidden = state.isHidden(widget.workerId);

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
            Row(
              children: [
                Expanded(
                  child: Text(
                    contact.nickname,
                    style: textTheme.headlineSmall!.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.hairline,
                  ),
                  decoration: BoxDecoration(
                    color: _gradeColor(contact.grade).withValues(alpha: 0.16),
                    borderRadius: AppRadii.borderPill,
                  ),
                  child: Text(
                    '${contact.grade.label} ${contact.grade.code}',
                    style: textTheme.labelMedium!.copyWith(
                      color: _gradeColor(contact.grade),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '공종 ${contact.tradeCode} · ${contact.techTier} · '
              '함께 ${contact.contractCount}건 · 재고용 ${contact.rehireCount}건',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),

            Text('분류 (나만 보는 장부)', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xxs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final grade in DirectoryGrade.values)
                  ChoiceChip(
                    key: Key('worker-grade-option-${grade.code}'),
                    label: Text('${grade.label} ${grade.code}'),
                    selected: contact.grade == grade,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) {
                      final changed = ref
                          .read(workerDirectoryProvider.notifier)
                          .setGrade(widget.workerId, grade);
                      if (changed) setState(() {});
                    },
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            Text('메모 (나만 보기 · 연락처 가림 없음)', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xxs),
            TextField(
              key: const Key('worker-contact-memo-field'),
              controller: _memoController,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: '예) 손 빠르고 마감 깔끔. 중문 달기 좋아함',
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton(
                key: const Key('worker-contact-memo-save'),
                onPressed: _saveMemo,
                child: const Text('메모 저장'),
              ),
            ),
            const Divider(height: AppSpacing.lg),

            Text('활동 이력', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xxs),
            if (events.isEmpty)
              Text('아직 기록이 없습니다.', style: textTheme.bodySmall)
            else
              for (final event in events)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.n6),
                        child: Container(
                          width: AppSpacing.n5,
                          height: AppSpacing.n5,
                          decoration: BoxDecoration(
                            color: AppColors.gold,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          '${_dateTime(event.at)} · ${event.summary}',
                          style: textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: AppSpacing.xxl,
                    child: OutlinedButton.icon(
                      key: const Key('worker-contact-detail-call'),
                      onPressed: widget.onDial,
                      icon: const Icon(Icons.call_outlined, size: 18),
                      label: const Text('전화'),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: SizedBox(
                    height: AppSpacing.xxl,
                    child: ElevatedButton.icon(
                      key: const Key('worker-contact-team-invite'),
                      onPressed: () => _inviteToTeam(contact),
                      icon: const Icon(Icons.group_add_outlined, size: 18),
                      label: const Text('팀에 초대'),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton.icon(
              key: const Key('worker-contact-hide-toggle'),
              onPressed: () {
                ref
                    .read(workerDirectoryProvider.notifier)
                    .toggleHidden(widget.workerId);
                Navigator.of(context).pop(hidden ? 'unhidden' : 'hidden');
              },
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textTertiary,
              ),
              icon: Icon(
                hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                size: AppSpacing.iconSm,
              ),
              label: Text(hidden ? '숨김 해제' : '인맥에서 숨기기'),
            ),
          ],
        ),
      ),
    );
  }
}
