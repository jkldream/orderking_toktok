import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/utils/phone_number.dart';
import 'package:order_king/features/employer/company/application/company_profile_provider.dart';
import 'package:order_king/features/my/application/nickname_change_provider.dart';
import 'package:order_king/shared/widgets/ok_region_fields.dart';

/// 업체 회사 정보 — 내 회사 (전체 화면, 뒤로가기).
///
/// 진입: 업체 모드 My 최상단 '회사 정보' (상단 회사 카드를 눌러도 같은 곳)
///
/// 회사명·담당자 이름·전화번호는 필수, 사업자등록번호는 선택입니다.
/// 저장은 [companyProfileProvider] — 지금은 이 기기(shared_preferences)에만 남고,
/// Supabase 연결 때 그 저장소만 바꿉니다.
class CompanyInfoPage extends ConsumerStatefulWidget {
  const CompanyInfoPage({super.key});

  @override
  ConsumerState<CompanyInfoPage> createState() => _CompanyInfoPageState();
}

class _CompanyInfoPageState extends ConsumerState<CompanyInfoPage> {
  late final TextEditingController _companyController;
  late final TextEditingController _bizController;
  late final TextEditingController _managerController;
  late final TextEditingController _phoneController;
  String? _phoneError;

  /// 활동 지역 — 최대 5곳 (2026-12-18 팀장 직접 검수 37·38)
  late List<ActivityRegion> _regions;

  @override
  void initState() {
    super.initState();
    final company = ref.read(companyProfileProvider);
    _companyController = TextEditingController(text: company.companyName);
    _bizController = TextEditingController(text: company.bizNumber);
    _managerController = TextEditingController(text: company.managerName);
    _phoneController = TextEditingController(text: company.phone);
    _regions = company.regions.isEmpty
        ? <ActivityRegion>[(sido: '', sigungu: '')]
        : [...company.regions];
  }

  @override
  void dispose() {
    _companyController.dispose();
    _bizController.dispose();
    _managerController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final next = CompanyProfile(
      companyName: _companyController.text,
      bizNumber: _bizController.text,
      regions: _regions,
      managerName: _managerController.text,
      phone: _phoneController.text,
    );

    if (!next.canSave) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('회사명·담당자 이름·전화번호를 입력해 주세요.')),
      );
      return;
    }
    if (!PhoneNumber.isValid(next.phone)) {
      setState(() => _phoneError = PhoneNumber.invalidMessage);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(PhoneNumber.invalidMessage)),
      );
      return;
    }

    // 닉네임(상호명)은 가입 후 30일 내 1회만 변경 가능 (스펙 0.2)
    final current = ref.read(companyProfileProvider);
    final nameChanged = next.companyName.trim() != current.companyName.trim();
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

    await ref.read(companyProfileProvider.notifier).save(next);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('회사 정보를 저장했습니다.')));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final canSave = ref.watch(companyProfileProvider.select((c) => c.canSave));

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
        title: const Text('회사 정보'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.xxl,
        ),
        children: [
          Text('구인공고와 계약에 이 회사 정보가 보입니다.', style: textTheme.bodySmall),
          const SizedBox(height: AppSpacing.md),
          TextField(
            key: const Key('company-name'),
            controller: _companyController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: '회사명 *',
              hintText: '예) 봉담 인테리어',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            NicknameChangeState.warning,
            key: const Key('company-nickname-warning'),
            style: textTheme.labelSmall!.copyWith(color: AppColors.gold),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const Key('company-biz'),
            controller: _bizController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: '사업자등록번호 (선택)',
              hintText: '예) 123-45-67890',
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          // 활동 지역 — **구 단위로 최대 5곳** (검수 37·38)
          Row(
            children: [
              Expanded(
                child: Text(
                  '활동 지역 (${_regions.where((r) => r.sido.isNotEmpty || r.sigungu.isNotEmpty).length}/$kMaxActivityRegions)',
                  style: textTheme.titleSmall,
                ),
              ),
              TextButton.icon(
                key: const Key('company-add-region'),
                onPressed: _regions.length >= kMaxActivityRegions
                    ? null
                    : () => setState(
                        () => _regions = [..._regions, (sido: '', sigungu: '')],
                      ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('지역 추가'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          for (var i = 0; i < _regions.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: OkDistrictFields(
                      sido: _regions[i].sido,
                      sigungu: _regions[i].sigungu,
                      sidoLabel: '활동 지역 ${i + 1} · 시/도',
                      districtLabel: '활동 지역 ${i + 1} · 시/군/구',
                      onSidoChanged: (v) => setState(() {
                        _regions[i] = (sido: v ?? '', sigungu: '');
                      }),
                      onSigunguChanged: (v) => setState(() {
                        _regions[i] = (sido: _regions[i].sido, sigungu: v);
                      }),
                    ),
                  ),
                  IconButton(
                    key: Key('company-remove-region-$i'),
                    tooltip: '이 지역 빼기',
                    onPressed: _regions.length <= 1
                        ? null
                        : () => setState(() {
                            _regions = [..._regions]..removeAt(i);
                          }),
                    icon: const Icon(Icons.remove_circle_outline, size: 20),
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          Text(
            '활동 지역은 최대 $kMaxActivityRegions곳까지 등록할 수 있습니다. '
            '구인공고에는 첫 지역이 표시됩니다.',
            style: textTheme.labelSmall!.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const Key('company-manager'),
            controller: _managerController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: '담당자 이름 *',
              hintText: '예) 홍길동 소장',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const Key('company-phone'),
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            inputFormatters: PhoneNumber.formatters,
            decoration: InputDecoration(
              labelText: '전화번호 *',
              hintText: '예) 010-1234-5678',
              errorText: _phoneError,
            ),
            onChanged: (_) => setState(() => _phoneError = null),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '전화번호는 체결 전에 반드시 입력해야 합니다.',
            key: const Key('company-phone-guide'),
            style: textTheme.labelSmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            height: AppSpacing.xxl,
            child: ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: AppRadii.borderMd),
              ),
              child: Text(
                canSave ? '저장' : '회사명·담당자·전화번호를 채우면 저장할 수 있습니다',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '* 사업자등록번호는 세금계산서를 받을 때만 필요합니다 (선택).\n'
            '입력한 내용은 이 기기에 저장됩니다.',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
