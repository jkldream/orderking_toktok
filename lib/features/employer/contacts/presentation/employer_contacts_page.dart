import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/contacts/application/directory_providers.dart';
import 'package:order_king/features/common/contacts/presentation/widgets/contact_filter_widgets.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/company/application/company_profile_provider.dart';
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

  /// 팀 / 개인 구분 필터 (스펙 1.8·2.3, v1.9.0) — null이면 전체
  DirectoryKind? _kindFilter;

  /// 여러 명 선택 모드 — 체크박스로 고른 인맥에게 한 번에 일 제안
  /// (2026-12-19 찬우 님 확정).
  bool _selecting = false;
  final Set<String> _selected = {};

  /// 전화 버튼 — 열 수 없는 환경(웹·인앱 브라우저)에서도 번호 안내 다이얼로그가
  /// 반드시 뜹니다. (전에는 예외를 삼켜 버튼이 무반응처럼 보였습니다)
  Future<void> _dial(DirectoryContactMock contact) =>
      TelLauncher.call(context, contact.phone, name: contact.nickname);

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
      builder: (_) => _DirectProposalSheet(contacts: [fresh]),
    );
  }

  void _toggleSelecting() {
    setState(() {
      _selecting = !_selecting;
      _selected.clear();
    });
  }

  void _toggleSelected(DirectoryContactMock contact) {
    if (_isExcluded(contact)) {
      _showExcludedNotice();
      return;
    }
    setState(() {
      if (!_selected.remove(contact.workerId)) {
        _selected.add(contact.workerId);
      }
    });
  }

  /// 고른 여러 인맥에게 한 번에 제안 — 기존 1명 `일 보내기`와 같은 시트를
  /// 여러 명 모드로 열어 공고를 고르거나 새 비공개 공고로 보냅니다.
  Future<void> _openBatchProposal(List<DirectoryContactMock> selected) async {
    final fresh = [
      for (final c in selected)
        ref.read(employerDirectoryProvider).byId(c.workerId) ?? c,
    ].where((c) => !_isExcluded(c)).toList();
    if (fresh.isEmpty) {
      _showExcludedNotice();
      return;
    }
    final sent = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _DirectProposalSheet(contacts: fresh),
    );
    if (!mounted) return;
    if (sent != null && sent > 0) {
      setState(() {
        _selecting = false;
        _selected.clear();
      });
    }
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

    // 기본 정렬 — 1순위 최우선→예비→제외, 2순위 기공→준공→초공,
    // 3순위 최근 함께 일한 순 (2026-12-19 찬우 님 확정).
    final sorted = [...all]..sort(compareDirectoryContacts);

    // 공종 필터만 먼저 적용한 목록 — 분류별 인원 수를 여기서 셉니다 (검수 33)
    final byTrade = sorted
        .where((c) => _tradeFilter == null || c.tradeCode == _tradeFilter)
        .toList();
    // 팀 / 개인 구분 (스펙 1.8·2.3) — 분류별 인원 수는 이 안에서 세어
    // 전체 = 최우선+예비+제외 가 항상 맞습니다.
    final byKind = byTrade
        .where((c) => _kindFilter == null || c.kind == _kindFilter)
        .toList();
    final list = byKind
        .where((c) => _gradeFilter == null || c.grade == _gradeFilter)
        .toList();
    // 선택한 뒤 필터·분류가 바뀌어 화면에서 빠진 사람은 선택에서도 뺍니다.
    _selected.removeWhere(
      (id) => !all.any((c) => c.workerId == id && !_isExcluded(c)),
    );
    final selectedContacts = [
      for (final c in all)
        if (_selected.contains(c.workerId) && !_isExcluded(c)) c,
    ];
    // 상단 저장 인원 — 필터를 걸면 **지금 보이는 인원 / 전체 저장 인원**을 같이 적어
    // 숫자가 그대로라 헷갈리지 않게 합니다 (2026-12-19 구름이 검수 7).
    final hasAnyFilter =
        _tradeFilter != null || _kindFilter != null || _gradeFilter != null;
    final countLabel = hasAnyFilter
        ? '표시 ${list.length}명 / 저장 ${all.length}명'
        : '${all.length}명 저장';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 상단 압축(2026-12-19 확정) — 제목 한 줄 + (공종 ▾ | 전체/개인/팀) 한 줄
        // + 파일 책갈피 탭 한 줄. 인맥 장부 목록이 화면을 넓게 씁니다.
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '인맥',
                style: textTheme.headlineSmall!.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (all.isNotEmpty)
                      Flexible(
                        child: TextButton.icon(
                          key: const Key('contact-multi-select-toggle'),
                          onPressed: _toggleSelecting,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.gold,
                            minimumSize: const Size(0, AppSpacing.xl),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xxs,
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: Icon(
                            _selecting
                                ? Icons.close_rounded
                                : Icons.checklist_rounded,
                            size: AppSpacing.iconSm,
                          ),
                          label: Text(
                            _selecting ? '선택 취소' : '여러 명 선택',
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall!.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(width: AppSpacing.xxs),
                    Flexible(
                      child: Text(
                        countLabel,
                        key: const Key('contact-count-label'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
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
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // 공종 가로 칩 나열 → `전체 공종 ▾` 드롭다운 하나로 접기
              Flexible(
                child: ContactTradeDropdown(
                  buttonKey: const Key('contact-trade-dropdown'),
                  itemKeyPrefix: 'contact-trade',
                  trades: trades,
                  selected: _tradeFilter,
                  onChanged: (trade) => setState(() => _tradeFilter = trade),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              _KindSegment(
                value: _kindFilter,
                onChanged: (kind) => setState(() => _kindFilter = kind),
              ),
            ],
          ),
        ),
        // 파일 책갈피(인덱스) 탭 — 전체 · 최우선 · 예비 · 제외 (건수 포함)
        ContactBookmarkTabs(
          tabs: [
            ContactBookmarkTab(
              key: const Key('contact-filter-all'),
              label: '전체 ${byKind.length}',
              selected: _gradeFilter == null,
              color: AppColors.gold,
              onTap: () => setState(() => _gradeFilter = null),
            ),
            for (final grade in DirectoryGrade.values)
              ContactBookmarkTab(
                key: Key('contact-filter-${grade.code}'),
                label:
                    '${grade.label} '
                    '${byKind.where((c) => c.grade == grade).length}',
                selected: _gradeFilter == grade,
                color: _gradeColor(grade),
                onTap: () => setState(
                  () => _gradeFilter = _gradeFilter == grade ? null : grade,
                ),
              ),
          ],
        ),
        // 선택 모드일 때만 보이지만 자리는 항상 두어(빈 칸일 때 SizedBox.shrink)
        // 목록(ListView)의 스크롤 위치가 선택 모드 진입 때 초기화되지 않게 합니다.
        _selecting
            ? _ContactSelectionBar(
                selectedCount: selectedContacts.length,
                onSend: selectedContacts.isEmpty
                    ? null
                    : () => _openBatchProposal(selectedContacts),
              )
            : const SizedBox.shrink(),
        Expanded(
          child: list.isEmpty
              ? OkEmptyState(
                  message:
                      _gradeFilter == null &&
                          _tradeFilter == null &&
                          _kindFilter == null
                      ? '저장된 인맥이 없습니다.'
                      : '조건에 맞는 인맥이 없습니다.',
                  hint:
                      _gradeFilter == null &&
                          _tradeFilter == null &&
                          _kindFilter == null
                      ? '인맥은 함께 일한 사람이 쌓입니다.\n함께 일한 사람을 등급·메모와 함께 저장해 두세요.'
                      : '필터를 바꿔 보세요.',
                  icon: Icons.people_outline_rounded,
                  actionLabel:
                      _gradeFilter == null &&
                          _tradeFilter == null &&
                          _kindFilter == null
                      ? null
                      : '전체 보기',
                  onAction:
                      _gradeFilter == null &&
                          _tradeFilter == null &&
                          _kindFilter == null
                      ? null
                      : () => setState(() {
                          _gradeFilter = null;
                          _tradeFilter = null;
                          _kindFilter = null;
                        }),
                )
              : Builder(
                  builder: (context) {
                    // 최우선(즐겨찾기) 인맥을 맨 위에 묶어 보여 줍니다 — `전체`일 때만 (2026-12-19 v1).
                    final aceCount = list
                        .where((c) => c.grade == DirectoryGrade.ace)
                        .length;
                    final showAceHeader = _gradeFilter == null && aceCount > 0;
                    final offset = showAceHeader ? 1 : 0;
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.xs,
                        AppSpacing.md,
                        AppSpacing.xxl,
                      ),
                      itemCount: list.length + offset,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.xs),
                      itemBuilder: (context, index) {
                        if (showAceHeader && index == 0) {
                          return ContactAceHeader(
                            key: const Key('contact-ace-header'),
                            count: aceCount,
                          );
                        }
                        final c = list[index - offset];
                        final factored = state.eventsFor(c.workerId);
                        // 인맥 카드에도 달력 가용 표시(일정 있는 날만) — 최근 1개월을
                        // 목업으로 보여 줍니다. (스펙 1.9 월 달력 가용 표시)
                        final availability = _mockMonthAvailability();
                        return _contactCard(
                          context,
                          c,
                          availability: availability,
                          eventCount: factored.length,
                          selecting: _selecting,
                          selected: _selected.contains(c.workerId),
                          onToggleSelect: () => _toggleSelected(c),
                        );
                      },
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

  Widget _contactCard(
    BuildContext context,
    DirectoryContactMock c, {
    required List<ScheduleDayMark> availability,
    required int eventCount,
    bool selecting = false,
    bool selected = false,
    VoidCallback? onToggleSelect,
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
        onTap: selecting ? () => onToggleSelect?.call() : () => _openDetail(c),
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.sm,
            AppSpacing.sm,
            AppSpacing.xs,
            AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: AppRadii.borderMd,
            border: Border.all(
              color: selected ? AppColors.gold : AppColors.divider,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (selecting) ...[
                    SizedBox(
                      width: AppSpacing.xl,
                      height: AppSpacing.xl,
                      child: Checkbox(
                        key: Key('contact-select-${c.workerId}'),
                        value: selected,
                        // 제외 인맥 — 일 보내기 대상이 아니라 선택할 수 없습니다.
                        onChanged: _isExcluded(c)
                            ? null
                            : (_) => onToggleSelect?.call(),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                  ],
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
                            // 팀 / 개인 구분 표시 (스펙 2.3, v1.9.0)
                            Container(
                              key: Key('contact-kind-badge-${c.workerId}'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.n7,
                                vertical: AppSpacing.hairline,
                              ),
                              decoration: BoxDecoration(
                                color: c.isTeam
                                    ? AppColors.goldSoft
                                    : AppColors.chipBackground,
                                borderRadius: AppRadii.borderPill,
                                border: Border.all(
                                  color: c.isTeam
                                      ? AppColors.gold
                                      : Colors.transparent,
                                ),
                              ),
                              child: Text(
                                c.kind.label,
                                style: textTheme.labelSmall!.copyWith(
                                  color: c.isTeam
                                      ? AppColors.gold
                                      : AppColors.textSecondary,
                                  fontWeight: FontWeight.w700,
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
                          c.isTeam
                              ? '공종 ${c.tradeCode} · 팀장 ${c.nickname} · '
                                    '${c.teamMixLabel.isEmpty ? '구성 미정' : c.teamMixLabel}'
                              : '공종 ${c.tradeCode} · ${c.techTier} · '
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
                        onPressed: _isExcluded(c)
                            ? null
                            : () => _openProposal(c),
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
  ConsumerState<_ContactDetailSheet> createState() =>
      _ContactDetailSheetState();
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
      SnackBar(content: Text(saved ? '메모를 저장했습니다.' : '바뀐 내용이 없습니다.')),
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
              contact.isTeam
                  ? '팀 · 공종 ${contact.tradeCode} · 팀장 ${contact.nickname} · '
                        '${contact.teamMixLabel.isEmpty ? '구성 미정' : contact.teamMixLabel}'
                  : '공종 ${contact.tradeCode} · ${contact.techTier} · '
                        '체결 ${contact.contractCount}건 · 취소 ${contact.cancelCount}건 · '
                        '재고용 ${contact.rehireCount}건',
              key: const Key('contact-detail-summary'),
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),

            // 등급(분류) 변경 — 최우선 · 예비 · 제외 (한글 표기만, A/B/C 글자 없음)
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
                        '제외로 등록해도 차단하지 않습니다. 이 워커가 다시 지원하면 '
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

/// 여러 명 선택 줄 — 고른 인맥 수 + `선택한 N명에게 제안` 버튼.
/// (지원자 관리의 여러 명 선택 줄과 같은 패턴 — 2026-12-19 찬우 님 확정)
class _ContactSelectionBar extends StatelessWidget {
  const _ContactSelectionBar({
    required this.selectedCount,
    required this.onSend,
  });

  final int selectedCount;
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      key: const Key('contact-selection-bar'),
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navyElevated,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            selectedCount == 0 ? '제안할 인맥을 고르세요' : '$selectedCount명 선택',
            key: const Key('contact-selection-count'),
            style: textTheme.labelMedium!.copyWith(
              fontWeight: FontWeight.w700,
              color: selectedCount == 0
                  ? AppColors.textSecondary
                  : AppColors.gold,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          ElevatedButton(
            key: const Key('contact-batch-propose'),
            onPressed: onSend,
            child: Text('선택한 $selectedCount명에게 제안'),
          ),
        ],
      ),
    );
  }
}

/// 인맥에서 바로 일 제안 — 한 명(공고 선택 또는 비공개 공고 자동 생성)과
/// 여러 명 선택 일괄 제안이 같은 시트를 씁니다 (스펙 1.2·1.8·2.3, 2026-12-19 확정).
class _DirectProposalSheet extends ConsumerStatefulWidget {
  const _DirectProposalSheet({required this.contacts});

  final List<DirectoryContactMock> contacts;

  /// 한 명일 때는 기존 1명 `일 보내기`, 여러 명이면 일괄 제안 화면.
  bool get isBatch => contacts.length > 1;

  @override
  ConsumerState<_DirectProposalSheet> createState() =>
      _DirectProposalSheetState();
}

class _DirectProposalSheetState extends ConsumerState<_DirectProposalSheet> {
  late final TextEditingController _wageController;
  late DateTime _start;
  late DateTime _end;
  double _poom = 1.0;
  String _payMethod = Mocks.employerDefaultPayMethod;
  String? _error;

  DirectoryContactMock get contact => widget.contacts.first;
  bool get isBatch => widget.isBatch;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _start = today.add(const Duration(days: 1));
    _end = _start;
    // 일괄 제안은 고른 사람들 중 기본 일당이 가장 높은 등급으로 채웁니다.
    var manwon = 0;
    for (final c in widget.contacts) {
      final v = Mocks.defaultDailyWageManwonByLevel[c.techTier] ?? 25;
      if (v > manwon) manwon = v;
    }
    _wageController = TextEditingController(text: '${manwon * 10000}');
  }

  @override
  void dispose() {
    _wageController.dispose();
    super.dispose();
  }

  static SkillLevel _levelForTier(String tier) => switch (tier) {
    '기공' => SkillLevel.senior,
    '준공' => SkillLevel.mid,
    '초공' => SkillLevel.junior,
    _ => SkillLevel.mid,
  };

  static String _md(DateTime d) => '${d.month}/${d.day}';
  static String _poomLabel(double v) =>
      v == v.roundToDouble() ? '${v.toStringAsFixed(0)}품' : '$v품';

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

  bool _sendExisting(JobPostingMock job) {
    final applications = ref.read(applicationsProvider.notifier);
    final directory = ref.read(employerDirectoryProvider.notifier);
    final offered = <DirectoryContactMock>[];
    final skipped = <String>[];
    for (final c in widget.contacts) {
      final application = applications.offerToNetwork(
        job: job,
        workerName: c.nickname,
        trade: c.tradeCode,
        techTier: c.techTier,
        phone: c.phone,
        gradeCode: c.grade.code,
        offerOrder: 1,
      );
      if (application == null) {
        skipped.add(c.nickname);
        continue;
      }
      offered.add(c);
      directory.recordProposal(
        c.workerId,
        jobTitle: '${job.siteName} · ${job.tradeName}',
      );
    }
    if (offered.isEmpty) {
      setState(
        () => _error = isBatch
            ? '제안할 수 있는 인맥이 없습니다 · 자리나 등급을 확인해 주세요.'
            : '이미 제안했거나 남은 자리가 없는 공고입니다.',
      );
      return false;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(offered.length);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          isBatch
              ? '${offered.length}명에게 체결 제안을 보냈습니다 · 먼저 수락한 사람이 확정됩니다'
                    '${skipped.isEmpty ? '' : ' (${skipped.length}명 제외)'}'
              : '${contact.nickname} 님에게 체결 제안을 보냈습니다 · 먼저 수락하면 확정됩니다',
        ),
      ),
    );
    return true;
  }

  void _submitNew() {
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
    if (isBatch) {
      _submitNewBatch(wage);
      return;
    }

    final company = ref.read(companyProfileProvider);
    final level = _levelForTier(contact.techTier);
    final now = DateTime.now();
    final siteName = '${contact.nickname} 님 · ${contact.tradeCode} (비공개)';
    final companyName = company.companyName.trim().isEmpty
        ? Mocks.myProfile.companyName
        : company.companyName.trim();
    // 인맥 다이렉트로 새 현장을 만들면 **월 스케줄에 현장·공종이 자동 등록**됩니다
    // (스펙 0.4·1.8, v1.9.0). 어느 입구로 시작해도 같은 월 스케줄 장부로 모입니다.
    final siteId = ref
        .read(employerSitesProvider.notifier)
        .ensureSiteFromJob(
          siteName: siteName,
          trade: contact.tradeCode,
          startDate: _start,
          endDate: _end,
          senior: level == SkillLevel.senior ? 1 : 0,
          mid: level == SkillLevel.mid ? 1 : 0,
          junior: level == SkillLevel.junior ? 1 : 0,
          seniorWageWon: level == SkillLevel.senior ? wage : 250000,
          midWageWon: level == SkillLevel.mid ? wage : 200000,
          juniorWageWon: level == SkillLevel.junior ? wage : 150000,
        );
    final job = JobPostingMock(
      id: 'job-private-${now.microsecondsSinceEpoch}',
      siteName: siteName,
      siteId: siteId,
      tradeName: contact.tradeCode,
      region: company.region.trim().isEmpty
          ? Mocks.myProfile.region
          : company.region.trim(),
      skillLevel: level,
      headcount: 1,
      dailyWage: wage,
      gradeRequirements: [
        GradeRequirement(skillLevel: level, headcount: 1, dailyWageWon: wage),
      ],
      workStartDate: _start,
      workEndDate: _end,
      workStartTime: '08:00',
      workEndTime: '17:00',
      description:
          '인맥 바로 제안으로 자동 생성된 비공개 공고입니다. '
          '품수 ${_poomLabel(_poom)} · 지급 방식 $_payMethod · ${contact.techTier}',
      equipmentNeeded: const [],
      paymentMethods: [_payMethod],
      employerName: companyName,
      employerPhone: company.phone,
      employer: NicknameBundleData(
        profileId: 'emp-me',
        nickname: companyName,
        role: BundleRole.employer,
        paidCompletedCount: Mocks.myEmployerBundle.paidCompletedCount,
        unpaidCount: Mocks.myEmployerBundle.unpaidCount,
        totalRecruitCount: Mocks.myEmployerBundle.totalRecruitCount,
        statsMonth: Mocks.myEmployerBundle.statsMonth,
      ),
      isPrivate: true,
      // 비공개 공고는 인맥 다이렉트(`NETWORK`) 입구에서만 (스펙 1.1, v1.9.0)
      entryPath: JobEntryPath.network,
      round: 1,
    );

    ref.read(jobBoardJobsProvider.notifier).addJob(job);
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
      setState(() => _error = '제안을 보낼 수 없습니다. 잠시 뒤 다시 시도해 주세요.');
      return;
    }
    ref
        .read(employerDirectoryProvider.notifier)
        .recordProposal(
          contact.workerId,
          jobTitle:
              '비공개 공고 · ${_md(_start)}–${_md(_end)} · '
              '일당 ${MoneyFormat.won(wage)} · ${_poomLabel(_poom)}',
        );

    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(1);
    messenger.showSnackBar(
      SnackBar(
        content: Text('비공개 공고를 만들고 ${contact.nickname} 님에게 체결 제안을 보냈습니다'),
      ),
    );
  }

  /// 여러 명 일괄 제안 — 공종별로 비공개 공고를 하나씩 만들고 고른 사람 전원에게
  /// 체결 제안을 보냅니다 (등급 구성은 고른 사람들의 등급별 인원 그대로).
  void _submitNewBatch(int wage) {
    final company = ref.read(companyProfileProvider);
    final now = DateTime.now();
    final companyName = company.companyName.trim().isEmpty
        ? Mocks.myProfile.companyName
        : company.companyName.trim();
    final region = company.region.trim().isEmpty
        ? Mocks.myProfile.region
        : company.region.trim();
    final groups = <String, List<DirectoryContactMock>>{};
    for (final c in widget.contacts) {
      groups.putIfAbsent(c.tradeCode, () => []).add(c);
    }
    final applications = ref.read(applicationsProvider.notifier);
    final directory = ref.read(employerDirectoryProvider.notifier);
    final sites = ref.read(employerSitesProvider.notifier);
    var sent = 0;
    var skipped = 0;
    var groupIndex = 0;
    for (final entry in groups.entries) {
      groupIndex++;
      final trade = entry.key;
      final group = entry.value;
      final counts = <SkillLevel, int>{};
      for (final c in group) {
        final level = _levelForTier(c.techTier);
        counts[level] = (counts[level] ?? 0) + 1;
      }
      final repLevel = [
        SkillLevel.senior,
        SkillLevel.mid,
        SkillLevel.junior,
      ].firstWhere((l) => (counts[l] ?? 0) > 0, orElse: () => SkillLevel.mid);
      final siteName =
          '${group.first.nickname}'
          '${group.length > 1 ? ' 외 ${group.length - 1}명' : ''} · '
          '$trade (비공개)';
      final siteId = sites.ensureSiteFromJob(
        siteName: siteName,
        trade: trade,
        startDate: _start,
        endDate: _end,
        senior: counts[SkillLevel.senior] ?? 0,
        mid: counts[SkillLevel.mid] ?? 0,
        junior: counts[SkillLevel.junior] ?? 0,
        seniorWageWon: (counts[SkillLevel.senior] ?? 0) > 0 ? wage : 250000,
        midWageWon: (counts[SkillLevel.mid] ?? 0) > 0 ? wage : 200000,
        juniorWageWon: (counts[SkillLevel.junior] ?? 0) > 0 ? wage : 150000,
      );
      final job = JobPostingMock(
        id: 'job-private-${now.microsecondsSinceEpoch}-$groupIndex',
        siteName: siteName,
        siteId: siteId,
        tradeName: trade,
        region: region,
        skillLevel: repLevel,
        headcount: group.length,
        dailyWage: wage,
        gradeRequirements: [
          for (final level in [
            SkillLevel.senior,
            SkillLevel.mid,
            SkillLevel.junior,
          ])
            if ((counts[level] ?? 0) > 0)
              GradeRequirement(
                skillLevel: level,
                headcount: counts[level]!,
                dailyWageWon: wage,
              ),
        ],
        workStartDate: _start,
        workEndDate: _end,
        workStartTime: '08:00',
        workEndTime: '17:00',
        description:
            '인맥 바로 제안(여러 명)으로 자동 생성된 비공개 공고입니다. '
            '품수 ${_poomLabel(_poom)} · 지급 방식 $_payMethod · '
            '${group.map((c) => '${c.nickname}(${c.techTier})').join('·')}',
        equipmentNeeded: const [],
        paymentMethods: [_payMethod],
        employerName: companyName,
        employerPhone: company.phone,
        employer: NicknameBundleData(
          profileId: 'emp-me',
          nickname: companyName,
          role: BundleRole.employer,
          paidCompletedCount: Mocks.myEmployerBundle.paidCompletedCount,
          unpaidCount: Mocks.myEmployerBundle.unpaidCount,
          totalRecruitCount: Mocks.myEmployerBundle.totalRecruitCount,
          statsMonth: Mocks.myEmployerBundle.statsMonth,
        ),
        isPrivate: true,
        entryPath: JobEntryPath.network,
        round: 1,
      );
      ref.read(jobBoardJobsProvider.notifier).addJob(job);
      for (final c in group) {
        final application = applications.offerToNetwork(
          job: job,
          workerName: c.nickname,
          trade: c.tradeCode,
          techTier: c.techTier,
          phone: c.phone,
          gradeCode: c.grade.code,
          offerOrder: 1,
        );
        if (application == null) {
          skipped++;
          continue;
        }
        sent++;
        directory.recordProposal(
          c.workerId,
          jobTitle:
              '비공개 공고 · ${_md(_start)}–${_md(_end)} · '
              '일당 ${MoneyFormat.won(wage)} · ${_poomLabel(_poom)}',
        );
      }
    }
    if (sent == 0) {
      setState(() => _error = '제안을 보낼 수 없습니다. 잠시 뒤 다시 시도해 주세요.');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(sent);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '비공개 공고를 만들고 $sent명에게 체결 제안을 보냈습니다'
          '${skipped == 0 ? '' : ' ($skipped명 제외)'}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final trades = {for (final c in widget.contacts) c.tradeCode};
    final jobs = ref
        .watch(jobBoardJobsProvider)
        .where(
          (j) =>
              trades.contains(j.tradeName) &&
              j.status == JobPostStatus.open &&
              !j.isPrivate &&
              !j.isHidden,
        )
        .toList();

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
              isBatch
                  ? '여러 명에게 일 보내기 · ${widget.contacts.length}명'
                  : '일 보내기 · ${contact.nickname}',
              key: const Key('proposal-sheet-title'),
              style: textTheme.titleMedium!.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            if (isBatch)
              Wrap(
                spacing: AppSpacing.xxs,
                runSpacing: AppSpacing.xxs,
                children: [
                  for (final c in widget.contacts)
                    OkChip(
                      key: Key('proposal-sheet-member-${c.workerId}'),
                      label:
                          '${c.nickname} · ${c.tradeCode} ${c.techTier} · '
                          '${c.grade.label}',
                    ),
                ],
              )
            else
              Text(
                '공종 ${contact.tradeCode} · ${contact.techTier} · '
                '${contact.grade.label}'
                '${contact.isTeam ? ' · 팀 ${contact.teamMixLabel}' : ''}',
                style: textTheme.bodySmall,
              ),
            const SizedBox(height: AppSpacing.sm),

            Text(
              isBatch ? '공고에서 고르기' : '이 공종의 공고에서 고르기',
              style: textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.xxs),
            if (jobs.isEmpty)
              Text(
                isBatch
                    ? '고른 인맥 공종의 열린 공고가 없습니다. 아래에서 새 비공개 공고로 바로 보낼 수 있습니다.'
                    : '이 공종의 열린 공고가 없습니다. 아래에서 새 비공개 공고로 바로 보낼 수 있습니다.',
                style: textTheme.bodySmall,
              )
            else
              for (final job in jobs)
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
                              job.siteName,
                              style: textTheme.titleSmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
                      TextButton(
                        key: Key('propose-existing-${job.id}'),
                        onPressed: () => _sendExisting(job),
                        child: const Text('이 공고로 제안'),
                      ),
                    ],
                  ),
                ),
            const Divider(height: AppSpacing.lg),

            Text('새 비공개 공고로 일 보내기', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '보내면 비공개 공고가 자동으로 만들어지고, 수락하면 일반 체결과 '
              '똑같이 계약·스케줄에 올라갑니다.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                SizedBox(
                  width: AppSpacing.iconHero,
                  child: Text('공종', style: textTheme.bodySmall),
                ),
                Expanded(
                  child: Text(
                    isBatch ? trades.join(' · ') : contact.tradeCode,
                    style: textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                SizedBox(
                  width: AppSpacing.iconHero,
                  child: Text('근무 날짜', style: textTheme.bodySmall),
                ),
                Expanded(
                  child: OutlinedButton(
                    key: const Key('propose-start-date'),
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
                    key: const Key('propose-end-date'),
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
            Row(
              children: [
                SizedBox(
                  width: AppSpacing.iconHero,
                  child: Text('일당', style: textTheme.bodySmall),
                ),
                Expanded(
                  child: TextField(
                    key: const Key('propose-wage'),
                    controller: _wageController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      hintText: '예) 250000',
                      suffixText: '원',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: AppSpacing.iconHero,
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Text('품수', style: textTheme.bodySmall),
                  ),
                ),
                Expanded(
                  child: Wrap(
                    spacing: AppSpacing.xxs,
                    children: [
                      for (final value in [0.5, 1.0, 1.5, 2.0])
                        ChoiceChip(
                          key: Key('propose-poom-${value.toStringAsFixed(1)}'),
                          label: Text(_poomLabel(value)),
                          selected: _poom == value,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() => _poom = value),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '지급 방식 (업체 기본값 ${Mocks.employerDefaultPayMethod}으로 채웠습니다)',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Wrap(
              spacing: AppSpacing.xxs,
              children: [
                for (final method in Mocks.payMethods)
                  ChoiceChip(
                    key: Key('propose-pay-$method'),
                    label: Text(method),
                    selected: _payMethod == method,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _payMethod = method),
                  ),
              ],
            ),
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
                onPressed: _submitNew,
                child: Text(
                  isBatch ? '${widget.contacts.length}명에게 일 보내기' : '일 보내기',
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

/// `전체 / 개인 / 팀` 작은 세그먼트 토글 — 공종 드롭다운과 같은 줄에 컴팩트하게 (2026-12-19 확정).
class _KindSegment extends StatelessWidget {
  const _KindSegment({required this.value, required this.onChanged});

  final DirectoryKind? value;
  final ValueChanged<DirectoryKind?> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    Widget item(
      String label,
      Key key,
      bool selected,
      Color color,
      VoidCallback onTap,
    ) => GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.n7,
          vertical: AppSpacing.n3,
        ),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(AppSpacing.xxl),
          border: Border.all(color: selected ? color : Colors.transparent),
        ),
        child: Text(
          label,
          maxLines: 1,
          style: textTheme.labelSmall!.copyWith(
            color: selected ? color : AppColors.textSecondary,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(AppSpacing.hairline),
      decoration: BoxDecoration(
        color: AppColors.chipBackground,
        borderRadius: BorderRadius.circular(AppSpacing.xxl),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          item(
            '전체',
            const Key('contact-kind-all'),
            value == null,
            AppColors.gold,
            () => onChanged(null),
          ),
          item(
            '개인',
            const Key('contact-kind-personal'),
            value == DirectoryKind.personal,
            AppColors.info,
            () => onChanged(
              value == DirectoryKind.personal ? null : DirectoryKind.personal,
            ),
          ),
          item(
            '팀',
            const Key('contact-kind-team'),
            value == DirectoryKind.team,
            AppColors.gold,
            () => onChanged(
              value == DirectoryKind.team ? null : DirectoryKind.team,
            ),
          ),
        ],
      ),
    );
  }
}
