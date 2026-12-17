import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/contacts/application/directory_providers.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/employer/job_register/application/job_registration_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/nickname_bundle.dart';
import 'package:order_king/shared/widgets/ok_chip.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';
import 'package:order_king/core/utils/tel_launcher.dart';

/// 업체 인맥 — 함께 일한 기술자를 **최우선 A · 예비 B · 제외 C**로 나눈 비공개 장부.
///
/// 스펙 2.3·1.8 (확정):
/// - 공종 → 등급 → 분류(A/B/C) 필터, 기본 정렬 A→B→C.
/// - 분류·메모를 바꾸면 활동 이력(`worker_directory_events`)이 쌓입니다.
/// - 제외 C로 등록해도 차단하지 않습니다. 다시 지원하면 지원자 목록에 빨간
///   경고 마커가 붙습니다.
/// - 활성 공고가 없어도 인맥에서 바로 1건 제안할 수 있고, 이때 비공개 공고가
///   자동 생성되어 일반 체결 흐름으로 이어집니다. (이 공종의 공고를 골라
///   그 조건 그대로 보낼 수도 있습니다.)
class EmployerContactsPage extends ConsumerStatefulWidget {
  const EmployerContactsPage({super.key});

  @override
  ConsumerState<EmployerContactsPage> createState() =>
      _EmployerContactsPageState();
}

class _EmployerContactsPageState extends ConsumerState<EmployerContactsPage> {
  DirectoryGrade? _gradeFilter;
  String? _tradeFilter;

  /// 전화 버튼 — 열 수 없는 환경(웹·인앱 브라우저)에서도 번호 안내 다이얼로그가
  /// 반드시 뜹니다. (전에는 예외를 삼켜 버튼이 무반응처럼 보였습니다)
  Future<void> _dial(DirectoryContactMock contact) => TelLauncher.call(
    context,
    contact.phone,
    name: contact.nickname,
  );

  void _openDetail(DirectoryContactMock contact) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ContactDetailSheet(
        workerId: contact.workerId,
        onDial: () => _dial(contact),
        onPropose: () => _openProposal(contact),
      ),
    );
  }

  /// 제외 C는 일 보내기 대상에서 막습니다(스펙 1.8·2.3 대조).
  bool _isExcluded(DirectoryContactMock contact) =>
      contact.grade == DirectoryGrade.normal;

  void _showExcludedNotice() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          '제외로 분류된 인맥에게는 일 보내기를 보낼 수 없습니다. '
          '최우선·예비로 바꾸면 보낼 수 있습니다.',
        ),
      ),
    );
  }

  Future<void> _openProposal(DirectoryContactMock contact) async {
    // 상세 시트에서 등급을 바꿨을 수 있으므로 지금 장부의 최신 등급으로 판단합니다.
    final fresh =
        ref.read(employerDirectoryProvider).byId(contact.workerId) ?? contact;
    if (_isExcluded(fresh)) {
      _showExcludedNotice();
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _DirectProposalSheet(contact: fresh),
    );
  }

  Color _gradeColor(DirectoryGrade grade) => switch (grade) {
    DirectoryGrade.ace => AppColors.success,
    DirectoryGrade.reserve => AppColors.info,
    DirectoryGrade.normal => AppColors.error,
  };

  int _daysAgo(DateTime? day) {
    if (day == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today.difference(day).inDays;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(employerDirectoryProvider);
    final all = state.contacts;

    final trades = <String>[];
    for (final c in all) {
      if (!trades.contains(c.tradeCode)) trades.add(c.tradeCode);
    }

    // 기본 정렬 A→B→C (스펙 1.8), 같은 등급 안에서는 최근 함께 일한 순
    final sorted = [...all]
      ..sort((a, b) {
        final byGrade = a.grade.code.compareTo(b.grade.code);
        if (byGrade != 0) return byGrade;
        final ad = a.lastWorked, bd = b.lastWorked;
        if (ad == null && bd == null) return 0;
        if (ad == null) return 1;
        if (bd == null) return -1;
        return bd.compareTo(ad);
      });

    // 공종 필터만 먼저 적용한 목록 — 분류별 인원 수를 여기서 셉니다 (검수 33)
    final byTrade = sorted
        .where((c) => _tradeFilter == null || c.tradeCode == _tradeFilter)
        .toList();
    final list = byTrade
        .where((c) => _gradeFilter == null || c.grade == _gradeFilter)
        .toList();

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
              Text('${all.length}명 저장', style: textTheme.bodySmall),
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
            '함께 일한 기술자를 최우선 · 예비 · 제외로 저장해 두는 장부입니다.',
            style: textTheme.bodySmall,
          ),
        ),
        // 공종 필터 (스펙 2.3 공종 → 등급 → 분류 트리)
        SizedBox(
          height: AppSpacing.xxl,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            children: [
              _filterChip(
                key: const Key('contact-trade-all'),
                label: '전체 공종',
                selected: _tradeFilter == null,
                color: AppColors.gold,
                onTap: () => setState(() => _tradeFilter = null),
              ),
              for (final trade in trades)
                _filterChip(
                  key: Key('contact-trade-$trade'),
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
        // 분류 칩 — 최우선 · 예비 · 제외 (A/B/C 표시는 없앴습니다, 검수 32)
        // 인원 수는 **지금 걸린 공종 필터 안에서** 세어 전체 = 세 분류 합이 맞습니다 (검수 33)
        SizedBox(
          height: AppSpacing.xxl,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            children: [
              _filterChip(
                key: const Key('contact-filter-all'),
                label: '전체 ${byTrade.length}',
                selected: _gradeFilter == null,
                color: AppColors.gold,
                onTap: () => setState(() => _gradeFilter = null),
              ),
              for (final grade in DirectoryGrade.values)
                _filterChip(
                  key: Key('contact-filter-${grade.code}'),
                  label:
                      '${grade.label} '
                      '${byTrade.where((c) => c.grade == grade).length}',
                  selected: _gradeFilter == grade,
                  color: _gradeColor(grade),
                  onTap: () => setState(
                    () => _gradeFilter = _gradeFilter == grade ? null : grade,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Expanded(
          child: list.isEmpty
              ? OkEmptyState(
                  message: _gradeFilter == null && _tradeFilter == null
                      ? '저장된 인맥이 없습니다.'
                      : '조건에 맞는 인맥이 없습니다.',
                  hint: _gradeFilter == null && _tradeFilter == null
                      ? '인맥은 함께 일한 사람이 쌓입니다.\n함께 일한 사람을 등급·메모와 함께 저장해 두세요.'
                      : '필터를 바꿔 보세요.',
                  icon: Icons.people_outline_rounded,
                  actionLabel: _gradeFilter == null && _tradeFilter == null
                      ? null
                      : '전체 보기',
                  onAction: _gradeFilter == null && _tradeFilter == null
                      ? null
                      : () => setState(() {
                          _gradeFilter = null;
                          _tradeFilter = null;
                        }),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xxl,
                  ),
                  itemCount: list.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final c = list[index];
                    final factored = state.eventsFor(c.workerId);
                    // 인맥 카드에도 달력 가용 표시(일정 있는 날만) — 최근 1개월을
                    // 목업으로 보여 줍니다. (스펙 1.9 월 달력 가용 표시)
                    final availability = _mockMonthAvailability();
                    return _contactCard(
                      context,
                      c,
                      availability: availability,
                      eventCount: factored.length,
                    );
                  },
                ),
        ),
      ],
    );
  }

  /// 이번 달 달력 가용 표시 목업 — 일정 내용 없이 '있는 날/빈 날'만.
  List<ScheduleDayMark> _mockMonthAvailability() {
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    return [
      for (var d = 1; d <= daysInMonth; d++)
        ScheduleDayMark(
          date: DateTime(now.year, now.month, d),
          isAvailable: d % 7 == 0 || d % 7 == 6 || d > now.day + 10,
        ),
    ];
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
    required List<ScheduleDayMark> availability,
    required int eventCount,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final color = _gradeColor(c.grade);
    final days = _daysAgo(c.lastWorked);

    return Material(
      color: AppColors.navySurface,
      borderRadius: AppRadii.borderMd,
      child: InkWell(
        key: Key('contact-card-${c.workerId}'),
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: NicknameBundle(
                                data: c.toBundle(
                                  monthAvailability: availability,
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
                                c.grade.label,
                                style: textTheme.labelSmall!.copyWith(
                                  color: color,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.n3),
                        Text(
                          '공종 ${c.tradeCode} · ${c.techTier} · '
                          '${c.lastWorked == null ? '함께 일한 기록 없음' : '$days일 전 함께 일함'}',
                          style: textTheme.bodySmall,
                        ),
                        if (c.memo.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.hairline),
                          Text(
                            '메모 · ${c.memo}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall!.copyWith(
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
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
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: AppSpacing.xxl - AppSpacing.xs,
                      child: OutlinedButton.icon(
                        key: Key('contact-detail-${c.workerId}'),
                        onPressed: () => _openDetail(c),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xxs,
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.tune_rounded, size: 16),
                        label: Text(
                          '등급·메모${eventCount > 0 ? ' ($eventCount)' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelMedium!.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: SizedBox(
                      height: AppSpacing.xxl - AppSpacing.xs,
                      child: ElevatedButton.icon(
                        key: Key('contact-propose-${c.workerId}'),
                        // 제외 C — 일 보내기 버튼을 끄고 이유를 바로 아래에 적습니다.
                        onPressed: _isExcluded(c) ? null : () => _openProposal(c),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xxs,
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.send_rounded, size: 15),
                        label: const Text(
                          '일 보내기',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_isExcluded(c)) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '제외 인맥입니다 · 일 보내기를 보낼 수 없습니다(최우선·예비로 바꾸면 가능)',
                  key: Key('contact-excluded-note-${c.workerId}'),
                  style: textTheme.labelSmall!.copyWith(color: AppColors.error),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 인맥 한 사람 상세 — 등급 변경 · 메모 · 활동 이력(worker_directory_events).
class _ContactDetailSheet extends ConsumerStatefulWidget {
  const _ContactDetailSheet({
    required this.workerId,
    required this.onDial,
    required this.onPropose,
  });

  final String workerId;
  final VoidCallback onDial;
  final VoidCallback onPropose;

  @override
  ConsumerState<_ContactDetailSheet> createState() => _ContactDetailSheetState();
}

class _ContactDetailSheetState extends ConsumerState<_ContactDetailSheet> {
  late final TextEditingController _memoController;

  @override
  void initState() {
    super.initState();
    final contact = ref.read(employerDirectoryProvider).byId(widget.workerId);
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
    DirectoryGrade.normal => AppColors.error,
  };

  static String _two(int n) => n.toString().padLeft(2, '0');
  String _dateTime(DateTime d) =>
      '${d.month}/${d.day} ${_two(d.hour)}:${_two(d.minute)}';

  void _saveMemo() {
    final saved = ref
        .read(employerDirectoryProvider.notifier)
        .setMemo(widget.workerId, _memoController.text);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(saved ? '메모를 저장했습니다.' : '바뀐 내용이 없습니다.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(employerDirectoryProvider);
    final contact = state.byId(widget.workerId);
    if (contact == null) return const SizedBox.shrink();
    final events = state.eventsFor(widget.workerId);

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
                    contact.grade.label,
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
              '체결 ${contact.contractCount}건 · 취소 ${contact.cancelCount}건 · '
              '재고용 ${contact.rehireCount}건',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),

            // 등급(분류) 변경 — 최우선 A · 예비 B · 제외 C
            Text('분류 (나만 보는 비공개 장부)', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xxs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final grade in DirectoryGrade.values)
                  ChoiceChip(
                    key: Key('grade-option-${grade.code}'),
                    label: Text(grade.label),
                    selected: contact.grade == grade,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) {
                      final changed = ref
                          .read(employerDirectoryProvider.notifier)
                          .setGrade(widget.workerId, grade);
                      if (changed) {
                        setState(() {});
                      }
                    },
                  ),
              ],
            ),
            if (contact.grade == DirectoryGrade.normal) ...[
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.xxs,
                ),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.14),
                  borderRadius: AppRadii.borderSm,
                  border: Border.all(color: AppColors.error),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: AppSpacing.iconSm,
                      color: AppColors.error,
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    Expanded(
                      child: Text(
                        '제외로 등록해도 차단하지 않습니다. 이 기술자가 다시 지원하면 '
                        '지원자 목록에 빨간 경고 마커가 표시됩니다.',
                        style: textTheme.labelSmall!.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),

            // 메모 — 본인만 보는 메모에는 PhoneGuard를 적용하지 않습니다 (스펙 1.8)
            Text('메모 (나만 보기)', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xxs),
            TextField(
              key: const Key('contact-memo-field'),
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
                key: const Key('contact-memo-save'),
                onPressed: _saveMemo,
                child: const Text('메모 저장'),
              ),
            ),
            const Divider(height: AppSpacing.lg),

            // 활동 이력 — worker_directory_events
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
            if (contact.grade == DirectoryGrade.normal) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                '제외로 분류된 인맥에게는 일 보내기를 보낼 수 없습니다. '
                '최우선·예비로 바꾸면 보낼 수 있습니다.',
                key: const Key('contact-detail-excluded-note'),
                style: textTheme.labelSmall!.copyWith(
                  color: AppColors.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: AppSpacing.xxl,
                    child: OutlinedButton.icon(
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
                      key: const Key('contact-detail-propose'),
                      // 제외 C — 등급을 바꾸기 전에는 일 보내기를 막습니다.
                      onPressed: contact.grade == DirectoryGrade.normal
                          ? null
                          : () {
                              Navigator.of(context).pop();
                              widget.onPropose();
                            },
                      icon: const Icon(Icons.send_rounded, size: 16),
                      label: const Text('일 보내기'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 인맥에게 **고른 공고 하나**를 그대로 보내는 시트 (2026-12-18 팀장 직접 검수 35·36).
///
/// · [새 비공개 공고로 보내기]는 없앴습니다 — 공고를 먼저 올리고 여기서 고릅니다.
/// · 이 공종의 열린 공고를 모두 보여 주고, 비공개 공고에는 **비공개** 표시를 답니다.
/// · 고른 공고는 상세(기간·인원·일당·지급 방식)를 그 자리에서 보여 주고 보냅니다.
class _DirectProposalSheet extends ConsumerStatefulWidget {
  const _DirectProposalSheet({required this.contact});

  final DirectoryContactMock contact;

  @override
  ConsumerState<_DirectProposalSheet> createState() =>
      _DirectProposalSheetState();
}

class _DirectProposalSheetState extends ConsumerState<_DirectProposalSheet> {
  String? _selectedJobId;
  String? _error;

  DirectoryContactMock get contact => widget.contact;

  static String _md(DateTime d) => '${d.month}/${d.day}';

  List<JobPostingMock> _jobs() => ref
      .watch(jobBoardJobsProvider)
      .where(
        (j) =>
            j.tradeName == contact.tradeCode &&
            j.status == JobPostStatus.open &&
            !j.isHidden,
      )
      .toList();

  JobPostingMock? _selected(List<JobPostingMock> jobs) {
    for (final job in jobs) {
      if (job.id == _selectedJobId) return job;
    }
    return jobs.isEmpty ? null : jobs.first;
  }

  bool _send(JobPostingMock job) {
    final application = ref
        .read(applicationsProvider.notifier)
        .offerToNetwork(
          job: job,
          workerName: contact.nickname,
          trade: contact.tradeCode,
          techTier: contact.techTier,
          phone: contact.phone,
          gradeCode: contact.grade.code,
          offerOrder: 1,
        );
    if (application == null) {
      setState(() => _error = '이미 제안했거나 남은 자리가 없는 공고입니다.');
      return false;
    }
    ref
        .read(employerDirectoryProvider.notifier)
        .recordProposal(
          contact.workerId,
          jobTitle: '${job.siteName} · ${job.tradeName}',
        );
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '${contact.nickname} 님에게 체결 제안을 보냈습니다 · 먼저 수락하면 확정됩니다',
        ),
      ),
    );
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final jobs = _jobs();
    final selected = _selected(jobs);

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
              '일 보내기 · ${contact.nickname}',
              style: textTheme.titleMedium!.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '공종 ${contact.tradeCode} · ${contact.techTier} · '
              '${contact.grade.label}',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),

            Text('공고 선택', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xxs),
            if (jobs.isEmpty)
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.navyElevated,
                  borderRadius: AppRadii.borderMd,
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '이 공종의 열린 공고가 없습니다.\n'
                      '구인 탭에서 공고를 올린 뒤 다시 보내 주세요.',
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    OutlinedButton(
                      key: const Key('propose-register-job'),
                      onPressed: () {
                        ref.read(jobRegistrationPrefillProvider.notifier).state =
                            JobPrefillData(
                              siteName: '',
                              trade: contact.tradeCode,
                              startDate: DateTime.now().add(
                                const Duration(days: 1),
                              ),
                              endDate: DateTime.now().add(
                                const Duration(days: 1),
                              ),
                            );
                        Navigator.of(context).pop();
                        context.push('/jobs/register');
                      },
                      child: const Text('구인공고 올리러 가기'),
                    ),
                  ],
                ),
              )
            else
              for (final job in jobs)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: _ProposalJobTile(
                    job: job,
                    selected: selected?.id == job.id,
                    onTap: () => setState(() {
                      _selectedJobId = job.id;
                      _error = null;
                    }),
                  ),
                ),
            if (selected != null) ...[
              const SizedBox(height: AppSpacing.xs),
              // 고른 공고 상세 — 보내기 전에 조건을 그대로 확인 (검수 35)
              Container(
                key: const Key('propose-selected-detail'),
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.navySurface,
                  borderRadius: AppRadii.borderMd,
                  border: Border.all(color: AppColors.gold),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            selected.siteName,
                            style: textTheme.titleSmall,
                          ),
                        ),
                        if (selected.isPrivate)
                          OkChip(label: '비공개', color: AppColors.warning),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '${selected.tradeName} · '
                      '${_md(selected.workStartDate)}~${_md(selected.workEndDate)}'
                      ' (${selected.workEndDate.difference(selected.workStartDate).inDays + 1}일)'
                      ' · ${selected.workStartTime}~${selected.workEndTime}',
                      style: textTheme.bodySmall,
                    ),
                    for (final r in selected.effectiveGradeRequirements.where(
                      (r) => r.headcount > 0,
                    ))
                      Text(
                        '${r.skillLevel.label} ${r.headcount}명 · '
                        '일당 ${MoneyFormat.won(r.dailyWageWon)}',
                        style: textTheme.bodySmall,
                      ),
                    Text(
                      '${selected.paymentMethods.isEmpty ? '지급 방식 미정' : selected.paymentMethods.first}'
                      '${selected.recruitAsTeam ? ' · 팀으로 구함' : ''}',
                      style: textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _error!,
                style: textTheme.bodySmall!.copyWith(color: AppColors.error),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: AppSpacing.xxl,
              child: ElevatedButton(
                key: const Key('propose-submit'),
                onPressed: selected == null ? null : () => _send(selected),
                child: Text(
                  selected == null ? '보낼 공고를 골라 주세요' : '이 공고로 일 보내기',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 공고 한 줄 — 고르면 골드 테두리. 비공개 공고에는 [비공개] 표시 (검수 36).
class _ProposalJobTile extends StatelessWidget {
  const _ProposalJobTile({
    required this.job,
    required this.selected,
    required this.onTap,
  });

  final JobPostingMock job;
  final bool selected;
  final VoidCallback onTap;

  static String _md(DateTime d) => '${d.month}/${d.day}';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: selected ? AppColors.goldSoft : AppColors.navySurface,
      borderRadius: AppRadii.borderMd,
      child: InkWell(
        key: Key('propose-job-${job.id}'),
        borderRadius: AppRadii.borderMd,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            borderRadius: AppRadii.borderMd,
            border: Border.all(
              color: selected ? AppColors.gold : AppColors.divider,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                size: AppSpacing.iconMd,
                color: selected ? AppColors.gold : AppColors.textTertiary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            job.siteName,
                            style: textTheme.titleSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (job.isPrivate) ...[
                          const SizedBox(width: AppSpacing.xxs),
                          OkChip(
                            label: '비공개',
                            color: AppColors.warning,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.hairline),
                    Text(
                      '${_md(job.workStartDate)}–${_md(job.workEndDate)} · '
                      '일당 ${MoneyFormat.won(job.dailyWage)} · '
                      '모집 ${job.headcount}명',
                      style: textTheme.labelSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
