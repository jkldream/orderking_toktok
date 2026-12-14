import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';
import 'package:order_king/core/theme/site_color_palette.dart';
import 'package:order_king/shared/models/ui_models.dart';

/// 현장 정보 편집 바텀시트 — 취소 / 수정 / 색상 / 삭제
class SiteEditBottomSheet extends StatefulWidget {
  const SiteEditBottomSheet({
    super.key,
    required this.site,
    required this.onSave,
    required this.onColorChange,
    required this.onRequestDelete,
  });

  final EmployerSiteMock site;
  final void Function({
    required String siteName,
    required String address,
    required String clientName,
    required String clientPhone,
  }) onSave;
  final ValueChanged<int> onColorChange;
  final VoidCallback onRequestDelete;

  @override
  State<SiteEditBottomSheet> createState() => _SiteEditBottomSheetState();
}

class _SiteEditBottomSheetState extends State<SiteEditBottomSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _clientCtrl;
  late final TextEditingController _phoneCtrl;
  late int _selectedColorIndex;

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
      builder: (context) => _SiteColorPaletteDialog(
        selectedIndex: _selectedColorIndex,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _selectedColorIndex = picked);
    widget.onColorChange(picked);
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('현장명을 입력해 주세요.')),
      );
      return;
    }
    widget.onSave(
      siteName: name,
      address: _addressCtrl.text,
      clientName: _clientCtrl.text,
      clientPhone: _phoneCtrl.text,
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
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: '현장명',
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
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
                controller: _phoneCtrl,
                decoration: const InputDecoration(
                  labelText: '연락처',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
              ),
              const SizedBox(height: AppSpacing.md),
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

/// 20색 팔레트 선택 모달 (5×4)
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
                          color: AppColors.textPrimary,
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
