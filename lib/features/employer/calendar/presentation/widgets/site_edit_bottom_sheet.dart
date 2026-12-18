import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/core/utils/phone_number.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 현장 정보 편집 바텀시트 — 취소 / 수정 / 색상 / 삭제
class SiteEditBottomSheet extends StatefulWidget {
  const SiteEditBottomSheet({
    super.key,
    required this.site,
    required this.onSave,
    required this.onColorChange,
    required this.onRequestDelete,
    this.onToggleClosed,
    this.isNameTaken,
  });

  final EmployerSiteMock site;
  final void Function({
    required String siteName,
    required String address,
    required String clientName,
    required String clientPhone,
  })
  onSave;
  final ValueChanged<int> onColorChange;
  final VoidCallback onRequestDelete;

  /// [현장 마감] / [마감 취소] — 카드 겉면 대신 편집 시트 안에 둡니다.
  /// (추가 검수 13: 현장 삭제·마감 버튼은 편집 안으로)
  final VoidCallback? onToggleClosed;

  /// 같은 이름의 **다른** 현장이 있는지 — 있으면 저장 전에 한 번 더 묻습니다.
  /// (빈 값·중복을 여기서 막습니다 · 구름이 2차 검수 1.3·추가)
  final bool Function(String name)? isNameTaken;

  @override
  State<SiteEditBottomSheet> createState() => _SiteEditBottomSheetState();
}

class _SiteEditBottomSheetState extends State<SiteEditBottomSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _clientCtrl;
  late final TextEditingController _phoneCtrl;
  late int _selectedColorIndex;
  String? _nameError;
  String? _phoneError;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.site.siteName);
    _addressCtrl = TextEditingController(text: widget.site.address);
    _clientCtrl = TextEditingController(text: widget.site.clientName);
    _phoneCtrl = TextEditingController(text: widget.site.clientPhone);
    _selectedColorIndex = widget.site.colorIndex;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _clientCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _openPaletteDialog() async {
    final picked = await showDialog<int>(
      context: context,
      builder: (context) =>
          _SiteColorPaletteDialog(selectedIndex: _selectedColorIndex),
    );
    if (picked == null || !mounted) return;
    setState(() => _selectedColorIndex = picked);
    widget.onColorChange(picked);
  }

  /// 같은 이름의 다른 현장이 있으면 한 번 더 묻습니다 — 그대로면 true.
  Future<bool> _confirmDuplicate(String name) async {
    final taken = widget.isNameTaken?.call(name) ?? false;
    if (!taken) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('같은 이름의 현장이 있습니다'),
        content: Text(
          '"$name" 현장이 이미 있습니다.\n'
          '같은 이름으로 저장할까요?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('다시 입력'),
          ),
          TextButton(
            key: const Key('site-edit-duplicate-save'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('그래도 저장'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final nameError = name.isEmpty ? '현장명을 입력해 주세요.' : null;
    final phoneError = PhoneNumber.optionalError(phone);
    if (nameError != null || phoneError != null) {
      setState(() {
        _nameError = nameError;
        _phoneError = phoneError;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(nameError ?? phoneError!)),
      );
      return;
    }
    if (!await _confirmDuplicate(name) || !mounted) return;
    widget.onSave(
      siteName: name,
      address: _addressCtrl.text,
      clientName: _clientCtrl.text,
      clientPhone: phone,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final accent = SiteColorPalette.at(_selectedColorIndex);

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: AppSpacing.xxl,
                  height: AppSpacing.hairline * 2,
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(AppSpacing.hairline),
                  ),
                ),
              ),
              Row(
                children: [
                  Text('현장 정보 수정', style: textTheme.titleMedium),
                  const SizedBox(width: AppSpacing.sm),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const Key('site-edit-color'),
                      onTap: _openPaletteDialog,
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: AppSpacing.lg,
                        height: AppSpacing.lg,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.gold, width: 1.5),
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    key: const Key('site-edit-delete'),
                    onPressed: widget.onRequestDelete,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      '삭제',
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const Key('site-edit-name-field'),
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: '현장명',
                  border: const OutlineInputBorder(),
                  errorText: _nameError,
                ),
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_nameError != null) setState(() => _nameError = null);
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _addressCtrl,
                decoration: const InputDecoration(
                  labelText: '현장 주소',
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _clientCtrl,
                decoration: const InputDecoration(
                  labelText: '고객(담당자) 이름',
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('site-edit-phone-field'),
                controller: _phoneCtrl,
                decoration: InputDecoration(
                  labelText: '연락처',
                  hintText: PhoneNumber.hint,
                  border: const OutlineInputBorder(),
                  errorText: _phoneError,
                ),
                keyboardType: TextInputType.phone,
                inputFormatters: PhoneNumber.formatters,
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_phoneError != null) setState(() => _phoneError = null);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              // 현장 마감 — 공사가 끝난 현장을 '진행 중'에서 내립니다 (추가 검수 7·13).
              // 마감한 현장은 달력에 남고 배지가 '마감'으로 보입니다.
              if (widget.onToggleClosed != null) ...[
                OutlinedButton.icon(
                  key: const Key('site-edit-close'),
                  onPressed: widget.onToggleClosed,
                  icon: Icon(
                    widget.site.isClosed
                        ? Icons.unarchive_outlined
                        : Icons.task_alt_rounded,
                    size: AppSpacing.iconMd,
                  ),
                  label: Text(widget.site.isClosed ? '마감 취소' : '현장 마감'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: widget.site.isClosed
                        ? AppColors.textSecondary
                        : AppColors.success,
                    side: BorderSide(
                      color: widget.site.isClosed
                          ? AppColors.divider
                          : AppColors.success.withValues(alpha: 0.6),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('취소'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: ElevatedButton(
                      key: const Key('site-edit-save'),
                      onPressed: _submit,
                      child: const Text('수정'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 파스텔 최종 15색 팔레트 선택 모달 (5×3)
class _SiteColorPaletteDialog extends StatelessWidget {
  const _SiteColorPaletteDialog({required this.selectedIndex});

  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      backgroundColor: AppColors.navySurface,
      title: Text('현장 색상', style: textTheme.titleMedium),
      content: SizedBox(
        width: 280,
        child: GridView.builder(
          shrinkWrap: true,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 5,
            crossAxisSpacing: AppSpacing.xs,
            mainAxisSpacing: AppSpacing.xs,
          ),
          itemCount: SiteColorPalette.paletteLength,
          itemBuilder: (context, index) {
            final color = SiteColorPalette.at(index);
            final selected = index == selectedIndex;
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => Navigator.of(context).pop(index),
                borderRadius: AppRadii.borderSm,
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: AppRadii.borderSm,
                    border: Border.all(
                      color: selected ? AppColors.gold : AppColors.divider,
                      width: selected ? 2.5 : 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: selected
                      ? Icon(
                          Icons.check,
                          size: AppSpacing.iconSm,
                          color: SiteColorPalette.inkAt(index),
                        )
                      : null,
                ),
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('닫기'),
        ),
      ],
    );
  }
}
