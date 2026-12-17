import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/features/worker/profile/application/worker_profile_provider.dart';

/// 안심 서류 안내 (스펙 1.10·3.5, 확정).
///
/// 이수증·자격증·신분증·통장 등 **서류 이미지는 서버에 저장하지 않습니다.**
/// 프로필에는 기초안전교육 이수 여부와 보유 자격을 체크/텍스트로만 표시하고,
/// 서류는 체결 후 당사자끼리 직접 전달합니다.
/// (서류 이미지 업로드·Storage 버킷은 v1에서 만들지 않습니다)
///
/// 여기서 저장한 값은 기술자 프로필([workerProfileProvider])에 함께 남아
/// 프로필 요약과 닉네임 덩어리 상세에 보입니다.
class SafetyDocsPage extends ConsumerStatefulWidget {
  const SafetyDocsPage({super.key});

  @override
  ConsumerState<SafetyDocsPage> createState() => _SafetyDocsPageState();
}

class _SafetyDocsPageState extends ConsumerState<SafetyDocsPage> {
  bool _safetyTrainingDone = false;
  late final TextEditingController _certController;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(workerProfileProvider);
    _safetyTrainingDone = profile.safetyTrainingDone;
    _certController = TextEditingController(text: profile.certifications);
  }

  @override
  void dispose() {
    _certController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await ref
        .read(workerProfileProvider.notifier)
        .saveSafetyDocs(
          trainingDone: _safetyTrainingDone,
          certifications: _certController.text,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('안심 서류 정보를 저장했습니다.')));
  }

  @override
  Widget build(BuildContext context) {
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
        title: const Text('안심 서류'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.xxl,
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.goldSoft,
              borderRadius: AppRadii.borderMd,
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: AppSpacing.iconMd,
                  color: AppColors.gold,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    '안심 서류 이미지는 서버에 저장하지 않습니다. 체결 후 당사자끼리 '
                    '직접 전달합니다.',
                    style: textTheme.bodySmall!.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('프로필에 표시하는 것', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            '기초안전교육 이수 여부와 보유 자격을 체크·텍스트로만 표시합니다. '
            '서류 이미지는 앱에 올리지 않습니다.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Material(
            color: AppColors.navySurface,
            borderRadius: AppRadii.borderMd,
            clipBehavior: Clip.antiAlias,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: AppRadii.borderMd,
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                children: [
                  CheckboxListTile(
                    key: const Key('safety-training-check'),
                    value: _safetyTrainingDone,
                    onChanged: (v) =>
                        setState(() => _safetyTrainingDone = v ?? false),
                    activeColor: AppColors.gold,
                    title: Text('기초안전교육 이수', style: textTheme.titleSmall),
                    subtitle: Text(
                      '이수증 이미지는 올리지 않습니다',
                      style: textTheme.bodySmall,
                    ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: TextField(
                      key: const Key('safety-cert-field'),
                      controller: _certController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: '보유 자격 (텍스트)',
                        hintText: '예) 목공 기능사, 지게차 운전면허',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: AppSpacing.xxl,
            child: ElevatedButton(
              key: const Key('safety-save'),
              onPressed: _save,
              child: const Text(
                '안심 서류 정보 저장',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            '* 안전 고지: 작업 전 현장 안전 수칙을 꼭 확인하세요. '
            '사고·보험 기록 기능은 제공하지 않습니다.',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
