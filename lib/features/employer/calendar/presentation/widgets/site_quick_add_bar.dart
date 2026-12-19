import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_radii.dart';
import 'package:order_king/core/constants/app_spacing.dart';

/// 중간 — 현장명 간편 추가
class SiteQuickAddBar extends StatefulWidget {
  const SiteQuickAddBar({super.key, required this.onAdd});

  final ValueChanged<String> onAdd;

  /// 입력창·추가 버튼 공통 높이
  /// 이제 이 값 하나만 바꾸면 모든 레이아웃이 유기적으로 대응합니다.
  static const controlHeight = 40.0;

  @override
  State<SiteQuickAddBar> createState() => _SiteQuickAddBarState();
}

class _SiteQuickAddBarState extends State<SiteQuickAddBar> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  String? _error;

  @override
  void initState() {
    super.initState();
    // 입력창을 누르면 **키보드·하단 탭바에 가리지 않게** 그 자리까지 스크롤합니다
    // (2026-12-19 구름이 검수 5 — 현장명 입력줄이 하단에 가려 보이던 것).
    _focusNode.addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (!_focusNode.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.35,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      // 인라인 오류 + 스낵바를 함께 보여 빈 이름을 지나치지 않게 합니다.
      setState(() => _error = '현장명을 입력해 주세요.');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('현장명을 입력해 주세요.')));
      return;
    }
    setState(() => _error = null);
    widget.onAdd(name);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: SiteQuickAddBar.controlHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    // 키보드가 올라와도 입력줄 위로 자리를 남깁니다.
                    scrollPadding: const EdgeInsets.only(bottom: 120),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    // 핵심: 부모 SizedBox의 높이 제약을 완전히 흡수하도록 확장
                    expands: true,
                    maxLines: null,
                    textAlignVertical: TextAlignVertical.center,
                    decoration: InputDecoration(
                      hintText: '현장명 입력 후 추가',
                      isDense: true,
                      errorText: null,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.n14,
                        vertical: AppSpacing.zero,
                      ),
                      enabledBorder: _error == null
                          ? null
                          : OutlineInputBorder(
                              borderRadius: AppRadii.borderSm,
                              borderSide: BorderSide(
                                color: AppColors.error,
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                ElevatedButton(
                  onPressed: _submit,
                  style: ElevatedButton.styleFrom(
                    // 버튼 역시 부모의 규격에 복종하도록 최소 사이즈 제약 제거
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.n20,
                    ),
                  ),
                  child: const Text('추가'),
                ),
              ],
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(
                top: AppSpacing.xxs,
                left: AppSpacing.xxs,
              ),
              child: Text(
                _error!,
                key: const Key('quick-add-error'),
                style: textTheme.labelSmall!.copyWith(color: AppColors.error),
              ),
            ),
        ],
      ),
    );
  }
}
