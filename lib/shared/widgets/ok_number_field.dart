import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:order_king/core/constants/app_spacing.dart';

/// 숫자 입력 — 자기 controller를 들고 있다가 **유효한 값**일 때만 알립니다.
///
/// 빈값·0·음수·비정상 숫자는 인라인 오류를 보여 주고 모델 값을 바꾸지 않습니다.
/// (스펙 2.1.1 상세 설정 입력 검증 — 인력배치의 일당·자재비 칸이 같이 씁니다)
class OkNumberField extends StatefulWidget {
  const OkNumberField({
    super.key,
    required this.initial,
    required this.suffix,
    required this.onChanged,
    required this.min,
    required this.max,
    required this.emptyMessage,
    required this.rangeMessage,
    this.emptyMeansZero = false,
  });

  final int initial;
  final String suffix;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final String emptyMessage;
  final String rangeMessage;
  final bool emptyMeansZero;

  @override
  State<OkNumberField> createState() => _OkNumberFieldState();
}

class _OkNumberFieldState extends State<OkNumberField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial == 0 ? '' : '${widget.initial}',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(OkNumberField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 밖에서 값이 바뀌면(예: 다른 등급 일당을 고칠 때) 칸도 따라 바뀝니다.
    if (widget.initial != oldWidget.initial &&
        _controller.text != '${widget.initial}') {
      _controller.text = widget.initial == 0 ? '' : '${widget.initial}';
    }
  }

  void _onChanged(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      if (widget.emptyMeansZero) {
        setState(() => _error = null);
        widget.onChanged(0);
      } else {
        setState(() => _error = widget.emptyMessage);
      }
      return;
    }
    final value = int.tryParse(trimmed);
    if (value == null) {
      setState(() => _error = '숫자만 입력해 주세요.');
      return;
    }
    if (value < widget.min || value > widget.max) {
      setState(() => _error = widget.rangeMessage);
      return;
    }
    setState(() => _error = null);
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      textAlign: TextAlign.end,
      decoration: InputDecoration(
        isDense: true,
        suffixText: widget.suffix,
        errorText: _error,
        errorMaxLines: 2,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xxs,
        ),
      ),
      onChanged: _onChanged,
    );
  }
}
