import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/core/utils/money_format.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/applications/application/offer_rules.dart';
import 'package:order_king/features/common/applications/presentation/widgets/application_confirm_sheet.dart';
import 'package:order_king/features/common/applications/presentation/widgets/application_status_chip.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/widgets/ok_chip.dart';
import 'package:order_king/shared/widgets/ok_empty_state.dart';
import 'package:url_launcher/url_launcher.dart';

/// 업체 — **지원자 관리**.
///
/// 업체 모드 '구인' 탭의 공고 카드 '지원자 N명'으로 들어옵니다.
/// 지원자 카드에는 이름·공종·등급(내 장부에 있으면 A/B/C)·함께 일한 횟수·
/// 한 줄 소개·지원한 시각이 뜨고, **전화번호는 찍지 않습니다** — '전화' 버튼만.
///
/// - 제안: 그 지원이 '제안 보냄'이 되고 기술자에게 '체결 요청' 알림이 갑니다.
///   제안에는 유효 시간이 없습니다 — 자리가 찰 때까지 몇 차수든 보낼 수 있고,
///   자리가 남아 있는 동안 먼저 수락한 사람이 확정됩니다.
/// - 여러 명 선택: 카드 체크박스 + 위 '선택한 N명에게 체결 제안'.
///   정원의 1.5배수를 넘기면 한 줄 경고만 하고 막지는 않습니다.
/// - 채용: 제안 없이 바로 확정 — 계약이 생겨 업체 스케줄의 그 현장·날짜에 배치.
///   정원이 차면 남은 지원·제안은 '만료'(모집 마감)로 내려갑니다.
/// - 거절: 확인 시트 한 번.
class ApplicantManagementPage extends ConsumerStatefulWidget {
  const ApplicantManagementPage({super.key, required this.jobId});

  final String jobId;

  static String _md(DateTime d) => '${d.month}/${d.day}';

  static String _two(int v) => v.toString().padLeft(2, '0');

  static String _appliedAt(DateTime d) =>
      '${_md(d)} ${_two(d.hour)}:${_two(d.minute)}';

  @override
  ConsumerState<ApplicantManagementPage> createState() =>
      _ApplicantManagementPageState();
}

class _ApplicantManagementPageState
    extends ConsumerState<ApplicantManagementPage> {
  /// 여러 명 선택 모드 — 카드마다 체크박스가 붙습니다.
  bool _selecting = false;
  final Set<String> _selected = <String>{};

  Future<void> _dial(String phone) async {
    final digits = phone.replaceAll(RegExp('[^0-9+]'), '');
    if (digits.isEmpty) return;
    try {
      await launchUrl(Uri(scheme: 'tel', path: digits));
    } catch (_) {
      // 걸 수 없는 환경(웹 미리보기 등)에서는 아무 일도 하지 않습니다.
    }
  }

  void _hire(JobApplication application) {
    final outcome = ref.read(applicationsProvider.notifier).hire(application.id);
    final message = switch (outcome) {
      HireOutcome.hired => '채용했습니다 · 스케줄에 이 기술자를 배치했습니다',
      HireOutcome.full => '정원이 이미 찼습니다',
      HireOutcome.notHireable => '이미 정리된 지원입니다',
      HireOutcome.jobMissing => '공고를 찾을 수 없습니다',
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _reject(JobApplication application) async {
    final ok = await showApplicationConfirmSheet(
      context,
      title: '지원 거절',
      message: '${application.workerName} 님의 지원을 거절할까요?\n'
          '지원자에게 거절 알림이 남습니다.',
      confirmLabel: '거절',
      confirmColor: AppColors.error,
    );
    if (!ok || !mounted) return;

    ref.read(applicationsProvider.notifier).reject(application.id);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('지원을 거절했습니다.')),
    );
  }

  /// 체결 제안 보내기 — 고른 사람 이름을 먼저 보여 주고 한 번 물어봅니다.
  Future<void> _sendOffers(List<JobApplication> targets) async {
    if (targets.isEmpty) return;
    final names = targets.map((a) => a.workerName).join('·');
    final message = targets.length == 1
        ? '$names 님에게 체결 제안을 보냅니다.\n'
            '자리가 남아 있는 동안 먼저 수락한 사람부터 확정됩니다.'
        : '$names ${targets.length}명에게 체결 제안을 보냅니다.\n'
            '자리가 남아 있는 동안 먼저 수락한 사람부터 확정됩니다.';

    final ok = await showApplicationConfirmSheet(
      context,
      title: '체결 제안',
      message: message,
      confirmLabel: '제안 보내기',
    );
    if (!ok || !mounted) return;

    final sent = ref.read(applicationsProvider.notifier).sendOffers(
          widget.jobId,
          targets.map((a) => a.id),
        );
    if (!mounted) return;

    setState(() {
      _selecting = false;
      _selected.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(sent.isEmpty
            ? '제안을 보낼 수 있는 지원이 없습니다'
            : '${sent.length}명에게 체결 제안을 보냈습니다 · 먼저 수락한 사람이 확정됩니다'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final jobs = ref.watch(jobBoardJobsProvider);
    JobPostingMock? job;
    for (final candidate in jobs) {
      if (candidate.id == widget.jobId) {
        job = candidate;
        break;
      }
    }

    final applications = ref
        .watch(applicationsProvider)
        .where((a) => a.jobId == widget.jobId)
        .toList()
      ..sort((a, b) => b.appliedAt.compareTo(a.appliedAt));
    final hired = applications.where((a) => a.status.isHired).length;
    final seatsLeft = job == null
        ? 0
        : (job.headcount - hired) < 0
            ? 0
            : job.headcount - hired;
    final openApplications =
        applications.where((a) => a.status.isOpen).toList();

    // 정리가 끝난 지원이 선택에 남아 있으면 지웁니다.
    final selectableIds = applications
        .where((a) => a.status == ApplicationStatus.applied)
        .map((a) => a.id)
        .toSet();
    _selected.removeWhere((id) => !selectableIds.contains(id));

    final selectedRows = applications
        .where((a) => _selected.contains(a.id))
        .toList();
    final warning = job == null
        ? null
        : offerVolumeWarning(
            headcount: job.headcount,
            selected: _selected.length,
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
        title: const Text('지원자 관리'),
      ),
      body: job == null
          ? const Center(child: Text('공고를 찾을 수 없습니다.'))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(job.siteName, style: textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.hairline),
                      Text(
                        '${job.tradeName} · ${job.skillLevel.label} · '
                        '일당 ${MoneyFormat.won(job.dailyWage)}',
                        style: textTheme.bodySmall,
                      ),
                      Text(
                        '기간 ${ApplicantManagementPage._md(job.workStartDate)}'
                        ' ~ ${ApplicantManagementPage._md(job.workEndDate)}'
                        ' · 모집 ${job.headcount}명',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '지원 ${applications.length}명 · 확정 $hired명',
                              style: textTheme.labelMedium!.copyWith(
                                color: hired > 0
                                    ? AppColors.success
                                    : AppColors.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            seatsLeft > 0 ? '남은 자리 $seatsLeft명' : '모집이 끝났습니다',
                            style: textTheme.labelMedium!.copyWith(
                              color: seatsLeft > 0
                                  ? AppColors.info
                                  : AppColors.warning,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      if (openApplications.isNotEmpty && seatsLeft > 0) ...[
                        const SizedBox(height: AppSpacing.xxs),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => setState(() {
                              _selecting = !_selecting;
                              _selected.clear();
                            }),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.gold,
                              minimumSize: const Size(0, 40),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: Icon(
                              _selecting
                                  ? Icons.close_rounded
                                  : Icons.checklist_rounded,
                              size: AppSpacing.iconMd,
                            ),
                            label: Text(_selecting ? '선택 취소' : '여러 명 선택'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_selecting)
                  _SelectionBar(
                    selectedCount: _selected.length,
                    warning: warning,
                    onSend: selectedRows.isEmpty
                        ? null
                        : () => _sendOffers(selectedRows),
                  ),
                const Divider(height: 1),
                Expanded(
                  child: applications.isEmpty
                      ? const OkEmptyState(
                          message: '아직 지원자가 없습니다',
                          icon: Icons.people_outline_rounded,
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.sm,
                            AppSpacing.md,
                            AppSpacing.xxl,
                          ),
                          itemCount: applications.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.xs),
                          itemBuilder: (context, index) {
                            final application = applications[index];
                            final canPick = _selecting &&
                                application.status ==
                                    ApplicationStatus.applied;
                            return _ApplicantCard(
                              application: application,
                              seatsLeft: seatsLeft,
                              selectable: canPick,
                              selected: _selected.contains(application.id),
                              onToggleSelect: canPick
                                  ? () => setState(() {
                                        if (!_selected.remove(application.id)) {
                                          _selected.add(application.id);
                                        }
                                      })
                                  : null,
                              onCall: application.phone.isEmpty
                                  ? null
                                  : () => _dial(application.phone),
                              onOffer: application.status ==
                                          ApplicationStatus.applied &&
                                      seatsLeft > 0
                                  ? () => _sendOffers([application])
                                  : null,
                              onHire: application.status.isOpen &&
                                      seatsLeft > 0
                                  ? () => _hire(application)
                                  : null,
                              onReject: application.status.isOpen
                                  ? () => _reject(application)
                                  : null,
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

/// 여러 명 선택 중일 때 목록 위에 붙는 줄 — 경고 한 줄 + 보내기 버튼.
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.selectedCount,
    required this.warning,
    required this.onSend,
  });

  final int selectedCount;
  final String? warning;
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navyElevated,
        borderRadius: AppRadii.borderMd,
        border: Border.all(
          color: AppColors.gold.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            selectedCount == 0 ? '제안할 지원자를 고르세요' : '$selectedCount명 선택',
            style: textTheme.labelMedium!.copyWith(
              fontWeight: FontWeight.w700,
              color: selectedCount == 0 ? AppColors.textSecondary : AppColors.gold,
            ),
          ),
          if (warning != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              warning!,
              style: textTheme.labelSmall!.copyWith(color: AppColors.warning),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          ElevatedButton(
            onPressed: onSend,
            child: Text('선택한 $selectedCount명에게 체결 제안'),
          ),
        ],
      ),
    );
  }
}

class _ApplicantCard extends StatelessWidget {
  const _ApplicantCard({
    required this.application,
    required this.seatsLeft,
    this.selectable = false,
    this.selected = false,
    this.onToggleSelect,
    this.onCall,
    this.onOffer,
    this.onHire,
    this.onReject,
  });

  final JobApplication application;

  /// 이 공고에 남은 자리 — 0이면 '모집이 끝났습니다'로 버튼을 닫습니다.
  final int seatsLeft;

  final bool selectable;
  final bool selected;
  final VoidCallback? onToggleSelect;
  final VoidCallback? onCall;
  final VoidCallback? onOffer;
  final VoidCallback? onHire;
  final VoidCallback? onReject;

  Color _gradeColor(DirectoryGrade grade) => switch (grade) {
        DirectoryGrade.ace => AppColors.success,
        DirectoryGrade.reserve => AppColors.info,
        DirectoryGrade.normal => AppColors.textSecondary,
      };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // 내 장부(업체 인맥 → 기술자 인맥)에 있으면 등급과 함께 일한 횟수를 붙입니다.
    final ledger = Mocks.contactByName(application.workerName);
    final gradeColor = ledger == null ? null : _gradeColor(ledger.grade);
    final open = application.status.isOpen;
    final seatsGone = open && seatsLeft <= 0;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(
          color: application.status.isHired
              ? AppColors.success
              : application.status == ApplicationStatus.offered
                  ? AppColors.info.withValues(alpha: 0.6)
                  : AppColors.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (selectable) ...[
                SizedBox(
                  width: AppSpacing.xl,
                  height: AppSpacing.xl,
                  child: Checkbox(
                    value: selected,
                    onChanged: (_) => onToggleSelect?.call(),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                const SizedBox(width: AppSpacing.xxs),
              ] else ...[
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: (gradeColor ?? AppColors.gold).withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    application.workerName.substring(0, 1),
                    style: textTheme.titleSmall!.copyWith(
                      color: gradeColor ?? AppColors.gold,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.xxs,
                      runSpacing: AppSpacing.xxs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          application.workerName,
                          style: textTheme.titleSmall,
                        ),
                        if (ledger != null)
                          OkChip(
                            label: '${ledger.grade.label} ${ledger.grade.code}',
                            color: gradeColor,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '${application.trade} · ${application.techTier}',
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.hairline),
                    Text(
                      ledger == null
                          ? '내 장부에 없음 · 함께 일한 기록 없음'
                          : '함께 일한 ${ledger.contractCount}회',
                      style: textTheme.bodySmall!.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              ApplicationStatusChip(
                status: application.status,
                employerSide: true,
              ),
            ],
          ),
          if (application.intro.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(application.intro, style: textTheme.bodyMedium),
          ],
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: Text(
                  '지원 ${ApplicantManagementPage._appliedAt(application.appliedAt)}',
                  style: textTheme.labelSmall,
                ),
              ),
              // 연락처는 숫자로 찍지 않고 이 버튼 하나로만 겁니다.
              if (onCall != null)
                IconButton(
                  tooltip: '전화',
                  onPressed: onCall,
                  iconSize: 20,
                  color: AppColors.textPrimary,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(40, 40),
                    backgroundColor: AppColors.navyElevated,
                    shape: const CircleBorder(),
                  ),
                  icon: const Icon(Icons.call_outlined),
                ),
            ],
          ),
          if (application.status == ApplicationStatus.offered) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '제안 보냄 · 답을 기다리는 중',
              style: textTheme.labelMedium!.copyWith(
                color: AppColors.info,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (application.status.isHired) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '채용 확정 · 스케줄의 이 현장에 배치했습니다',
              style: textTheme.labelMedium!.copyWith(
                color: AppColors.success,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (application.status == ApplicationStatus.expired) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              '만료 · ${application.expireReason?.label ?? '모집 마감'}',
              style: textTheme.labelMedium!.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (open && !selectable) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onOffer,
                    child: const Text('제안'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onHire,
                    child: const Text('채용'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onReject,
                    child: const Text('거절'),
                  ),
                ),
              ],
            ),
            if (seatsGone) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '모집이 끝났습니다 · 남은 자리가 없어 제안·채용을 할 수 없습니다',
                style: textTheme.labelSmall!.copyWith(color: AppColors.warning),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
