import 'package:flutter/material.dart';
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

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('현장명을 입력해 주세요.')));
      return;
    }
    widget.onAdd(name);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: SizedBox(
        height: SiteQuickAddBar.controlHeight,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                // 핵심: 부모 SizedBox의 높이 제약을 완전히 흡수하도록 확장
                expands: true,
                maxLines: null,
                textAlignVertical: TextAlignVertical.center,
                decoration: const InputDecoration(
                  hintText: '현장명 입력 후 추가',
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: AppSpacing.n14,
                    vertical: AppSpacing.zero,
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
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.n20),
              ),
              child: const Text('추가'),
            ),
          ],
        ),
      ),
    );
  }
}
