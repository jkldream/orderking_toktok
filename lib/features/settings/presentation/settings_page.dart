import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/constants/app_font_sizes.dart';
import 'package:order_king/core/persistence/ok_local_store.dart';
import 'package:order_king/features/admin/application/operator_role_provider.dart';
import 'package:order_king/features/common/applications/application/applications_notifier.dart';
import 'package:order_king/features/common/applications/application/contract_change_provider.dart';
import 'package:order_king/features/common/job_board/application/job_board_jobs_notifier.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/employer/calendar/application/employer_sites_notifier.dart';
import 'package:order_king/features/employer/calendar/application/poom_ledger_notifier.dart';
import 'package:order_king/features/settings/application/job_alert_provider.dart';
import 'package:order_king/features/worker/team/application/team_settlement_provider.dart';
import 'package:order_king/features/worker/team/application/team_workspace_provider.dart';
import 'package:order_king/shared/providers/theme_mode_provider.dart';

/// My > 설정
///
/// 화면 색(밝게 / 어둡게 / 시스템 따름)을 고르면 앱 전체에 바로 적용되고,
/// 고른 값은 다음에 앱을 열어도 그대로 남습니다.
///
/// **운영자 역할 칸은 일반 사용자에게 보이지 않습니다**(2026-12-18 기술자 2차 검수 4).
/// 개발·데모에서는 제목 '설정'을 길게 누르거나 `?operator=1`로 들어와 엽니다.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  /// 숨은 제스처(제목 길게 누르기)로 이번 화면에서만 연다 — 저장하지 않습니다.
  bool _operatorUnlocked = false;

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(themeModeProvider);
    final jobAlertOn = ref.watch(jobAlertProvider);
    // 운영자 역할 — My의 '관리자' 행을 보일지 (스펙 2.4.2).
    // 켜는 칸 자체는 일반 사용자 화면에 그리지 않습니다(개발용).
    final isOperator = ref.watch(operatorRoleProvider);
    final showOperator = operatorSwitchVisible(
      debugMode: kDebugMode,
      unlockedByGesture: _operatorUnlocked,
      isOperator: isOperator,
      fragment: Uri.base.fragment,
    );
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
        // 길게 누르면 이번 화면에서만 개발용 '운영자 역할' 칸을 엽니다.
        title: GestureDetector(
          key: const Key('settings-title-operator-gate'),
          behavior: HitTestBehavior.opaque,
          onLongPress: () => setState(() => _operatorUnlocked = true),
          child: const Text('설정'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.xxl,
        ),
        children: [
          _sectionLabel(textTheme, '화면 색'),
          _ColorOption(
            mode: ThemeMode.light,
            current: mode,
            icon: Icons.light_mode_rounded,
            title: '밝게',
            description: '낮·실내에서 화면이 밝게 보입니다',
            onTap: () =>
                ref.read(themeModeProvider.notifier).select(ThemeMode.light),
          ),
          const SizedBox(height: AppSpacing.xs),
          _ColorOption(
            mode: ThemeMode.dark,
            current: mode,
            icon: Icons.dark_mode_rounded,
            title: '어둡게',
            description: '밤·실외에서 눈부심을 줄입니다',
            onTap: () =>
                ref.read(themeModeProvider.notifier).select(ThemeMode.dark),
          ),
          const SizedBox(height: AppSpacing.xs),
          _ColorOption(
            mode: ThemeMode.system,
            current: mode,
            icon: Icons.phone_android_rounded,
            title: '시스템 따름',
            description: '폰 설정(다크 모드)을 그대로 따릅니다',
            onTap: () =>
                ref.read(themeModeProvider.notifier).select(ThemeMode.system),
          ),
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
            child: Text(
              '고른 색은 바로 앱 전체에 적용되고, 다음에 열어도 그대로 유지됩니다.',
              style: textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _sectionLabel(textTheme, '알림'),
          // 새 구인 알림 — 켜고 끈 값을 이 기기에 기억합니다.
          _SwitchRow(
            switchKey: const ValueKey<String>('job-alert-switch'),
            icon: Icons.notifications_none_rounded,
            label: '새 구인 알림',
            hint: jobAlertOn ? '켜짐 · 새 구인 공고 알림을 받습니다' : '꺼짐 · 알림을 받지 않습니다',
            value: jobAlertOn,
            onChanged: (v) => ref.read(jobAlertProvider.notifier).setEnabled(v),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (showOperator) ...[
            _sectionLabel(textTheme, '운영자 (개발용)'),
            // 관리자 화면 진입 — 운영자 역할일 때만 My에 '관리자' 행이 생깁니다.
            // 진입 자체는 숫자 네 자리 잠금으로 한 번 더 막습니다(이중 잠금).
            _SwitchRow(
              key: const Key('settings-operator-role'),
              switchKey: const ValueKey<String>('operator-role-switch'),
              icon: Icons.admin_panel_settings_outlined,
              label: '운영자 역할',
              hint: isOperator
                  ? '켜졌음 · My에 [관리자] 행이 보입니다'
                  : '꺼짐 · 일반 사용자 화면(관리자 행 없음)',
              value: isOperator,
              onChanged: (v) =>
                  ref.read(operatorRoleProvider.notifier).state = v,
            ),
            const SizedBox(height: AppSpacing.xs),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
              child: Text(
                '계정의 관리자 권한이 확인되면 자동으로 켜집니다. '
                '이 칸은 일반 사용자 화면에 보이지 않는 개발용이며, '
                '진입은 숫자 네 자리 잠금으로 한 번 더 막힙니다.',
                style: textTheme.bodySmall,
              ),
            ),
          ] else
            // 일반 사용자·라이브 화면 — 운영자 전환 칸 없이 이 한 줄만 남깁니다.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
              child: Text(
                '운영자에게는 계정 권한이 확인되면 [관리자] 메뉴가 자동으로 열립니다.',
                style: textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: AppSpacing.lg),
          _sectionLabel(textTheme, '이 기기 저장 데이터'),
          // 새로고침해도 남는 현장·공고·지원·계약을 **처음 목업으로** 되돌립니다.
          // (Supabase 5단계 전까지 쓰는 이 기기 저장소 — 추가 검수 8)
          _PlainRow(
            key: const Key('settings-reset-demo'),
            icon: Icons.restart_alt_rounded,
            label: '저장된 작업 초기화',
            trailing: '처음 상태로',
            onTap: () => _confirmReset(context, ref),
          ),
          const SizedBox(height: AppSpacing.xs),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
            child: Text(
              '웹에서 새로고침해도 등록한 현장·공고·지원·계약이 이 기기에 남습니다. '
              '이 버튼은 그것을 지우고 처음 상태로 되돌립니다.',
              style: textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _sectionLabel(textTheme, '앱 정보'),
          _PlainRow(
            icon: Icons.info_outline_rounded,
            label: '버전',
            trailing: '0.1',
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(TextTheme textTheme, String label) {
    return Padding(
      padding: const EdgeInsets.only(
        left: AppSpacing.xxs,
        bottom: AppSpacing.xs,
      ),
      child: Text(
        label,
        style: textTheme.labelMedium!.copyWith(
          color: AppColors.textTertiary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  /// 데모 데이터 초기화 — 이 기기에 남긴 현장·공고·지원·계약을 지우고 목업으로 돌립니다.
  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('저장된 작업을 초기화할까요?'),
        content: const Text(
          '이 기기에 남긴 현장·공고·지원·계약·품수 기록을 지우고 '
          '처음 상태로 돌립니다.\n'
          '(Supabase 를 연결하면 서버 데이터는 건드리지 않습니다)',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            key: const Key('settings-reset-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('초기화'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await OkLocalStore.clearAll();
    // 이 기기 저장소를 읽는 상태 + **메모리에만 있던 기록**까지 함께 처음으로
    // 되돌립니다. 전에는 계약 변경 기록·알림·팀 달력·팀 정산이 남아 있어
    // 초기화 뒤에도 계약 상태와 기록이 어긋났습니다 (2026-12-18 검수 5).
    ref.invalidate(employerSitesProvider);
    ref.invalidate(jobBoardJobsProvider);
    ref.invalidate(applicationsProvider);
    ref.invalidate(contractsProvider);
    ref.invalidate(workLogsProvider);
    ref.invalidate(poomLedgerProvider);
    ref.invalidate(contractChangeProvider);
    ref.invalidate(notificationCenterProvider);
    ref.invalidate(teamCalendarProvider);
    ref.invalidate(teamSettlementProvider);
    ref.invalidate(teamInfoProvider);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('저장된 작업을 처음 상태로 되돌렸습니다.')),
    );
  }
}

class _ColorOption extends StatelessWidget {
  const _ColorOption({
    required this.mode,
    required this.current,
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final ThemeMode mode;
  final ThemeMode current;
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final on = mode == current;

    return Material(
      color: AppColors.navySurface,
      borderRadius: AppRadii.borderMd,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.borderMd,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: AppRadii.borderMd,
            border: Border.all(
              color: on ? AppColors.gold : AppColors.divider,
              width: on ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: on ? AppColors.goldSoft : AppColors.navyElevated,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: on ? AppColors.gold : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleSmall!.copyWith(
                        fontSize: AppFontSizes.body,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.hairline),
                    Text(description, style: textTheme.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(
                on ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 22,
                color: on ? AppColors.gold : AppColors.divider,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 켜고 끄는 줄 — 이름 아래 한 줄 안내가 붙습니다.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    super.key,
    required this.icon,
    required this.label,
    required this.hint,
    required this.value,
    required this.onChanged,
    this.switchKey,
  });

  /// 줄 안의 스위치에 붙일 이름표 — 테스트가 정확히 그 스위치를 누르게.
  final Key? switchKey;

  final IconData icon;
  final String label;
  final String hint;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.only(
        left: AppSpacing.md,
        right: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: textTheme.titleSmall),
                const SizedBox(height: AppSpacing.hairline),
                Text(hint, style: textTheme.bodySmall),
              ],
            ),
          ),
          Switch(
            key: switchKey,
            value: value,
            onChanged: onChanged,
            activeTrackColor: AppColors.gold,
          ),
        ],
      ),
    );
  }
}

class _PlainRow extends StatelessWidget {
  const _PlainRow({
    super.key,
    required this.icon,
    required this.label,
    required this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final row = SizedBox(
      height: 58,
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.sm),
          Text(label, style: textTheme.titleSmall),
          const Spacer(),
          Text(trailing, style: textTheme.bodySmall),
          if (onTap != null) ...[
            const SizedBox(width: AppSpacing.xxs),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.textTertiary,
            ),
          ],
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.divider),
      ),
      child: onTap == null
          ? row
          : InkWell(onTap: onTap, child: row),
    );
  }
}
