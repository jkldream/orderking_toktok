import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/applications/presentation/widgets/application_confirm_sheet.dart';
import 'package:order_king/features/worker/jobs/application/worker_job_board_provider.dart';
import 'package:order_king/features/worker/jobs/presentation/widgets/job_snapshot_sheet.dart';
import 'package:order_king/core/utils/tel_launcher.dart';

/// 기술자 **구인구직** — `[지원·제안 | 체결확정 | 입금대기 | 완료]` (스펙 3.1).
///
/// 2026-12-19 확정으로 `개인` 탭과 `팀` 탭의 **`구인구직`** 버튼이 각각
/// [JobSeekingScope.personal] · [JobSeekingScope.team] 범위로 이 화면을 가득 펍니다.
/// (`fullPage`면 같은 위젯을 전체 화면으로 — 알림에서 깊이 들어올 때)
///
/// - 각 줄에서 **전화**와 **[입금 확인]**을 바로 씁니다 (개인 범위).
/// - 입금 확인은 내 스케줄 월 달력과 **같은 계약**을 바꿉니다 → 어느 쪽에서
///   눌러도 양쪽이 즉시 같이 바뀝니다.
/// - 공고가 마감·종료돼도 줄은 남고, 「조건 보기」로 지원·체결 당시 스냅샷을 엽니다.
/// - 팀 범위에서는 우리 팀으로 지원·체결한 공고와 팀 계약만 보입니다.
class WorkerJobStatusPanel extends ConsumerStatefulWidget {
  const WorkerJobStatusPanel({
    super.key,
    this.fullPage = false,
    this.highlightJobId = '',
    this.onCall,
    this.scope = JobSeekingScope.personal,
  });

  /// 전체 화면(구인구직 페이지)인가 — true면 '전체 보기' 대신 목록이 화면을 채웁니다.
  final bool fullPage;

  /// 알림에서 들어온 공고 — 그 줄을 금색으로 표시하고 지원·제안 단계를 폅니다.
  final String highlightJobId;

  /// 전화 걸기 — 테스트에서 가로채기용. 비워 두면 `tel:` 링크를 엽니다.
  final ValueChanged<String>? onCall;

  /// 화면 범위 — 개인 구인구직 / 팀 구인구직
  final JobSeekingScope scope;

  @override
  ConsumerState<WorkerJobStatusPanel> createState() =>
      _WorkerJobStatusPanelState();
}

class _WorkerJobStatusPanelState extends ConsumerState<WorkerJobStatusPanel> {
  WorkerJobStage? _stage;

  static String _md(DateTime d) => '${d.month}/${d.day}';

  /// 일감 탭(compact)에서는 탭을 눌렀을 때만 목록을 폅니다 — 공고 목록 자리를 지키려고.
  bool _expanded = false;

  WorkerJobStage _resolvedStage(WorkerJobBoard board) {
    if (widget.highlightJobId.isNotEmpty) return WorkerJobStage.applied;
    if (widget.fullPage) return _stage ?? WorkerJobStage.applied;
    return _stage ?? board.suggestedStage;
  }

  void _selectStage(WorkerJobStage stage) {
    setState(() {
      if (widget.fullPage) {
        _stage = stage;
        return;
      }
      if (_stage == stage) {
        _expanded = !_expanded;
      } else {
        _stage = stage;
        _expanded = true;
      }
    });
  }

  Future<void> _confirmPayment(WorkerJobRow row) async {
    final contractId = row.contractId;
    if (contractId == null) return;
    final left = row.totalDays - row.paidDays;

    // 누르는 즉시 처리하지 않습니다 — 현장·남은 일수·금액을 보여 주고 한 번 더 받습니다.
    // (2026-12-18 구름이 기술자 2차 검수 1: 입금 확인 확인 단계)
    final ok = await showApplicationConfirmSheet(
      context,
      title: '입금 확인',
      message:
          '${row.siteName}\n'
          '${row.employerName} · 일당 ${MoneyFormat.won(row.dailyWage)}\n'
          '정산 ${row.totalDays}일 중 ${row.paidDays}일 확인됨 · 남은 $left일\n'
          '남은 금액 ${MoneyFormat.won(row.pendingAmount)}\n\n'
          '입금받은 것이 맞으면 확인을 눌러 주세요. 내 스케줄에도 바로 반영됩니다.',
      confirmLabel: '입금 확인',
      confirmColor: AppColors.success,
    );
    if (!ok || !mounted) return;

    final done = ref
        .read(contractsProvider.notifier)
        .confirmPaymentAll(contractId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          done
              ? '입금 확인을 남겼습니다 · ${row.siteName} $left일치 · 내 스케줄에도 바로 반영됩니다'
              : '아직 확인할 입금이 없거나, 작업 종료일 전입니다.',
        ),
      ),
    );
  }

  /// 미입금 이의 제기 — 업체 알림 + 3일 유예 (스펙 1.4). 바로 미지불이 아닙니다.
  Future<void> _claimUnpaid(WorkerJobRow row) async {
    final contractId = row.contractId;
    if (contractId == null) return;
    final ok = await showApplicationConfirmSheet(
      context,
      title: '미입금 이의 제기',
      message:
          '${row.siteName}\n'
          '${row.employerName} · 남은 금액 ${MoneyFormat.won(row.pendingAmount)}\n'
          '지급 기한이 ${row.overdueDays > 0 ? '${row.overdueDays}일' : '조금'} 지났습니다.\n\n'
          '누르면 업체에게만 알림이 가고 3일 유예를 줍니다. '
          '유예 안에 해결하면 미지불 표시가 남지 않습니다.',
      confirmLabel: '이의 제기',
      confirmColor: AppColors.warning,
    );
    if (!ok || !mounted) return;
    final outcome = ref
        .read(contractsProvider.notifier)
        .claimUnpaid(contractId);
    if (!mounted) return;
    _snack(switch (outcome) {
      UnpaidClaimOutcome.claimed => '이의를 접수했습니다 · 업체 알림 · 3일 유예가 시작됩니다',
      UnpaidClaimOutcome.notDue => '아직 지급 기한이 지나지 않았습니다.',
      UnpaidClaimOutcome.alreadyClaimed => '이미 이의를 제기한 건입니다.',
      UnpaidClaimOutcome.resolvedClaim => '이미 입금 확인이 끝난 건입니다.',
      _ => '이의를 남길 수 없습니다.',
    });
  }

  /// 유예 중 이의 철회
  Future<void> _withdrawClaim(WorkerJobRow row) async {
    final contractId = row.contractId;
    if (contractId == null) return;
    final outcome = ref
        .read(contractsProvider.notifier)
        .withdrawUnpaidClaim(contractId);
    if (!mounted) return;
    _snack(switch (outcome) {
      UnpaidClaimOutcome.withdrawn => '이의를 철회했습니다 · 미지불 표시가 남지 않습니다',
      UnpaidClaimOutcome.graceOver => '3일 유예가 지나 철회할 수 없습니다.',
      UnpaidClaimOutcome.noClaim => '철회할 이의가 없습니다.',
      _ => '이의를 철회할 수 없습니다.',
    });
  }

  Future<void> _dial(WorkerJobRow row) async {
    if (widget.onCall != null) {
      widget.onCall!(row.employerPhone);
      return;
    }
    await TelLauncher.call(context, row.employerPhone, name: row.employerName);
  }

  Future<void> _accept(WorkerJobRow row) async {
    final applicationId = row.applicationId;
    if (applicationId == null) return;
    final outcome = ref
        .read(applicationsProvider.notifier)
        .acceptOffer(applicationId);
    if (!mounted) return;

    switch (outcome) {
      case OfferAcceptOutcome.confirmed:
        await _dialog(
          title: '체결되었습니다',
          message:
              '${row.siteName}\n'
              '${_md(row.startDate)} 시작 · 일당 ${MoneyFormat.won(row.dailyWage)}\n'
              '내 스케줄에 올렸습니다.',
          accent: AppColors.success,
          icon: Icons.task_alt_rounded,
        );
      case OfferAcceptOutcome.alreadyFilled:
        await _dialog(
          title: '이미 체결된 건입니다',
          message:
              '${row.siteName}\n'
              '다른 지원자가 먼저 자리를 가져갔습니다.\n다른 일감을 확인해 보세요.',
          accent: AppColors.warning,
          icon: Icons.block_rounded,
        );
      case OfferAcceptOutcome.notOfferable:
        _snack('이미 정리된 제안입니다.');
      case OfferAcceptOutcome.gradeNotRecruited:
        await _dialog(
          title: '등급이 맞지 않습니다',
          message:
              '${row.siteName}\n'
              '이 공고는 ${row.techTier} 등급을 모집하지 않습니다.\n'
              '업체에 문의해 주세요.',
          accent: AppColors.warning,
          icon: Icons.info_outline_rounded,
        );
      case OfferAcceptOutcome.jobMissing:
        _snack('공고를 찾을 수 없습니다.');
    }
  }

  Future<void> _decline(WorkerJobRow row) async {
    final applicationId = row.applicationId;
    if (applicationId == null) return;
    final ok = await showApplicationConfirmSheet(
      context,
      title: '체결 제안 거절',
      message: '${row.siteName} 체결 제안을 거절할까요?\n업체는 다음 사람에게 제안합니다.',
      confirmLabel: '거절',
      confirmColor: AppColors.error,
    );
    if (!ok || !mounted) return;
    final outcome = ref
        .read(applicationsProvider.notifier)
        .declineOffer(applicationId);
    _snack(
      outcome == OfferDeclineOutcome.declined ? '제안을 거절했습니다.' : '이미 정리된 제안입니다.',
    );
  }

  Future<void> _cancel(WorkerJobRow row) async {
    final applicationId = row.applicationId;
    if (applicationId == null) return;
    final ok = await showApplicationConfirmSheet(
      context,
      title: '지원 취소',
      message: '"${row.siteName}" 지원을 취소할까요?\n업체 지원자 목록에서도 빠집니다.',
      confirmLabel: '지원 취소',
      confirmColor: AppColors.error,
    );
    if (!ok || !mounted) return;
    final canceled = ref
        .read(applicationsProvider.notifier)
        .cancel(applicationId);
    _snack(canceled ? '지원을 취소했습니다.' : '이미 확정된 지원은 취소할 수 없습니다.');
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _dialog({
    required String title,
    required String message,
    required Color accent,
    required IconData icon,
  }) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final textTheme = Theme.of(dialogContext).textTheme;
        return AlertDialog(
          backgroundColor: AppColors.navySurface,
          shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
          icon: Icon(icon, color: accent, size: AppSpacing.xl),
          title: Text(
            title,
            textAlign: TextAlign.center,
            style: textTheme.titleMedium!.copyWith(
              color: accent,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Text(
            message,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('확인'),
            ),
          ],
        );
      },
    );
  }

  void _openSnapshot(WorkerJobRow row) {
    final snapshot = row.snapshot;
    if (snapshot == null) {
      _snack('이 건은 남겨 둔 조건이 없습니다.');
      return;
    }
    showJobSnapshotSheet(
      context,
      snapshot: snapshot,
      title: row.siteName,
      statusLabel: row.jobClosed ? row.jobStatusLabel : '',
      showAddressDetail: row.isContract,
    );
  }

  @override
  Widget build(BuildContext context) {
    final board = widget.scope == JobSeekingScope.team
        ? ref.watch(workerTeamJobBoardProvider)
        : ref.watch(workerJobBoardProvider);
    final stage = _resolvedStage(board);
    final rows = board.of(stage);
    final showRows = widget.fullPage || _expanded;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(board),
        _StageTabs(
          selected: stage,
          counts: {
            for (final stage in WorkerJobStage.values)
              stage: board.countOf(stage),
          },
          onSelect: _selectStage,
        ),
        if (showRows)
          if (widget.fullPage)
            Expanded(
              child: rows.isEmpty
                  ? _emptyStage(stage, expanded: true)
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        0,
                        AppSpacing.md,
                        AppSpacing.lg,
                      ),
                      itemCount: rows.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.xs),
                      itemBuilder: (context, index) => _tile(
                        rows[index],
                        highlighted:
                            widget.highlightJobId.isNotEmpty &&
                            rows[index].jobId == widget.highlightJobId,
                      ),
                    ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: rows.isEmpty
                  ? _emptyStage(stage, expanded: true)
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.xs,
                        AppSpacing.md,
                        AppSpacing.xs,
                      ),
                      itemCount: rows.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.xs),
                      itemBuilder: (context, index) => _tile(
                        rows[index],
                        highlighted:
                            widget.highlightJobId.isNotEmpty &&
                            rows[index].jobId == widget.highlightJobId,
                      ),
                    ),
            )
        else
          _collapsedHint(board, stage),
      ],
    );
  }

  Widget _header(WorkerJobBoard board) {
    final textTheme = Theme.of(context).textTheme;
    final actionable = board.countOf(WorkerJobStage.paymentDue);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        0,
      ),
      child: Row(
        children: [
          Text(
            widget.scope.title,
            style: textTheme.titleSmall!.copyWith(fontWeight: FontWeight.w800),
          ),
          if (actionable > 0) ...[
            const SizedBox(width: AppSpacing.xs),
            Icon(
              Icons.notifications_active_outlined,
              size: AppSpacing.iconSm,
              color: AppColors.warning,
            ),
            const SizedBox(width: AppSpacing.hairline),
            Text(
              '입금 확인 $actionable',
              style: textTheme.labelSmall!.copyWith(
                color: AppColors.warning,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const Spacer(),
          if (!widget.fullPage)
            TextButton(
              onPressed: () => context.push(
                '/jobs/my-applications?scope=${widget.scope.name}',
              ),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, AppSpacing.xl),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: AppColors.textSecondary,
              ),
              child: const Text('전체 보기'),
            ),
        ],
      ),
    );
  }

  Widget _collapsedHint(WorkerJobBoard board, WorkerJobStage stage) {
    final textTheme = Theme.of(context).textTheme;
    final paymentDue = board.countOf(WorkerJobStage.paymentDue);
    final message = paymentDue > 0
        ? '입금대기 $paymentDue건 · 탭을 눌러 [입금 확인]하고 정산을 끝내세요'
        : '탭을 누르면 그 단계 일감이 여기 펼쳐집니다';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xxs,
        AppSpacing.md,
        AppSpacing.xxs,
      ),
      child: Text(
        message,
        style: textTheme.labelSmall!.copyWith(color: AppColors.textTertiary),
      ),
    );
  }

  Widget _emptyStage(WorkerJobStage stage, {required bool expanded}) {
    final textTheme = Theme.of(context).textTheme;
    final isTeam = widget.scope == JobSeekingScope.team;
    final message = isTeam
        ? switch (stage) {
            WorkerJobStage.applied => '아직 팀으로 지원한 공고가 없습니다.',
            WorkerJobStage.hired => '체결된 팀 계약이 없습니다.',
            WorkerJobStage.paymentDue => '정산을 기다리는 팀 계약이 없습니다.',
            WorkerJobStage.done => '끝난 팀 계약이 아직 없습니다.',
          }
        : switch (stage) {
            WorkerJobStage.applied => '아직 지원한 일감이 없습니다.',
            WorkerJobStage.hired => '체결된 일감이 없습니다.',
            WorkerJobStage.paymentDue => '입금을 기다리는 일감이 없습니다.',
            WorkerJobStage.done => '끝난 일감이 아직 없습니다.',
          };
    final hint = isTeam
        ? switch (stage) {
            WorkerJobStage.applied => '팀 탭의 [공고·초대]에서 팀 공고에 지원하면 여기에 쌓입니다.',
            WorkerJobStage.hired => '팀 공고가 체결되거나 팀 계약이 잡히면 여기에 올라옵니다.',
            WorkerJobStage.paymentDue => '팀 계약 기간이 끝나면 팀 정산이 여기로 옮겨집니다.',
            WorkerJobStage.done => '팀원 확인까지 끝난 팀 계약이 여기에 남습니다.',
          }
        : switch (stage) {
            WorkerJobStage.applied => '아래 공고를 열고 [지원하기]를 누르면 여기에 쌓입니다.',
            WorkerJobStage.hired => '체결되면 내 스케줄 달력에 바로 올라갑니다.',
            WorkerJobStage.paymentDue => '작업 종료일이 지나면 여기로 옮겨집니다.',
            WorkerJobStage.done => '입금 확인을 마친 일감이 여기에 남습니다.',
          };
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: expanded ? AppSpacing.md : AppSpacing.xxs,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: textTheme.bodySmall),
          const SizedBox(height: AppSpacing.hairline),
          Text(
            hint,
            style: textTheme.labelSmall!.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(WorkerJobRow row, {required bool highlighted}) {
    return _WorkerJobTile(
      key: ValueKey<String>('worker-job-row-${row.id}'),
      row: row,
      highlighted: highlighted,
      onAccept: row.canAcceptOffer ? () => _accept(row) : null,
      onDecline: row.canDeclineOffer ? () => _decline(row) : null,
      onCancel: row.canCancelApplication ? () => _cancel(row) : null,
      onConfirmPayment: row.canConfirmPayment
          ? () => _confirmPayment(row)
          : null,
      onClaimUnpaid: row.canClaimUnpaid ? () => _claimUnpaid(row) : null,
      onWithdrawClaim: row.claimState == UnpaidClaimState.grace
          ? () => _withdrawClaim(row)
          : null,
      onCall: row.canCall ? () => _dial(row) : null,
      onSnapshot: () => _openSnapshot(row),
    );
  }
}

/// 네 단계 탭 — 폰 폭에서 네 칸이 나란히 서도록 같은 너비로 나눕니다.
class _StageTabs extends StatelessWidget {
  const _StageTabs({
    required this.selected,
    required this.counts,
    required this.onSelect,
  });

  final WorkerJobStage selected;
  final Map<WorkerJobStage, int> counts;
  final ValueChanged<WorkerJobStage> onSelect;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      padding: const EdgeInsets.all(AppSpacing.hairline),
      decoration: BoxDecoration(
        color: AppColors.navyElevated,
        borderRadius: AppRadii.borderSm,
      ),
      child: Row(
        children: [
          for (final stage in WorkerJobStage.values)
            Expanded(
              child: Semantics(
                selected: stage == selected,
                button: true,
                label: '${stage.label} ${counts[stage] ?? 0}건',
                child: InkWell(
                  borderRadius: AppRadii.borderXs,
                  onTap: () => onSelect(stage),
                  child: Container(
                    key: ValueKey<String>('worker-stage-${stage.name}'),
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: stage == selected
                          ? AppColors.goldSoft
                          : Colors.transparent,
                      borderRadius: AppRadii.borderXs,
                      border: stage == selected
                          ? Border.all(
                              color: AppColors.gold,
                              width: AppSpacing.hairline,
                            )
                          : null,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // 좁은 폰에서도 네 칸이 다 서도록 글자를 줄여 맞춥니다.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            stage.label,
                            maxLines: 1,
                            softWrap: false,
                            style: textTheme.labelSmall!.copyWith(
                              color: stage == selected
                                  ? AppColors.gold
                                  : AppColors.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${counts[stage] ?? 0}',
                          style: textTheme.labelMedium!.copyWith(
                            color: stage == selected
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WorkerJobTile extends StatelessWidget {
  const _WorkerJobTile({
    super.key,
    required this.row,
    required this.highlighted,
    required this.onSnapshot,
    this.onAccept,
    this.onDecline,
    this.onCancel,
    this.onConfirmPayment,
    this.onClaimUnpaid,
    this.onWithdrawClaim,
    this.onCall,
  });

  final WorkerJobRow row;
  final bool highlighted;
  final VoidCallback onSnapshot;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;
  final VoidCallback? onCancel;
  final VoidCallback? onConfirmPayment;
  final VoidCallback? onClaimUnpaid;
  final VoidCallback? onWithdrawClaim;
  final VoidCallback? onCall;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  static String _md(DateTime d) => '${d.month}/${d.day}';

  String get _period =>
      '${_md(row.startDate)}(${_weekdays[row.startDate.weekday - 1]})'
      ' ~ ${_md(row.endDate)}';

  Color get _badgeColor {
    if (row.isTeam) {
      return switch (row.stage) {
        WorkerJobStage.applied => AppColors.gold,
        WorkerJobStage.hired => AppColors.info,
        WorkerJobStage.paymentDue => AppColors.warning,
        WorkerJobStage.done => AppColors.success,
      };
    }
    if (row.settlement != null) {
      return switch (row.settlement!) {
        ContractSettlement.scheduled => AppColors.gold,
        ContractSettlement.paymentDue => AppColors.warning,
        ContractSettlement.done => AppColors.success,
        ContractSettlement.cancelled => AppColors.textSecondary,
      };
    }
    return switch (row.applicationStatus) {
      ApplicationStatus.offered => AppColors.gold,
      ApplicationStatus.applied => AppColors.info,
      _ => AppColors.textSecondary,
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final closed = row.jobClosed;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: highlighted ? AppColors.navyElevated : AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(
          color: highlighted ? AppColors.gold : AppColors.divider,
          width: highlighted ? AppSpacing.hairline : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.xxs,
                  runSpacing: AppSpacing.hairline,
                  children: [
                    _Badge(label: row.statusLabel, color: _badgeColor),
                    // 추가 계약(2차·3차…) — 원 계약과 같은 현장·상대방 아래 차수 배지로 구분
                    if (row.isAdditionalContract)
                      _Badge(
                        label: '${row.contractRound}차 계약',
                        color: AppColors.info,
                      ),
                    // 스펙 1.4 ③ — 양쪽 확인(또는 3일 무응답 자동 확정)으로 **최종 확정(잠금)**
                    // 상태입니다. 이후 품수·기간을 고칠 수 없다는 것을 기술자 화면에도 보입니다.
                    if (row.settlement == ContractSettlement.done)
                      _Badge(
                        label: '최종 확정 · 수정 잠금',
                        color: AppColors.success,
                        icon: Icons.lock_outline,
                      ),
                    if (highlighted)
                      _Badge(label: '체결 요청', color: AppColors.gold),
                    if (closed && row.jobStatusLabel.isNotEmpty)
                      _Badge(
                        label: row.jobStatusLabel,
                        color: AppColors.textSecondary,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(_period, style: textTheme.labelSmall),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            row.siteName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.hairline),
          if (row.isTeam) ...[
            Text(
              '${row.employerName} · ${row.trade}${row.region.isEmpty ? '' : ' · ${row.region}'}',
              style: textTheme.bodySmall,
            ),
            Text(
              '팀 ${row.headcount}명${row.hideMoney ? ' · 단가·총액 비공개' : ' · 일당 ${MoneyFormat.won(row.dailyWage)}'}',
              style: textTheme.bodySmall,
            ),
            if (row.teamNote.isNotEmpty)
              Text(
                row.teamNote,
                style: textTheme.bodySmall!.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
          ] else ...[
            Text(
              '${row.employerName} · ${row.trade} · 일당 ${MoneyFormat.won(row.dailyWage)}',
              style: textTheme.bodySmall,
            ),
            if (row.isContract) ...[
              Text(
                '출역 ${row.workDays}일 · ${MoneyFormat.poom(row.poom)}품 · '
                '${MoneyFormat.won(row.amount)}',
                style: textTheme.bodySmall,
              ),
              Text(
                '입금 확인 ${row.paidDays}/${row.totalDays}일'
                '${row.pendingAmount > 0 ? ' · 남은 금액 ${MoneyFormat.won(row.pendingAmount)}' : ''}',
                style: textTheme.bodySmall,
              ),
            ] else if (row.applicationStatus == ApplicationStatus.hired)
              Text(
                '체결 확정 · 계약과 일정은 업체 배정으로 채워집니다',
                style: textTheme.bodySmall!.copyWith(color: AppColors.success),
              )
            else
              Text(
                row.canAcceptOffer
                    ? '업체가 체결을 요청했습니다 · 자리가 남아 있는 동안 먼저 수락한 사람이 확정됩니다'
                    : (row.applicationStatus?.isOpen == true
                          ? '${_md(row.startDate)} 시작 일감 · 결과를 기다리는 중입니다'
                          : '정리된 지원입니다 · 그때 조건만 남겨 두었습니다'),
                style: textTheme.bodySmall!.copyWith(
                  color: row.canAcceptOffer
                      ? AppColors.gold
                      : AppColors.textSecondary,
                ),
              ),
            if (row.settlement == ContractSettlement.paymentDue) ...[
              const SizedBox(height: AppSpacing.hairline),
              Text(
                row.claimState == UnpaidClaimState.confirmed
                    ? '미지불 · 3일 유예가 지났습니다 · 업체에 바로 연락해 주세요'
                    : (row.claimState == UnpaidClaimState.grace
                          ? '미입금 이의 제기함 · 업체 알림 · 3일 유예 중 (미지불 표시 아직 없음)'
                          : (row.canClaimUnpaid
                                ? '지급 기한이 ${row.overdueDays}일 지났습니다 · 돈을 못 받았으면 [미입금 이의 제기]'
                                : (row.overdueDays > 0
                                      ? '지급 기한이 ${row.overdueDays}일 지났습니다 · 입금되면 [입금 확인]을 눌러 주세요'
                                      : '작업이 끝났습니다 · 입금되면 [입금 확인]을 눌러 주세요'))),
                style: textTheme.labelSmall!.copyWith(
                  color: row.claimState == UnpaidClaimState.none
                      ? (row.overdueDays > 0
                            ? AppColors.warning
                            : AppColors.textSecondary)
                      : (row.claimState == UnpaidClaimState.confirmed
                            ? AppColors.error
                            : AppColors.info),
                ),
              ),
            ],
          ],
          if (!row.isTeam) ...[
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xxs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (onAccept != null)
                  ElevatedButton(
                    onPressed: onAccept,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, AppSpacing.xl),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                    ),
                    child: const Text('체결하기'),
                  ),
                if (onDecline != null)
                  OutlinedButton(
                    onPressed: onDecline,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, AppSpacing.xl),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      foregroundColor: AppColors.textSecondary,
                    ),
                    child: const Text('거절'),
                  ),
                if (onClaimUnpaid != null)
                  OutlinedButton(
                    key: ValueKey<String>('worker-job-claim-${row.id}'),
                    onPressed: onClaimUnpaid,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, AppSpacing.xl),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      foregroundColor: AppColors.warning,
                      side: BorderSide(color: AppColors.warning),
                    ),
                    child: const Text('미입금 이의 제기'),
                  ),
                if (onWithdrawClaim != null)
                  TextButton(
                    key: ValueKey<String>('worker-job-withdraw-${row.id}'),
                    onPressed: onWithdrawClaim,
                    child: const Text('이의 철회'),
                  ),
                if (onConfirmPayment != null)
                  ElevatedButton(
                    key: ValueKey<String>('worker-job-confirm-${row.id}'),
                    onPressed: onConfirmPayment,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: AppColors.textOnGold,
                      minimumSize: const Size(0, AppSpacing.xl),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                    ),
                    child: const Text('입금 확인'),
                  ),
                if (onCall != null)
                  OutlinedButton.icon(
                    onPressed: onCall,
                    icon: const Icon(
                      Icons.call_outlined,
                      size: AppSpacing.iconSm,
                    ),
                    label: Text(row.employerPhone),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, AppSpacing.xl),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      foregroundColor: AppColors.gold,
                    ),
                  ),
                if (row.isContract)
                  // 계약 확정 문서 한 장 — 일당/도급/견적 확정, 양쪽 확인·잠금 (스펙 1.2, v1.10.0)
                  TextButton(
                    key: ValueKey<String>('worker-job-contract-doc-${row.id}'),
                    onPressed: () =>
                        context.push('/contract/${row.contractId}'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, AppSpacing.xl),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: AppColors.gold,
                    ),
                    child: const Text('계약 문서'),
                  ),
                TextButton(
                  key: ValueKey<String>('worker-job-snapshot-${row.id}'),
                  onPressed: onSnapshot,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, AppSpacing.xl),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: AppColors.textSecondary,
                  ),
                  child: const Text('조건 보기'),
                ),
                if (onCancel != null)
                  TextButton(
                    onPressed: onCancel,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, AppSpacing.xl),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: AppColors.textTertiary,
                    ),
                    child: const Text('지원 취소'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color, this.icon});

  final String label;
  final Color color;

  /// 앞에 붙는 작은 표시 — 잠금(최종 확정)처럼 상태를 한눈에 보여야 할 때
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.hairline,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: AppRadii.borderXs,
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: AppSpacing.xs + AppSpacing.hairline, color: color),
            const SizedBox(width: AppSpacing.n3),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall!.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
