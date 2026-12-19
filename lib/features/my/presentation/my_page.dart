import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_mode.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/admin/application/operator_role_provider.dart';
import 'package:order_king/features/common/notifications/application/notification_center.dart';
import 'package:order_king/features/common/notifications/presentation/notification_page.dart';
import 'package:order_king/features/employer/company/application/company_profile_provider.dart';
import 'package:order_king/features/start/application/start_gate_provider.dart';
import 'package:order_king/features/worker/dashboard/application/worker_schedule_notifier.dart';
import 'package:order_king/features/worker/profile/application/worker_profile_provider.dart';
import 'package:order_king/features/worker/team/application/team_role_provider.dart';
import 'package:order_king/shared/models/ui_models.dart';
import 'package:order_king/shared/providers/mode_provider.dart';
import 'package:order_king/shared/widgets/nickname_bundle.dart';
import 'package:url_launcher/url_launcher.dart';

/// 고객센터 문의 이메일 — v1은 안내 문구 + 문의 이메일 링크만 둡니다 (스펙 2.4.1).
/// (데모용 주소 — 출시 전 실제 문의 주소로 확정)
const String kOrderKingSupportEmail = 'help@orderking.kr';

/// My — 내 정보 · 사실 숫자 평판 · 모드 전환 · 설정/세무/약관/탈퇴 진입.
///
/// 맨 위 카드는 **지금 내 이름과 전화번호**를 보여 주고, 누르면
/// 기술자는 '내 프로필', 업체는 '회사 정보'로 들어갑니다.
/// 화면 색(밝게/어둡게)은 '설정' 안에서 바꿉니다.
class MyPage extends ConsumerWidget {
  const MyPage({super.key});

  /// 내 스케줄 달력과 같은 재료로 만든 한 달 가용 표시 (스펙 1.9·3.2).
  /// 일정이 있는 날 = 출역(0품 제외) · 빈 날 = 가용일. 내용은 보여 주지 않습니다.
  List<ScheduleDayMark> _workerAvailability(WidgetRef ref) {
    final state = ref.watch(workerScheduleProvider);
    final month = state.focusedMonth;
    final lastDay = DateTime(month.year, month.month + 1, 0).day;
    final worked = <int>{
      for (final shift in state.shifts)
        if (shift.poom > 0 &&
            shift.date.year == month.year &&
            shift.date.month == month.month)
          shift.date.day,
    };
    return [
      for (var day = 1; day <= lastDay; day++)
        ScheduleDayMark(
          date: DateTime(month.year, month.month, day),
          isAvailable: !worked.contains(day),
        ),
    ];
  }

  /// 로그아웃 — 시작 화면(둘러보기 처음)으로 돌아갑니다. 저장한 것은 지우지 않습니다.
  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('로그아웃할까요?'),
        content: const Text(
          '앱을 켤 때 보는 시작 화면으로 돌아갑니다.\n'
          '등록한 현장·프로필은 이 기기에 그대로 남습니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('로그아웃'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(startGateProvider.notifier).backToStart();
  }

  /// 고객센터 v1 — 안내 문구 + 문의 이메일 링크만 (스펙 2.4.1, 확정).
  Future<void> _showCustomerCenter(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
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
                '고객센터',
                style: textTheme.titleMedium!.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '오더킹 사용 중 궁금한 점이나 불편한 점을 아래 문의 이메일로 보내 주세요.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                key: const Key('customer-center-email'),
                onPressed: () async {
                  final uri = Uri(
                    scheme: 'mailto',
                    path: kOrderKingSupportEmail,
                    queryParameters: {'subject': '오더킹 문의'},
                  );
                  try {
                    await launchUrl(uri);
                  } catch (_) {
                    // 메일 앱을 열 수 없는 환경(웹 미리보기 등)에서는 아무 일도 하지 않습니다.
                  }
                },
                icon: const Icon(Icons.mail_outline_rounded, size: 18),
                label: Text('이메일로 문의하기 · $kOrderKingSupportEmail'),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '오더킹은 구인·구직을 돕는 도구이며, 정산·분쟁은 당사자끼리 '
                '전화로 해결합니다.',
                style: textTheme.bodySmall!.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                height: AppSpacing.xxl,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('확인'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(modeProvider);
    final textTheme = Theme.of(context).textTheme;
    final isWorker = mode == AppMode.worker;
    // 운영자 역할일 때만 '관리자' 행을 보입니다 (스펙 2.4.2·3.5).
    final isOperator = ref.watch(operatorRoleProvider);

    final worker = ref.watch(workerProfileProvider);
    final company = ref.watch(companyProfileProvider);
    final unreadCount = ref.watch(notificationBadgeCountProvider);

    final name = isWorker
        ? (worker.name.isEmpty ? '내 프로필을 등록해 주세요' : worker.name)
        : (company.companyName.isEmpty
              ? '회사 정보를 등록해 주세요'
              : company.companyName);

    final detailParts = <String>[
      if (isWorker) ...[
        if (worker.trade.isNotEmpty) worker.trade,
        if (worker.careerYears > 0) '${worker.careerYears}년',
        if (worker.region.isNotEmpty) worker.region,
      ] else ...[
        '인테리어 업체',
        if (company.managerName.isNotEmpty) '담당 ${company.managerName}',
        if (company.region.isNotEmpty) company.region,
      ],
    ];

    final phone = isWorker ? worker.phone : company.phone;
    final availabilityBundle = Mocks.myWorkerBundle.withAvailability(
      _workerAvailability(ref),
    );
    final bundle = isWorker
        // 내 가용 달력은 내 스케줄(출역)과 같은 출처 — 업체가 보는 닉네임 덩어리
        // 달력과 같은 날이 '일정 있음'으로 잡힙니다 (스펙 3.2).
        // 이력 타임스탬프는 공개로 둔 사람에게만 상세에 보입니다 (스펙 3.5).
        ? (worker.historyPublic
              ? availabilityBundle.withHistory(Mocks.myWorkerHistoryStamps)
              : availabilityBundle)
        : Mocks.myEmployerBundle;

    return ListView(
      key: const Key('my-scroll'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xxl,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Text(
            'My',
            style: textTheme.headlineSmall!.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        // 내 정보 카드 — 이름·전화번호가 보이고, 누르면 프로필/회사 정보로.
        // 2026-12-19 구름이 검수 9 — 아래 '내 프로필/회사 정보' 행과 진입이 둘로
        // 나뉘어 있던 것을 이 카드 하나로 정리했습니다(행은 삭제).
        Material(
          color: AppColors.navySurface,
          borderRadius: AppRadii.borderMd,
          child: InkWell(
            key: const Key('my-profile-card'),
            borderRadius: AppRadii.borderMd,
            onTap: () => context.push(
              isWorker ? '/worker/profile' : '/employer/company',
            ),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                children: [
                  Container(
                    width: AppSpacing.iconLg + AppSpacing.xxs,
                    height: AppSpacing.iconLg + AppSpacing.xxs,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.goldSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      isWorker ? '기' : '업',
                      style: textTheme.titleMedium!.copyWith(
                        color: AppColors.gold,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium!.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (detailParts.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            detailParts.join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.xxs),
                        Row(
                          children: [
                            Icon(
                              Icons.call_outlined,
                              size: AppSpacing.iconSm,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: AppSpacing.xxs),
                            Expanded(
                              child: Text(
                                phone.isEmpty ? '전화번호 없음' : phone,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: AppSpacing.iconMd,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),

        // 오픈 이벤트 무료 이용 안내 (스펙 1.11 — v1 전원 무료, 결제 동선 없음)
        Container(
          key: const Key('my-free-event-banner'),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: AppColors.goldSoft,
            borderRadius: AppRadii.borderMd,
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.celebration_outlined,
                size: AppSpacing.iconMd,
                color: AppColors.gold,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  '오픈 이벤트 무료 이용 중 — 팀 기능 포함 전원 무료',
                  style: textTheme.bodySmall!.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),

        // 내 평판 — 닉네임 덩어리 사실 숫자 (스펙 1.9, 별점 없음)
        Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.sm,
            AppSpacing.xs,
            AppSpacing.sm,
            AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: AppColors.navySurface,
            borderRadius: AppRadii.borderMd,
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isWorker ? '내 평판 · 사실 숫자' : '업체 평판 · 사실 숫자',
                style: textTheme.labelMedium!.copyWith(
                  color: AppColors.textTertiary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              NicknameBundle(data: bundle),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // `내 프로필`·`회사 정보` 행은 위 정보 카드와 같은 곳으로 들어가고,
        // 바로 위 평판 카드(내 닉네임 덩어리)와도 겹쳐서 2026-12-19 정리했습니다 —
        // 진입은 위 **프로필 카드 하나**만 둡니다.
        if (isWorker)
          _menuSwitchRow(
            context,
            key: const Key('my-history-public'),
            icon: Icons.schedule_outlined,
            label: '이력 타임스탬프 공개',
            detail: worker.historyPublic
                ? '내 평판 카드 상세에 활동 시각을 보여 줍니다'
                : '비공개 · 내 평판 카드에 활동 시각을 숨깁니다',
            value: worker.historyPublic,
            onChanged: (v) async {
              await ref
                  .read(workerProfileProvider.notifier)
                  .setHistoryPublic(v);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    v ? '이력 타임스탬프를 공개로 바꿨습니다.' : '이력 타임스탬프를 비공개로 바꿨습니다.',
                  ),
                ),
              );
            },
          ),
        // 모드 전환 — **업체 모드 My에서는 뺐습니다**(2026-12-18 팀장 직접 검수 39).
        // 기술자 모드에서는 그대로 두고, 업체↔기술자 전환은 상단 모드 스위처로 합니다.
        if (isWorker)
          _menuRow(
            context,
            key: const Key('my-mode-switch'),
            icon: Icons.swap_horiz_rounded,
            label: '업체 모드로 전환',
            detail: '지금은 워커 화면 · 누르면 업체 화면으로 바뀝니다',
            onTap: () => ref.read(modeProvider.notifier).setMode(AppMode.order),
          ),
        _menuRow(
          context,
          key: const Key('my-settings'),
          icon: Icons.palette_outlined,
          label: '설정',
          detail: '화면 색 · 알림',
          onTap: () => context.push('/settings'),
        ),
        // 정산 현황 행은 업체 모드 My에서 삭제했습니다 (검수 39) —
        // 정산은 스케줄 탭의 현장 카드에서 그대로 봅니다.
        // 세무 내보내기 — 정산 장부만 CSV·표 미리보기 (스펙 2.4.1·4.5)
        _menuRow(
          context,
          key: const Key('my-tax-export'),
          icon: Icons.description_outlined,
          label: '세무 내보내기',
          detail: '정산 장부 · CSV · 표 미리보기',
          onTap: () => context.push('/my/tax-export'),
        ),
        if (isWorker)
          _menuRow(
            context,
            key: const Key('my-safety-docs'),
            icon: Icons.verified_user_outlined,
            label: '안심 서류',
            detail: '기초안전교육 · 보유 자격 · 서버 미저장',
            onTap: () => context.push('/my/safety-docs'),
          ),
        _menuRow(
          context,
          icon: Icons.help_outline_rounded,
          label: '고객센터',
          detail: '문의 이메일',
          onTap: () => _showCustomerCenter(context),
        ),
        _menuRow(
          context,
          key: const Key('my-notifications'),
          icon: Icons.notifications_none_rounded,
          label: '공지 & 알림',
          detail: unreadCount > 0 ? '안 읽음 $unreadCount건' : '새 알림 없음',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('공지 & 알림')),
                body: const NotificationPage(),
              ),
            ),
          ),
        ),
        _menuRow(
          context,
          key: const Key('my-terms'),
          icon: Icons.privacy_tip_outlined,
          label: '약관 · 개인정보',
          detail: '이용약관 · 처리방침 · 동의 내역',
          onTap: () => context.push('/terms'),
        ),
        _menuRow(
          context,
          key: const Key('my-withdraw'),
          icon: Icons.person_off_outlined,
          label: '회원 탈퇴',
          detail: '개인정보 파기',
          onTap: () => context.push('/my/withdraw'),
        ),
        // 둘러보기 설정(접힘) — 팀 역할을 바꿔 화면을 미리 보는 자리.
        // 기본 화면에는 내부 용어(`검수용`)를 내보내지 않습니다 (2026-12-19 다현 검수 6).
        // 팀 탭 자체에는 수동 전환 토글을 두지 않습니다 (2026-12-19 확정).
        if (isWorker) _browseSettingsCard(context, ref),
        const SizedBox(height: AppSpacing.sm),
        const Divider(height: 1),
        const SizedBox(height: AppSpacing.sm),
        // 관리자는 탭이 아니라 My 맨 아래 행으로 들어갑니다. (숫자 네 자리 잠금)
        // 운영자 역할이 아닐 때는 행 자체를 그리지 않습니다 — 일반 사용자에게
        // '운영자 전용' 메뉴가 보이면 안 됩니다 (스펙 2.4.2·3.5).
        if (isOperator) ...[
          _menuRow(
            context,
            key: const Key('my-admin'),
            icon: Icons.admin_panel_settings_outlined,
            label: '관리자',
            detail: '운영자 전용 · 숫자 네 자리 잠금',
            onTap: () => context.push('/admin'),
          ),
        ],
        _menuRow(
          context,
          icon: Icons.logout_rounded,
          label: '로그아웃',
          detail: '둘러보기 처음으로',
          onTap: () => _confirmLogout(context, ref),
        ),
        const SizedBox(height: AppSpacing.md),
        Center(child: Text('오더킹 0.1', style: textTheme.bodySmall)),
      ],
    );
  }

  /// **둘러보기 설정** — 접혀 있다가 펼치면 `팀 역할 바꿔 보기(둘러보기)`가 나옵니다.
  ///
  /// 팀 탭은 `workerTeamRoleProvider`(`user_id == team_leader_id`)로 스스로 갈리므로,
  /// 단일 기기에서 세 상태를 눈으로 확인하려고 이 자리(My 맨 아래)에만 둡니다.
  /// 내부 검수용 표현 대신 둘러보기용 사용자 언어로 다듬었습니다 (2026-12-19).
  Widget _browseSettingsCard(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final role = ref.watch(workerTeamRoleProvider);
    Widget chip(WorkerTeamRole value, String label, Key key) => ChoiceChip(
      key: key,
      label: Text(label),
      selected: role == value,
      // 데스크톱에서 칩 높이가 낮아 누르기 불편하던 것 — 클릭 영역을 넉넉히
      // (2026-12-19 정다현 님 피클 P3).
      materialTapTargetSize: MaterialTapTargetSize.padded,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      onSelected: (_) =>
          ref.read(cachedTeamLeaderIdProvider.notifier).mockSet(value),
    );
    return Material(
      key: const Key('my-browse-settings'),
      color: AppColors.navySurface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.borderMd,
        side: BorderSide(color: AppColors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          childrenPadding: const EdgeInsets.fromLTRB(
            AppSpacing.sm,
            0,
            AppSpacing.sm,
            AppSpacing.sm,
          ),
          title: Text(
            '둘러보기 설정',
            style: textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '화면을 미리 보는 둘러보기용 설정입니다',
            style: textTheme.labelSmall!.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
          children: [
            Container(
              key: const Key('my-team-role-mock'),
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.xs),
              decoration: BoxDecoration(
                color: AppColors.navyElevated,
                borderRadius: AppRadii.borderMd,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '팀 역할 바꿔 보기(둘러보기)',
                    style: textTheme.bodyMedium!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.hairline),
                  Text(
                    '팀 탭을 지금 ${role.label} 화면으로 바꿔 봅니다',
                    style: textTheme.labelSmall!.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    children: [
                      chip(
                        WorkerTeamRole.leader,
                        '팀장',
                        const Key('my-team-role-leader'),
                      ),
                      chip(
                        WorkerTeamRole.member,
                        '팀원',
                        const Key('my-team-role-member'),
                      ),
                      chip(
                        WorkerTeamRole.none,
                        '미소속',
                        const Key('my-team-role-none'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuRow(
    BuildContext context, {
    Key? key,
    required IconData icon,
    required String label,
    required String detail,
    VoidCallback? onTap,
  }) {
    final textTheme = Theme.of(context).textTheme;
    // 행 사이의 틈(AppSpacing.xs)까지 이 행의 터치 영역에 넣습니다.
    // (원격 브라우저에서 행 경계 바로 위를 눌러 빗나가던 것을 막습니다)
    // 메뉴 이름과 설명을 위아래 두 줄로 둡니다 — 좁은 화면에서도 이름·설명이
    // 잘리지 않게(전에는 한 줄에 몰아 넣어 설명이 말줄임으로 잘렸습니다).
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: AppRadii.borderMd,
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Ink(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: AppColors.navySurface,
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: AppColors.divider),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: AppSpacing.iconMd + 3,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(label, style: textTheme.titleSmall),
                        const SizedBox(height: AppSpacing.hairline),
                        Text(
                          detail,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: AppSpacing.iconMd,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 켜고 끄는 메뉴 행 — 이력 타임스탬프 공개/비공개 (스펙 3.5).
  Widget _menuSwitchRow(
    BuildContext context, {
    Key? key,
    required IconData icon,
    required String label,
    required String detail,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: key,
        borderRadius: AppRadii.borderMd,
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Ink(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: AppColors.navySurface,
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: AppColors.divider),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: AppSpacing.iconMd + 3,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(label, style: textTheme.titleSmall),
                        const SizedBox(height: AppSpacing.hairline),
                        Text(
                          detail,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    key: const Key('my-history-public-switch'),
                    value: value,
                    activeThumbColor: AppColors.gold,
                    onChanged: onChanged,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
