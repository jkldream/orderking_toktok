import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/mocks/demo_data.dart';
import 'package:order_king/features/my/application/nickname_change_provider.dart';
import 'package:order_king/features/worker/profile/application/worker_profile_provider.dart';
import 'package:order_king/shared/widgets/ok_region_fields.dart';

/// 기술자 프로필 — 내 정보 (전체 화면, 뒤로가기).
///
/// 진입: 기술자 모드 My > '내 프로필' (상단 이름 카드를 눌러도 같은 곳)
///
/// 이름·전화번호는 필수, 공종·경력·지역·한 줄 소개는 채우면 더 잘 붙습니다.
/// 저장은 [workerProfileProvider] — 지금은 이 기기(shared_preferences)에만 남고,
/// Supabase 연결 때 그 저장소만 바꿉니다.
class WorkerProfilePage extends ConsumerStatefulWidget {
  const WorkerProfilePage({super.key});

  @override
  ConsumerState<WorkerProfilePage> createState() => _WorkerProfilePageState();
}

class _WorkerProfilePageState extends ConsumerState<WorkerProfilePage> {
  late final TextEditingController _nameController;
  late final TextEditingController _careerController;
  late final TextEditingController _phoneController;
  late final TextEditingController _introController;

  late String _trade;
  late String _tier;
  late String _sido;
  late String _sigungu;
  int _careerYears = 0;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(workerProfileProvider);
    _nameController = TextEditingController(text: profile.name);
    _careerController = TextEditingController(
      text: profile.careerYears > 0 ? '${profile.careerYears}' : '',
    );
    _phoneController = TextEditingController(text: profile.phone);
    _introController = TextEditingController(text: profile.intro);
    _trade = profile.trade;
    _tier = profile.skillTier;
    _sido = profile.sido;
    _sigungu = profile.sigungu;
    _careerYears = profile.careerYears;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _careerController.dispose();
    _phoneController.dispose();
    _introController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final current = ref.read(workerProfileProvider);
    final next = current.copyWith(
      name: _nameController.text,
      trade: _trade,
      skillTier: _tier,
      careerYears: _careerYears,
      sido: _sido,
      sigungu: _sigungu,
      phone: _phoneController.text,
      intro: _introController.text,
    );

    if (!next.canSave) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('이름과 전화번호를 입력해 주세요.')));
      return;
    }

    // 닉네임(이름)은 가입 후 30일 내 1회만 변경 가능 (스펙 0.2)
    final nameChanged = next.name.trim() != current.name.trim();
    if (nameChanged &&
        !ref.read(nicknameChangeProvider.notifier).requestChange()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('닉네임은 가입 후 30일 내 1회만 변경할 수 있습니다.'),
        ),
      );
      return;
    }

    await ref.read(workerProfileProvider.notifier).save(next);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('프로필을 저장했습니다.')));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final canSave = ref.watch(workerProfileProvider.select((p) => p.canSave));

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
        title: const Text('내 프로필'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.xxl,
        ),
        children: [
          Text('지원하고 체결될 때 업체에 보이는 정보입니다.', style: textTheme.bodySmall),
          const SizedBox(height: AppSpacing.md),
          TextField(
            key: const Key('worker-profile-name'),
            controller: _nameController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: '이름 *',
              hintText: '예) 김성호',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            NicknameChangeState.warning,
            key: const Key('worker-nickname-warning'),
            style: textTheme.labelSmall!.copyWith(color: AppColors.gold),
          ),
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<String>(
            key: const Key('worker-profile-trade'),
            initialValue: _trade.isEmpty ? null : _trade,
            decoration: const InputDecoration(labelText: '공종'),
            hint: const Text('공종 선택'),
            items: Mocks.registerTradeOptions
                .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                .toList(),
            onChanged: (v) {
              if (v == null) return;
              setState(() => _trade = v);
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          DropdownButtonFormField<String>(
            key: const Key('worker-profile-tier'),
            initialValue: const ['초공', '준공', '기공'].contains(_tier)
                ? _tier
                : '기공',
            decoration: const InputDecoration(labelText: '등급'),
            items: const ['초공', '준공', '기공']
                .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                .toList(),
            onChanged: (v) {
              if (v == null) return;
              setState(() => _tier = v);
            },
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '공종·등급은 지원할 때 확인합니다. 자기 신고로 등록됩니다.',
            style: textTheme.labelSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const Key('worker-profile-career'),
            controller: _careerController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: '경력 연차',
              hintText: '예) 23',
              suffixText: '년',
            ),
            onChanged: (v) =>
                setState(() => _careerYears = int.tryParse(v.trim()) ?? 0),
          ),
          const SizedBox(height: AppSpacing.sm),
          OkRegionFields(
            sido: _sido,
            sigungu: _sigungu,
            onSidoChanged: (v) => setState(() => _sido = v ?? ''),
            onSigunguChanged: (v) => _sigungu = v,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const Key('worker-profile-phone'),
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: '전화번호 *',
              hintText: '예) 010-1234-5678',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '전화번호는 체결 전에 반드시 입력해야 합니다.',
            key: const Key('worker-phone-guide'),
            style: textTheme.labelSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const Key('worker-profile-intro'),
            controller: _introController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: '한 줄 소개',
              hintText: '예) 붙박이장·몰딩 주력입니다. 중문도 같이 봅니다.',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _safetySummary(context, textTheme, ref.watch(workerProfileProvider)),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            height: AppSpacing.xxl,
            child: ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
              ),
              child: Text(
                canSave ? '저장' : '이름·전화번호를 채우면 저장할 수 있습니다',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '* 이름과 전화번호는 필수입니다. 나머지는 채울수록 지원이 잘 붙습니다.\n'
            '입력한 내용은 이 기기에 저장됩니다.',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  /// 안심 서류 요약 — 기초안전교육 이수·보유 자격(체크/텍스트)만 표시합니다.
  /// 서류 이미지는 서버에 저장하지 않고 앱에 올리지도 않습니다 (스펙 1.10·3.5).
  Widget _safetySummary(
    BuildContext context,
    TextTheme textTheme,
    WorkerProfile profile,
  ) {
    final certs = profile.certifications.trim();
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.navySurface,
        borderRadius: AppRadii.borderMd,
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.verified_user_outlined,
                size: AppSpacing.iconMd,
                color: AppColors.gold,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  '안심 서류',
                  style: textTheme.titleSmall!.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                key: const Key('worker-profile-safety-edit'),
                onPressed: () => context.push('/my/safety-docs'),
                child: const Text('편집'),
              ),
            ],
          ),
          Text(
            '기초안전교육 ${profile.safetyTrainingDone ? '이수' : '미이수'} · '
            '보유 자격 ${certs.isEmpty ? '없음' : certs}',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '서류 이미지는 서버에 저장하지 않습니다. 체결 후 당사자끼리 직접 전달합니다.',
            style: textTheme.labelSmall!.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
